# Windows PowerShell 5.1+; exercises only synthetic counters, never launches Roblox.
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'Measure-RobloxMemory.ps1')
function Assert-Equal($actual,$expected,[string]$message) {
    if ($actual -ne $expected) { throw "$message (expected [$expected], got [$actual])" }
}
function Fake-Player([int]$id,[int]$start,$miB) {
    [pscustomobject]@{ ProcessId=$id; StartUtc=([datetime]::SpecifyKind(([datetime]'2026-01-01').AddHours($start),[DateTimeKind]::Utc)).ToString('o')
        WorkingSetMiB=100.25; PrivateMiB=$miB; CpuSeconds=21.5; Handles=33 }
}
function Read-AtlasPlayerCounters($ProcessId) {
    $s = $script:queue.Dequeue()
    foreach ($p in $s.Players) { if (-not $ProcessId -or $p.ProcessId -eq $ProcessId) { $p } }
    $script:available = $s.Available
}
function Read-AtlasAvailableMiB { $script:available }
function Start-Sleep([int]$Seconds,[int]$Milliseconds) { $script:sleeps++ }
function Seed($frames) {
    $script:queue = [Collections.Queue]::new()
    foreach ($frame in $frames) { $script:queue.Enqueue($frame) }
    $script:sleeps = 0
}
function Frame($players,$available) { @{ Players=@($players); Available=$available } }
$path = Join-Path ([IO.Path]::GetTempPath()) ('atlas-monitor-test-'+[guid]::NewGuid().ToString('N')+'.csv')
try {
    Seed @((Frame @() 1000))
    $rows = @(Invoke-AtlasHealthMonitor 1 1 $path 0 0 0 -WarningAction SilentlyContinue)
    Assert-Equal $rows.Count 0 'Do not log a missing player'
    Assert-Equal ([IO.File]::Exists($path)) $false 'Do not create empty log'
    $p11 = Fake-Player 32 1 200.5
    $p12 = Fake-Player 32 1 230.75
    $p2 = Fake-Player 44 2 325
    $reused = Fake-Player 32 3 999
    Seed @((Frame @($p11,$p2) 4000),(Frame @($p12,$p2) 256),(Frame @($p12,$p2) 300),(Frame @($reused) 50))
    $rows = @(Invoke-AtlasHealthMonitor 10 5 $path 0 25 500 3>&1)
    $warnings = @($rows | Where-Object { $_ -is [Management.Automation.WarningRecord] })
    $data = @($rows | Where-Object { $_ -isnot [Management.Automation.WarningRecord] })
    Assert-Equal $data.Count 6 'No replacement client or PID reuse added to results'
    Assert-Equal $warnings.Count 3 'One threshold warning per crossing, plus notice of client exit'
    Assert-Equal $script:sleeps 3 'Stop when initial sessions end'
    Assert-Equal $data[2].PrivateDeltaMiB 30.25 'Private baseline by identity'
    Assert-Equal $data[3].PrivateDeltaMiB 0 'Second client has its own baseline'
    Assert-Equal $data[2].Flags 'LowAvailableRAM;PrivateGrowth' 'Flag both threshold conditions'
    Assert-Equal $data[3].Flags 'LowAvailableRAM' 'Per-session growth only'
    $csv = @(Import-Csv -LiteralPath $path)
    Assert-Equal $csv.Count 6 'CSV rows have one header'
    Assert-Equal $csv[2].PrivateMiB '230.75' 'Numeric fields are invariant'
    Assert-Equal $csv[0].ProcessStartUtc $p11.StartUtc 'Save client identity'
    $oldText = [IO.File]::ReadAllText($path)
    $failed = $false
    try { $w = Open-AtlasHealthCsv $path; $w.Dispose() } catch { $failed = $true }
    Assert-Equal $failed $true 'Existing file is refused'
    Assert-Equal ([IO.File]::ReadAllText($path)) $oldText 'Existing file was unchanged'
    Seed @((Frame @((Fake-Player 44 2 $null),$p11) $null),(Frame @($p2,$p11) $null))
    $rows = @(Invoke-AtlasHealthMonitor 2 1 '' 44 10 500)
    Assert-Equal $rows.Count 2 'Bounded sample count, PID filter'
    Assert-Equal $rows[0].PrivateMiB $null 'Unavailable process counter is blank'
    Assert-Equal $rows[0].AvailableSystemMiB $null 'Unavailable OS counter is blank'
    Assert-Equal $rows[0].Flags '' 'No warning on missing data'
    Assert-Equal $rows[1].PrivateDeltaMiB 0 'Late baseline on first readable sample'
    Assert-Equal $script:sleeps 1 'No sleep after final sample'

    # Default schema remains identical.
    Assert-Equal (($csv[0].PSObject.Properties.Name) -join ',') 'TimestampUtc,ProcessId,ProcessStartUtc,WorkingSetMiB,PrivateMiB,PrivateDeltaMiB,AvailableSystemMiB,CpuTotalSeconds,HandleCount,Flags' 'No breaking changes to default CSV'
    Assert-Equal (Convert-AtlasCounterNumber 0 100) 0 'Zero is a valid observation'
    Assert-Equal (Convert-AtlasCounterNumber -1 100) $null 'Discard negative counters'
    Assert-Equal (Convert-AtlasCounterNumber ([double]::NaN) 100) $null 'Discard NaN'
    Assert-Equal (Convert-AtlasCounterNumber 101 100) $null 'Discard impossible percentages'

    # Diagnostic provider parser: no summing multiple GPU engines, unrelated clients,
    # non-3D engines or absent/invalid readings. Simulated safe local counter payloads.
    function Read-AtlasCimCounter($ClassName,$Property,$Filter) {
        switch ($ClassName) {
            'Win32_PerfFormattedData_PerfOS_Processor' {
                [pscustomobject]@{Name='_Total';PercentProcessorTime=46}
                [pscustomobject]@{Name='0';PercentProcessorTime=90}
                [pscustomobject]@{Name='1';PercentProcessorTime=2}
            }
            'Win32_PerfFormattedData_PerfOS_Memory' {
                [pscustomobject]@{AvailableMBytes=768;PagesInputPersec=12;PagesOutputPersec=0}
            }
            'Win32_PerfFormattedData_PerfDisk_PhysicalDisk' {
                [pscustomobject]@{Name='_Total';CurrentDiskQueueLength=0}
            }
            'Win32_PerfFormattedData_GPUPerformanceCounters_GPUEngine' {
                Assert-Equal ($Filter -like "*pid[[]_]32[[]_]*") $true 'GPU provider filter includes tracked PID'
                foreach ($spec in @(
                    @('pid_32_luid_0_eng_0_engtype_3D',20),
                    @('pid_32_luid_1_eng_1_engtype_3D',80),
                    @('pid_32_luid_0_eng_2_engtype_Copy',99),
                    @('pid_44_luid_1_eng_1_engtype_3D',0),
                    @('pid_999_luid_0_eng_2_engtype_3D',100),
                    @('pid_32_luid_0_eng_3_engtype_3D',105)
                )) { [pscustomobject]@{Name=$spec[0];UtilizationPercentage=$spec[1]} }
            }
        }
    }
    function Confirm-AtlasPlayerIdentity($Player) { $Player.ProcessId -eq 32 }
    $diagnostic = Read-AtlasDiagnosticCounters @($p11,$p2)
    Assert-Equal $diagnostic.SystemCpuPct 46 'Use total CPU counter'
    Assert-Equal $diagnostic.MaxCoreCpuPct 90 'Highest logical core utilization'
    Assert-Equal $diagnostic.LogicalProcessors 2 'Use logical CPU count from provider'
    Assert-Equal $diagnostic.PagesInputPerSec 12 'Page input rate'
    Assert-Equal $diagnostic.PagesOutputPerSec 0 'Zero output rate is preserved'
    Assert-Equal $diagnostic.DiskQueueLength 0 'Zero queue is preserved'
    Assert-Equal $diagnostic.GpuByPid['32'] 80 'Highest 3D GPU engine, not their sum'
    Assert-Equal $diagnostic.GpuByPid.ContainsKey('44') $false 'Exited or recycled GPU PID discarded'
    Assert-Equal $diagnostic.GpuByPid.ContainsKey('999') $false 'Foreign GPU entries discarded'
    # If CIM providers are unavailable, don't invent zeros or throw.
    function Read-AtlasCimCounter($ClassName,$Property,$Filter) {}
    $unavailable = Read-AtlasDiagnosticCounters @($p11,$p2)
    foreach ($name in @('SystemCpuPct','MaxCoreCpuPct','PagesInputPerSec','PagesOutputPerSec','AvailableMiB','DiskQueueLength')) {
        Assert-Equal $unavailable.$name $null "No synthetic value for missing $name"
    }
    Assert-Equal $unavailable.GpuByPid.Count 0 'Missing GPU provider has no readings'
    function Read-AtlasDiagnosticCounters($Players) {
        [pscustomobject]@{ SystemCpuPct=46; MaxCoreCpuPct=90; LogicalProcessors=2; TotalSystemMiB=8192; AvailableMiB=768
            PagesInputPerSec=12; PagesOutputPerSec=0; DiskQueueLength=0; GpuByPid=@{'32'=80} }
    }
    function Timed-Player($id,$start,$cpu,$seconds) {
        $p = Fake-Player $id $start 200
        $p.CpuSeconds = $cpu
        $p | Add-Member -NotePropertyName CpuTick -NotePropertyValue ([long]($seconds * [Diagnostics.Stopwatch]::Frequency))
        $p | Add-Member -NotePropertyName CapturedUtc -NotePropertyValue (([datetime]'2026-01-01').ToUniversalTime().AddSeconds($seconds).ToString('o'))
        return $p
    }
    $diagPath = Join-Path ([IO.Path]::GetTempPath()) ('atlas-monitor-diag-test-'+[guid]::NewGuid().ToString('N')+'.csv')
    try {
        Seed @(
            (Frame @((Timed-Player 32 1 4 1),(Timed-Player 44 2 3 1)) 768),
            (Frame @((Timed-Player 32 1 8 11),(Timed-Player 44 2 7 11)) 768),
            (Frame @((Timed-Player 44 2 10 21)) 768),
            (Frame @((Timed-Player 32 1 12 31),(Timed-Player 44 2 $null 31)) 768),
            (Frame @((Timed-Player 32 1 18 41),(Timed-Player 44 2 16 41)) 768),
            (Frame @((Timed-Player 32 5 0 51)) 768)
        )
        $rows = @(Invoke-AtlasHealthMonitor 10 1 $diagPath 0 0 0 -Diagnostics 3>&1)
        $data = @($rows | Where-Object { $_ -isnot [Management.Automation.WarningRecord] })
        Assert-Equal $data.Count 9 'Two initial clients only; reused PID excluded'
        Assert-Equal $data[0].ProcessCpuPct $null 'First process reading has no interval'
        Assert-Equal $data[2].ProcessCpuPct 20 'Actual 10-second CPU delta normalized by two logical CPUs, not configured interval'
        Assert-Equal $data[3].ProcessCpuPct 20 'Independent CPU state for second client'
        Assert-Equal $data[4].ProcessCpuPct 15 'Second process has its own CPU delta'
        Assert-Equal $data[5].ProcessCpuPct $null 'Missing process in prior sample resets its CPU interval'
        Assert-Equal $data[6].ProcessCpuPct $null 'Missing CPU counter yields blank interval'
        Assert-Equal $data[7].ProcessCpuPct 30 'New valid process CPU interval'
        Assert-Equal $data[8].ProcessCpuPct $null 'No average across missing CPU sample'
        Assert-Equal $data[0].TimestampUtc (Timed-Player 32 1 4 1).CapturedUtc 'Actual process sample timestamp'
        Assert-Equal $data[0].Gpu3dEnginePct 80 'GPU engine matched to process'
        Assert-Equal $data[1].Gpu3dEnginePct $null 'No matching GPU sample: blank, not zero'
        $dCsv = @(Import-Csv -LiteralPath $diagPath)
        Assert-Equal ($dCsv[0].PSObject.Properties.Name -join ',') 'TimestampUtc,ProcessId,ProcessStartUtc,WorkingSetMiB,PrivateMiB,PrivateDeltaMiB,AvailableSystemMiB,CpuTotalSeconds,HandleCount,Flags,SystemCpuPct,MaxCoreCpuPct,ProcessCpuPct,TotalSystemMiB,PagesInputPerSec,PagesOutputPerSec,DiskQueueLength,Gpu3dEnginePct' 'Diagnostic CSV appends exactly eight columns'
        Assert-Equal $dCsv[1].Gpu3dEnginePct '' 'Missing GPU remains an empty CSV field'
        Assert-Equal $dCsv[1].DiskQueueLength '0' 'Zero valid queues exported'
    } finally { if ([IO.File]::Exists($diagPath)) { [IO.File]::Delete($diagPath) } }
    $state = @{ LastCpu=42; LastTick=100 }
    Assert-Equal (Get-AtlasProcessCpuPct $state ([pscustomobject]@{CpuSeconds=2;CpuTick=101}) 2) $null 'Negative CPU delta not presented as utilization'
    Assert-Equal $state.LastCpu 2 'Reset interval on negative delta'
    'PASS: diagnostic schema, independent CPU intervals, public counter parsing, GPU identity, unavailable readings.'

    'PASS: monitor identity, independent baselines, CSV, thresholds, missing counters and bounded run.'
} finally { if ([IO.File]::Exists($path)) { [IO.File]::Delete($path) } }
