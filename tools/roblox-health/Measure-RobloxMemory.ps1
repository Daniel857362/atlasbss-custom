# Windows PowerShell 5.1+; independent of Roblox and Atlas.
[CmdletBinding()]
param(
    [ValidateRange(1,10000)][int]$Samples = 145,
    [ValidateRange(1,86400)][int]$IntervalSeconds = 300,
    [string]$CsvPath,
    [ValidateRange(0,2147483647)][int]$ProcessId = 0,
    [ValidateRange(0,2147483647)][int]$GrowthWarningMiB = 0,
    [ValidateRange(0,2147483647)][int]$AvailableWarningMiB = 0,
    [switch]$Diagnostics
)

function Read-AtlasPlayerCounters {
    param([int]$ProcessId)
    # Never enumerate unrelated applications or read command lines or game memory.
    foreach ($p in @(Get-Process -Name 'RobloxPlayerBeta' -ErrorAction SilentlyContinue)) {
        try {
            if ($ProcessId -and $p.Id -ne $ProcessId) { continue }
            $p.Refresh()
            $start = $p.StartTime
            if ($null -eq $start -or $p.HasExited) { continue }
            $ws = $privateBytes = $handles = $cpu = $null
            try { $ws = [double]$p.WorkingSet64 / 1MB } catch {}
            try { $privateBytes = [double]$p.PrivateMemorySize64 / 1MB } catch {}
            try { $handles = $p.HandleCount } catch {}
            try { $cpu = $p.TotalProcessorTime.TotalSeconds } catch {}
            $cpuTick = [Diagnostics.Stopwatch]::GetTimestamp()
            $captureUtc = [DateTime]::UtcNow.ToString('o')
            [pscustomobject]@{ ProcessId=$p.Id; StartUtc=$start.ToUniversalTime().ToString('o')
                CapturedUtc=$captureUtc; CpuTick=$cpuTick
                WorkingSetMiB=$ws; PrivateMiB=$privateBytes; Handles=$handles; CpuSeconds=$cpu }
        } catch {
            # A race with client exit or an inaccessible start time: no valid identity.
        } finally { $p.Dispose() }
    }
}

function Read-AtlasAvailableMiB {
    # Local GlobalMemoryStatusEx wrapper; no dependency on WMI service or counter language.
    try {
        Add-Type -AssemblyName Microsoft.VisualBasic -ErrorAction Stop
        $info = [Microsoft.VisualBasic.Devices.ComputerInfo]::new()
        return [math]::Round(($info.AvailablePhysicalMemory / 1MB),2)
    } catch { }
    try {
        $mem = Get-CimInstance -ClassName Win32_PerfFormattedData_PerfOS_Memory -Property AvailableMBytes -OperationTimeoutSec 5 -ErrorAction Stop
        if ($null -ne $mem.AvailableMBytes) { return [double]$mem.AvailableMBytes }
    } catch { } # Missing OS counter stays blank; not an out-of-memory reading.
}


function Convert-AtlasCounterNumber {
    param($Value,[double]$Max=[double]::PositiveInfinity)
    if ($null -eq $Value -or ($Value -is [string] -and [string]::IsNullOrWhiteSpace($Value))) { return }
    try {
        $n = [Convert]::ToDouble($Value, [cultureinfo]::InvariantCulture)
        if (-not [double]::IsNaN($n) -and -not [double]::IsInfinity($n) -and $n -ge 0 -and $n -le $Max) {
            return [math]::Round($n,2)
        }
    } catch { }
}

function Read-AtlasCimCounter {
    # Query the local Windows performance provider using invariant class and property
    # names, never a remote machine or localized PDH path. Missing providers are
    # optional. Each query has its own short operation timeout.
    param([string]$ClassName,[string[]]$Property,[string]$Filter)
    try {
        $options = @{ ClassName=$ClassName; Property=$Property; OperationTimeoutSec=5; ErrorAction='Stop' }
        if ($Filter) { $options.Filter = $Filter }
        Get-CimInstance @options
    } catch { }
}

function Get-AtlasGpuByPlayer {
    param($Players,$EngineRows)
    $known = @{}
    $gpu = @{}
    foreach ($p in $Players) { $known[[string]$p.ProcessId] = $true }
    foreach ($engine in $EngineRows) {
        if ([string]$engine.Name -notmatch '^pid_([0-9]+)_.+_engtype_3D$') { continue }
        $id = $Matches[1]
        if (-not $known.ContainsKey($id)) { continue }
        $percent = Convert-AtlasCounterNumber $engine.UtilizationPercentage 100
        if ($null -eq $percent) { continue }
        if (-not $gpu.ContainsKey($id) -or $percent -gt $gpu[$id]) { $gpu[$id] = $percent }
    }
    return $gpu
}

