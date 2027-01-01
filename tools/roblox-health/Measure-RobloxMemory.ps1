# Windows PowerShell 5.1+; independent of Roblox and Atlas.
[CmdletBinding()]
param(
    [ValidateRange(1,10000)][int]$Samples = 145,
    [ValidateRange(1,86400)][int]$IntervalSeconds = 300,
    [string]$CsvPath,
    [ValidateRange(0,2147483647)][int]$ProcessId = 0,
    [ValidateRange(0,2147483647)][int]$GrowthWarningMiB = 0,
    [ValidateRange(0,2147483647)][int]$AvailableWarningMiB = 0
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
            [pscustomobject]@{ ProcessId=$p.Id; StartUtc=$start.ToUniversalTime().ToString('o')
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
    param([int]$Samples,[int]$IntervalSeconds,[string]$CsvPath,[int]$ProcessId,[int]$GrowthWarningMiB,[int]$AvailableWarningMiB)
    $ErrorActionPreference = 'Stop'
    $tracked = @{}
    $writer = $null
    $headerWritten = $false
    $pressure = $false
    try {
        for ($i=0; $i -lt $Samples; $i++) {
            $players = @(Read-AtlasPlayerCounters $ProcessId)
            $now = [DateTime]::UtcNow.ToString('o')
            if ($i -eq 0) {
                foreach ($p in $players) {
                    $key = '{0}/{1}' -f $p.ProcessId,$p.StartUtc
                    $tracked[$key] = @{ Baseline=$p.PrivateMiB; Above=$false }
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
            $available = Read-AtlasAvailableMiB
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
                    TimestampUtc=$now; ProcessId=$p.ProcessId; ProcessStartUtc=$p.StartUtc
                    WorkingSetMiB=$(if ($null -ne $p.WorkingSetMiB) { [math]::Round($p.WorkingSetMiB,2) })
                    PrivateMiB=$(if ($null -ne $p.PrivateMiB) { [math]::Round($p.PrivateMiB,2) })
                    PrivateDeltaMiB=$delta; AvailableSystemMiB=$available
                    CpuTotalSeconds=$(if ($null -ne $p.CpuSeconds) { [math]::Round($p.CpuSeconds,2) })
                    HandleCount=$p.Handles; Flags=$flags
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
            if (($i+1) -lt $Samples) { Start-Sleep -Seconds $IntervalSeconds }
        }
    } finally { if ($null -ne $writer) { $writer.Dispose() } }
}

if ($MyInvocation.InvocationName -ne '.') {
    Invoke-AtlasHealthMonitor $Samples $IntervalSeconds $CsvPath $ProcessId $GrowthWarningMiB $AvailableWarningMiB
}
