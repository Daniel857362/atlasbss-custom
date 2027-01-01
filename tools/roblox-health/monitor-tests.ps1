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
function Start-Sleep([int]$Seconds) { $script:sleeps++ }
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
    'PASS: monitor identity, independent baselines, CSV, thresholds, missing counters and bounded run.'
} finally { if ([IO.File]::Exists($path)) { [IO.File]::Delete($path) } }