function Confirm-AtlasPlayerIdentity {
    param($Player)
    $p = $null
    try {
        $p = Get-Process -Id $Player.ProcessId -ErrorAction Stop
        return ($p.ProcessName -eq 'RobloxPlayerBeta' -and -not $p.HasExited -and
            $p.StartTime.ToUniversalTime().ToString('o') -eq $Player.StartUtc)
    } catch { return $false }
    finally { if ($null -ne $p) { $p.Dispose() } }
}

function Read-AtlasDiagnosticCounters {
    param($Players)
    $logical = [Environment]::ProcessorCount
    $processor = @(Read-AtlasCimCounter 'Win32_PerfFormattedData_PerfOS_Processor' @('Name','PercentProcessorTime'))
    $systemCpu = $maxCoreCpu = $null
    $validCoreCount = 0
    foreach ($core in $processor) {
        $percent = Convert-AtlasCounterNumber $core.PercentProcessorTime 100
        if ($core.Name -eq '_Total') { $systemCpu = $percent }
        elseif ($core.Name -match '^[0-9]+$') {
            $validCoreCount++
            if ($null -ne $percent -and ($null -eq $maxCoreCpu -or $percent -gt $maxCoreCpu)) { $maxCoreCpu = $percent }
        }
    }
    # For ordinary desktop Windows, the class provides one instance per logical CPU.
    # Fall back to the number visible to the monitor if the class is inaccessible.
    if ($validCoreCount -gt 0) { $logical = $validCoreCount }
    $memory = @(Read-AtlasCimCounter 'Win32_PerfFormattedData_PerfOS_Memory' @('PagesInputPersec','PagesOutputPersec','AvailableMBytes')) | Select-Object -First 1
    $disk = @(Read-AtlasCimCounter 'Win32_PerfFormattedData_PerfDisk_PhysicalDisk' @('Name','CurrentDiskQueueLength') "Name = '_Total'") | Select-Object -First 1
    $total = $null
    try {
        Add-Type -AssemblyName Microsoft.VisualBasic -ErrorAction Stop
        $total = [math]::Round(([Microsoft.VisualBasic.Devices.ComputerInfo]::new().TotalPhysicalMemory / 1MB),2)
    } catch { }
    if ($null -eq $total) {
        $os = @(Read-AtlasCimCounter 'Win32_OperatingSystem' @('TotalVisibleMemorySize')) | Select-Object -First 1
        if ($null -ne $os.TotalVisibleMemorySize) { $total = [math]::Round(($os.TotalVisibleMemorySize / 1024),2) }
    }
    $filter = @($Players | ForEach-Object { "Name LIKE 'pid[_]$([int]$_.ProcessId)[_]%engtype[_]3D'" }) -join ' OR '
    $gpu = @{}
    if ($filter) {
        $engineRows = @(Read-AtlasCimCounter 'Win32_PerfFormattedData_GPUPerformanceCounters_GPUEngine' @('Name','UtilizationPercentage') $filter)
        $gpu = Get-AtlasGpuByPlayer $Players $engineRows
        # The GPU provider is PID-based; strictly reject a PID that exited/recycled
        # during this counter sweep rather than assign a replacement's GPU activity.
        foreach ($p in $Players) {
            $key = [string]$p.ProcessId
            if ($gpu.ContainsKey($key) -and -not (Confirm-AtlasPlayerIdentity $p)) { $gpu.Remove($key) }
        }
    }
    return [pscustomobject]@{
        SystemCpuPct=$systemCpu; MaxCoreCpuPct=$maxCoreCpu; LogicalProcessors=$logical
        TotalSystemMiB=$total; AvailableMiB=(Convert-AtlasCounterNumber $memory.AvailableMBytes)
        PagesInputPerSec=(Convert-AtlasCounterNumber $memory.PagesInputPersec)
        PagesOutputPerSec=(Convert-AtlasCounterNumber $memory.PagesOutputPersec)
        DiskQueueLength=(Convert-AtlasCounterNumber $disk.CurrentDiskQueueLength)
        GpuByPid=$gpu
    }
}

function Get-AtlasProcessCpuPct {
    param($State,$Player,[int]$LogicalProcessors)
    $result = $null
    if ($null -ne $State.LastCpu -and $null -ne $State.LastTick -and
        $null -ne $Player.CpuSeconds -and $null -ne $Player.CpuTick -and $LogicalProcessors -gt 0) {
        $elapsed = ($Player.CpuTick - $State.LastTick) / [double][Diagnostics.Stopwatch]::Frequency
        $used = $Player.CpuSeconds - $State.LastCpu
        if ($elapsed -gt 0 -and $used -ge 0) {
            $result = Convert-AtlasCounterNumber ($used / ($elapsed * $LogicalProcessors) * 100) 100
        }
    }
    # Do not estimate across an unavailable counter, a negative/reset delta, or a gap.
    $State.LastCpu = $Player.CpuSeconds
    $State.LastTick = $Player.CpuTick
    return $result
}

function Open-AtlasHealthCsv {
    param([string]$Path)
    $provider = $null
    $drive = $null
    $full = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($Path, [ref]$provider, [ref]$drive)
    if ($provider.Name -ne 'FileSystem' -or $full -notmatch '^[A-Za-z]:\\' -or $full.Substring(2).Contains(':')) {
        throw 'CSV must be a new local file, not a network, device or stream path.'
    }
    $di = [IO.DriveInfo]::new([IO.Path]::GetPathRoot($full))
    if ($di.DriveType -notin @([IO.DriveType]::Fixed, [IO.DriveType]::Removable, [IO.DriveType]::Ram)) {
        throw 'Choose a local drive for the CSV.'
    }
    if ([IO.Path]::GetExtension($full) -ine '.csv') { throw 'Choose a new file with the .csv extension.' }
    $fs = [IO.File]::Open($full, [IO.FileMode]::CreateNew, [IO.FileAccess]::Write, [IO.FileShare]::Read)
    try { return [IO.StreamWriter]::new($fs, [Text.UTF8Encoding]::new($false)) }
    catch { $fs.Dispose(); throw }
}

function Invoke-AtlasHealthMonitor {
    param([int]$Samples,[int]$IntervalSeconds,[string]$CsvPath,[int]$ProcessId,[int]$GrowthWarningMiB,[int]$AvailableWarningMiB,[switch]$Diagnostics)
    $ErrorActionPreference = 'Stop'
    $tracked = @{}
    $writer = $null
    $headerWritten = $false
    $pressure = $false
    try {
        for ($i=0; $i -lt $Samples; $i++) {
            $sweepTick = [Diagnostics.Stopwatch]::GetTimestamp()
            $players = @(Read-AtlasPlayerCounters $ProcessId)
            $now = [DateTime]::UtcNow.ToString('o')
            if ($i -eq 0) {
                foreach ($p in $players) {
                    $key = '{0}/{1}' -f $p.ProcessId,$p.StartUtc
                    $tracked[$key] = @{ Baseline=$p.PrivateMiB; Above=$false; LastCpu=$null; LastTick=$null }
                }
                if (-not $tracked.Count) {
                    Write-Warning 'No matching RobloxPlayerBeta client with readable start time. Start the monitor after joining the game.'
                    break
                }
                if ($CsvPath) { $writer = Open-AtlasHealthCsv $CsvPath }
            }
            $active = @($players | Where-Object { $tracked.ContainsKey(('{0}/{1}' -f $_.ProcessId,$_.StartUtc)) })
            if (-not $active.Count) {
                Write-Warning 'The original player session(s) ended or became unreadable. New clients are not mixed into this log.'
                break
            }
            $diag = $null
            if ($Diagnostics) {
                $diag = Read-AtlasDiagnosticCounters $active
                $available = $diag.AvailableMiB
                # Also use the established native memory wrapper where CIM is unavailable.
                if ($null -eq $available) { $available = Read-AtlasAvailableMiB }
                # A client may remain tracked but be temporarily absent from this sweep.
                $present = @{}
                foreach ($p in $active) { $present[('{0}/{1}' -f $p.ProcessId,$p.StartUtc)] = $true }
                foreach ($key in @($tracked.Keys)) {
                    if (-not $present.ContainsKey($key)) {
                        $tracked[$key].LastCpu = $null; $tracked[$key].LastTick = $null
                    }
                }
            } else { $available = Read-AtlasAvailableMiB }
            $low = $AvailableWarningMiB -gt 0 -and $null -ne $available -and $available -lt $AvailableWarningMiB
            if ($low -and -not $pressure) { Write-Warning "Available system RAM below threshold ($AvailableWarningMiB MiB)." }
            if ($null -ne $available) { $pressure = $low }
            foreach ($p in $active) {
                $state = $tracked[('{0}/{1}' -f $p.ProcessId,$p.StartUtc)]
                $delta = $null
                $above = $false
                if ($null -ne $p.PrivateMiB) {
                    if ($null -eq $state.Baseline) { $state.Baseline = $p.PrivateMiB }
                    $delta = [math]::Round(($p.PrivateMiB - $state.Baseline),2)
                    $above = $GrowthWarningMiB -gt 0 -and $delta -ge $GrowthWarningMiB
                    if ($above -and -not $state.Above) { Write-Warning "PID $($p.ProcessId): private memory grew by $delta MiB since first reading. This alone is not proof of a leak." }
                    $state.Above = $above
                }
                $flags = @(
                    if ($low) { 'LowAvailableRAM' }
                    if ($above) { 'PrivateGrowth' }
                ) -join ';'
                $row = [pscustomobject][ordered]@{
                    TimestampUtc=$(if ($Diagnostics -and $p.CapturedUtc) { $p.CapturedUtc } else { $now })
                    ProcessId=$p.ProcessId; ProcessStartUtc=$p.StartUtc
                    WorkingSetMiB=$(if ($null -ne $p.WorkingSetMiB) { [math]::Round($p.WorkingSetMiB,2) })
                    PrivateMiB=$(if ($null -ne $p.PrivateMiB) { [math]::Round($p.PrivateMiB,2) })
                    PrivateDeltaMiB=$delta; AvailableSystemMiB=$available
                    CpuTotalSeconds=$(if ($null -ne $p.CpuSeconds) { [math]::Round($p.CpuSeconds,2) })
                    HandleCount=$p.Handles; Flags=$flags
                }
                if ($Diagnostics) {
                    $row | Add-Member -NotePropertyName SystemCpuPct -NotePropertyValue $diag.SystemCpuPct
                    $row | Add-Member -NotePropertyName MaxCoreCpuPct -NotePropertyValue $diag.MaxCoreCpuPct
                    $row | Add-Member -NotePropertyName ProcessCpuPct -NotePropertyValue (Get-AtlasProcessCpuPct $state $p $diag.LogicalProcessors)
                    $row | Add-Member -NotePropertyName TotalSystemMiB -NotePropertyValue $diag.TotalSystemMiB
                    $row | Add-Member -NotePropertyName PagesInputPerSec -NotePropertyValue $diag.PagesInputPerSec
                    $row | Add-Member -NotePropertyName PagesOutputPerSec -NotePropertyValue $diag.PagesOutputPerSec
                    $row | Add-Member -NotePropertyName DiskQueueLength -NotePropertyValue $diag.DiskQueueLength
                    $row | Add-Member -NotePropertyName Gpu3dEnginePct -NotePropertyValue $diag.GpuByPid[[string]$p.ProcessId]
                }
                if ($null -ne $writer) {
                    # ConvertTo-Csv uses current culture for numeric field strings on some PS versions.
                    $fields = [ordered]@{}
                    foreach ($prop in $row.PSObject.Properties) {
                        $v = $prop.Value
                        $fields[$prop.Name] = if ($v -is [IFormattable]) { $v.ToString($null,[cultureinfo]::InvariantCulture) } else { $v }
                    }
                    $csv = @([pscustomobject]$fields | ConvertTo-Csv -NoTypeInformation)
                    if (-not $headerWritten) { $writer.WriteLine($csv[0]); $headerWritten = $true }
                    $writer.WriteLine($csv[1])
                    $writer.Flush()
                }
                $row
            }
            if (($i+1) -lt $Samples) {
                if ($Diagnostics) {
                    # No overlapping collection or catch-up burst, even if a provider is slow.
                    $elapsed = ([Diagnostics.Stopwatch]::GetTimestamp() - $sweepTick) / [double][Diagnostics.Stopwatch]::Frequency
                    Start-Sleep -Milliseconds ([int][math]::Max(1000, [math]::Ceiling(($IntervalSeconds - $elapsed) * 1000)))
                } else { Start-Sleep -Seconds $IntervalSeconds }
            }
        }
    } finally { if ($null -ne $writer) { $writer.Dispose() } }
}

if ($MyInvocation.InvocationName -ne '.') {
    if ($Diagnostics) {
        if (-not $PSBoundParameters.ContainsKey('IntervalSeconds')) { $IntervalSeconds = 15 }
        if (-not $PSBoundParameters.ContainsKey('Samples')) { $Samples = 241 }
        if ($IntervalSeconds -lt 10) { throw 'Diagnostic sampling requires at least 10 seconds between sweeps.' }
    }
    Invoke-AtlasHealthMonitor $Samples $IntervalSeconds $CsvPath $ProcessId $GrowthWarningMiB $AvailableWarningMiB -Diagnostics:$Diagnostics
}
