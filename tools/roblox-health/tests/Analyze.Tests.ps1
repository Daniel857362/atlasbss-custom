#Requires -Version 5.1
# Offline synthetic integration checks. No process queries or gameplay.
[CmdletBinding()]param()
$ErrorActionPreference='Stop'
Set-StrictMode -Version 2
$entry=Join-Path $PSScriptRoot '..\Analyze-RobloxHealth.ps1'
$tmp=Join-Path ([IO.Path]::GetTempPath()) ('atlas-analysis-test-'+[guid]::NewGuid().ToString('N'))
$null=[IO.Directory]::CreateDirectory($tmp)
$pass=0
$files=[Collections.Generic.List[string]]::new()
function Check([bool]$Condition,[string]$Label) {
    if (!$Condition) { throw "FAIL $Label" }
    $script:pass++
    Write-Host "PASS $Label"
}
function Refuses([scriptblock]$Action,[string]$Pattern,[string]$Label) {
    $msg=''
    try { $null=& $Action } catch {$msg=$_.Exception.Message}
    Check ($msg -match $Pattern) "$Label ($msg)"
}
function File([string]$Name,[string]$Contents) {
    $path=Join-Path $tmp $Name
    [IO.File]::WriteAllText($path,$Contents,[Text.UTF8Encoding]::new($false))
    $files.Add($path)
    return $path
}
function Out([string]$Name) {
    $path=Join-Path $tmp $Name
    $files.Add($path)
    return $path
}
function Run([string]$Path,[string]$JsonName,[hashtable]$Extra=@{}) {
    $json=Out $JsonName
    $console=& $entry -CsvPath $Path -OutputPath $json @Extra
    if ($console -notmatch '# Roblox health analysis') { throw 'No console report' }
    Get-Content -Raw -LiteralPath $json | ConvertFrom-Json
}
$legacyHeader='TimestampUtc,ProcessId,ProcessStartUtc,WorkingSetMiB,PrivateMiB,PrivateDeltaMiB,AvailableSystemMiB,CpuTotalSeconds,HandleCount,Flags'
$header=$legacyHeader+',SystemCpuPct,MaxCoreCpuPct,ProcessCpuPct,TotalSystemMiB,PagesInputPerSec,PagesOutputPerSec,DiskQueueLength,Gpu3dEnginePct'
function Sample([int]$Minute,[int]$PidN,[string]$Start,[string]$Private='1000',[string]$Free='2048',[string]$System='20',[string]$Core='30',[string]$InputPages='0',[string]$OutputPages='0',[string]$Disk='0.5',[string]$Gpu='10') {
    '2026-01-01T10:{0}:00Z,{1},{2},800,{3},0,{4},900,80,,{5},{6},10,16384,{7},{8},{9},{10}' -f $Minute.ToString('00'),$PidN,$Start,$Private,$Free,$System,$Core,$InputPages,$OutputPages,$Disk,$Gpu
}
try {
    $start='2026-01-01T09:00:00Z'; $start2='2026-01-01T10:20:00Z'
    $legacy=File 'legacy.csv' (@($legacyHeader,
        "2026-01-01T10:00:00Z,1,$start,900,1000,0,4096,1,80,",
        "2026-01-01T10:05:00Z,1,$start,1200,1300,300,4096,55,80,",
        "2026-01-01T10:10:00Z,1,$start,1500,1700,700,4000,100,81,") -join [Environment]::NewLine)
    $r=Run $legacy 'legacy.json'
    Check ($r.Sessions.Count -eq 1 -and $r.Sessions[0].Samples -eq 3) 'Legacy monitor CSV recognized'
    Check ($r.Sessions[0].Signals.PrivateMemoryGrowth.BestQualifiedRun.NetGrowthMiB -eq 700) 'Legacy sustained private growth'
    Check ($r.Sessions[0].Coverage.Gpu3dEnginePct.Present -eq $false -and $r.Sessions[0].Signals.Gpu3dEngineSaturation.Status -match '^Unknown') 'Missing GPU data never translated to zero'
    Check ($r.Sessions[0].Signals.LowRAMAndPaging.Status -match '^Unknown' -and $null -eq $r.FrameEvidence) 'No paging and timing data stay unknown'

    $rows=@($header,
        (Sample 0 42 $start '1000' '600' '91' '96' '30' '2' '2.1' '98'),
        (Sample 5 42 $start '1350' '600' '92' '97' '30' '0' '3' '97'),
        (Sample 10 42 $start '1800' '600' '93' '99' '50' '0' '3' '96'),
        (Sample 10 42 $start '100000'), # duplicate cannot inflate pressure or memory growth
        (Sample 20 42 $start2 '2500' '4000'),
        (Sample 25 42 $start2 '2500' '4000'),
        (Sample 30 42 $start2 '2500' '4000'),
        (Sample 5 99 $start '1000' '4000'),
        (Sample 10 99 $start '1000' '4000'),
        (Sample 15 99 $start '1000' '4000'))
    $extended=File 'extended.csv' ($rows -join [Environment]::NewLine)
    $r=Run $extended 'extended.json'
    Check ($r.Sessions.Count -eq 3) 'Two PIDs and reused PID remain three sessions'
    $first=@($r.Sessions | Where-Object {$_.ProcessId -eq 42 -and $_.Coverage.PrivateMiB.Min -eq 1000})[0]
    $replacement=@($r.Sessions | Where-Object {$_.ProcessId -eq 42 -and $_.Coverage.PrivateMiB.Min -eq 2500})[0]
    Check ($first.DuplicatesIgnored -eq 1 -and $first.Samples -eq 3 -and $first.Coverage.PrivateMiB.Max -eq 1800) 'Duplicate timestamp excluded from all indicators'
    foreach ($signal in @('PrivateMemoryGrowth','LowAvailableRAM','LowRAMAndPaging','SystemCpuSaturation','CoreCpuSaturation','Gpu3dEngineSaturation','DiskQueueClue')) {
        Check ($first.Signals.$signal.Status -eq 'Sustained signal') "Sustained indicator $signal"
        Check ($replacement.Signals.$signal.Status -eq 'Not observed in covered samples') "Replacement session unaffected: $signal"
    }
    Check ($first.Coverage.ProcessCpuPct.Valid -eq 3 -and $first.Coverage.ProcessCpuPct.Min -eq 10) 'Normalized process CPU kept as measured data'
    Check ($first.Signals.LowRAMAndPaging.LongestQualifiedRun.Samples -eq 3 -and $first.Signals.LowRAMAndPaging.LongestQualifiedRun.DurationSeconds -eq 600) 'Reports qualified observation duration and coverage'

    $spikes=File 'spikes.csv' (@($header,
        (Sample 0 10 $start '1000' '4096'),
        (Sample 5 10 $start '1800' '100' '99' '99' '999' '999' '99' '99'),
        (Sample 10 10 $start '1800.01' '4096'),
        (Sample 15 10 $start '1800.01' '4096')) -join [Environment]::NewLine)
    $r=Run $spikes 'spikes.json'
    $sig=$r.Sessions[0].Signals
    Check ($sig.PrivateMemoryGrowth.Status -eq 'Not observed in covered samples' -and $null -eq $sig.PrivateMemoryGrowth.BestQualifiedRun) 'One-off allocation jump and plateau not labeled sustained growth'
    foreach ($signal in @('LowAvailableRAM','LowRAMAndPaging','SystemCpuSaturation','CoreCpuSaturation','Gpu3dEngineSaturation','DiskQueueClue')) {
        Check ($sig.$signal.BreachSamples -eq 1 -and $sig.$signal.Status -eq 'Not observed in covered samples') "Transient spike not sustained $signal"
    }

    $gapped=File 'gapped.csv' (@($header,
        (Sample 0 10 $start '1000' '100' '99' '99' '99' '0' '5' '99'),
        (Sample 20 10 $start '1350' '100' '99' '99' '99' '0' '5' '99'),
        (Sample 40 10 $start '1800' '100' '99' '99' '99' '0' '5' '99')) -join [Environment]::NewLine)
    $r=Run $gapped 'gapped.json'
    Check ($r.Sessions[0].GapCount -eq 2 -and $r.Sessions[0].MaxObservedGapSeconds -eq 1200) 'Gaps measured'
    Check ($r.Sessions[0].Signals.PrivateMemoryGrowth.Status -match '^Unknown' -and $r.Sessions[0].Signals.SystemCpuSaturation.Status -match '^Unknown') 'Sustained signals never bridge gap'

    $broken=File 'broken.csv' (@($header,
        (Sample 0 10 $start 'NaN' '' 'Infinity' '120' '-3' '' 'no' '-1'),
        (Sample 5 10 $start '' '100' '' '' '' '0' '' ''),
        (Sample 10 10 $start '1200' '100' '20' '30' '' '0' '0' '5'),
        (Sample 15 10 $start '1200' '20000' '20' '30' '' '' '0' '5'), # available > total unusable for pressure
        (Sample 20 10 '2026-01-01T10:25:00Z'), # before process start
        ('2026-01-01T10:00:00,10,'+$start+',1,1,0,1,0,1,,1,1,1,1,1,1,1,1'), # no timezone
        'incomplete,row') -join [Environment]::NewLine)
    $r=Run $broken 'broken.json'
    Check ($r.ResourceData.Records -eq 7 -and $r.ResourceData.MalformedRecords -eq 1 -and $r.ResourceData.InvalidIdentityRows -eq 2) 'Malformed row and invalid identity counted separately'
    $c=$r.Sessions[0].Coverage
    Check ($c.PrivateMiB.Invalid -eq 1 -and $c.PrivateMiB.Missing -eq 1 -and $c.PrivateMiB.Valid -eq 2) 'Blank and malformed numeric values counted separately'
    Check ($c.Gpu3dEnginePct.Invalid -eq 1 -and $c.SystemCpuPct.Invalid -eq 1 -and $c.MaxCoreCpuPct.Invalid -eq 1) 'NaN, infinity, negative percentages and >100 rejected'
    Check ($r.Sessions[0].Signals.LowRAMAndPaging.ValidSamples -eq 0 -and $r.Sessions[0].Signals.LowAvailableRAM.ValidSamples -eq 2) 'Missing paging rate and inconsistent RAM do not trigger inference'

    $frames=File 'frames.csv' (@(
        'TimestampUtc,FrameTimeMs,ProcessId',
        '2026-01-01T10:05:05Z,70,42',
        '2026-01-01T10:05:05Z,10,42',
        '2026-01-01T10:10:01Z,90,',
        '2026-01-01T10:40:00Z,100,42',
        '2026-01-01T10:10:02Z,50,100',
        '2026-01-01T11:10:01+01:00,51,99',
        '2026-01-01T10:05:05,80,42',
        '2026-01-01T10:05:05Z,NaN,42',
        '2026-01-01T10:05:05Z,70,wat',
        'short,row') -join [Environment]::NewLine)
    $r=Run $extended 'events.json' @{FrameCsvPath=$frames;StutterUtc=@('2026-01-01T11:05:20+01:00','2026-01-01T10:40:05Z')}
    Check ($r.UserMarkers[0].Kind -eq 'User-observed marker' -and $null -eq $r.UserMarkers[0].FrameTimeMs -and $r.UserMarkers[0].CandidateSessionCount -eq 2) 'Offset marker normalized and multiple candidate sessions labeled'
    Check ($r.UserMarkers[1].MatchStatus -eq 'No sample within tolerance') 'Unmatched marker does not snap to distant sample'
    $f=$r.FrameEvidence
    Check ($f.ValidFrames -eq 6 -and $f.LongFrames -eq 5 -and $f.InvalidFrames -eq 3 -and $f.MalformedRecords -eq 1 -and $f.MaxFrameTimeMs -eq 100) 'Measured frame evidence: correct long frame threshold and invalid counts'
    $seventy=@($f.Examples | Where-Object {$_.FrameTimeMs -eq 70})[0]
    Check ($seventy.CandidateSessionCount -eq 1 -and $seventy.ResourceSamples[0].ProcessId -eq 42 -and $seventy.ResourceSamples[0].SampleMinusEventSeconds -eq -5) 'PID-scoped frame matches nearest measured sample'
    $ninety=@($f.Examples | Where-Object {$_.FrameTimeMs -eq 90})[0]
    Check ($ninety.MatchStatus -eq 'Multiple possible sessions' -and $ninety.ResourceSamples.Count -eq 2) 'Unscoped frame is visibly ambiguous'
    Check ($f.Examples[0].MatchStatus -eq 'No sample within tolerance' -and $f.Examples[0].FrameTimeMs -eq 100) 'Measured long frame remains valid evidence without resource match'

    $quote=File 'malformed-quote.csv' (@($legacyHeader,
        "2026-01-01T10:00:00Z,1,$start,900,1000,0,4096,1,80,",
        'bad,"unterminated') -join [Environment]::NewLine)
    $r=Run $quote 'quote.json'
    Check ($r.ResourceData.MalformedRecords -eq 1 -and $r.Sessions[0].Samples -eq 1) 'Malformed quoted CSV record counted without inventing fields'
    $relativeFrames=File 'relative-frames.csv' "TimestampUtc,FrameTimeMs`n123.456,30"
    $r=Run $legacy 'relative.json' @{FrameCsvPath=$relativeFrames}
    Check ($r.FrameEvidence.ValidFrames -eq 0 -and $r.FrameEvidence.InvalidFrames -eq 1 -and $r.FrameEvidence.LongFrames -eq 0) 'Relative frame timestamps refused without guessing wall time'
    $single=File 'one.csv' (@($header,
        (Sample 0 10 $start '1000' '100' '99' '99' '99' '99' '10' '99')) -join [Environment]::NewLine)
    $r=Run $single 'single.json'
    Check ($r.Sessions[0].Signals.LowRAMAndPaging.Status -match '^Unknown' -and $r.Sessions[0].Signals.LowRAMAndPaging.BreachSamples -eq 1) 'Single simultaneous pressure sample remains insufficient'
    $md=Out 'report.md'
    $report=& $entry -CsvPath $extended -OutputPath $md -FrameCsvPath $frames
    Check (([IO.File]::ReadAllText($md) -match 'not proof of cache problems') -and ($report -match 'Timing evidence')) 'Markdown and console contain limitations'
    $oldText=[IO.File]::ReadAllText($md)
    Refuses { & $entry -CsvPath $legacy -OutputPath $md } 'already exists' 'Output refuses overwrite'
    Check ([IO.File]::ReadAllText($md) -ceq $oldText) 'Existing report unchanged'
    Refuses { & $entry -CsvPath $legacy -StutterUtc '2026-01-01T10:00:00' } 'Invalid stutter marker' 'Ambiguous user time rejected'
    $invalidHeader=File 'invalid.csv' "Timestamp,PID,NoTime"
    Refuses { & $entry -CsvPath $invalidHeader } 'missing' 'Required header enforced'
    $empty=File 'empty.csv' $legacyHeader
    $r=Run $empty 'empty.json'
    Check ($r.ResourceData.Records -eq 0 -and $r.Sessions.Count -eq 0) 'Empty recording remains no evidence'
    Write-Output "Analyzer tests: $pass passed"
} finally {
    # Delete only the individually created fixture files, not user directories.
    foreach ($p in $files) {
        if ([IO.Path]::GetDirectoryName([IO.Path]::GetFullPath($p)) -cne $tmp) { throw 'Unexpected fixture path' }
        if ([IO.File]::Exists($p)) { [IO.File]::Delete($p) }
    }
    [IO.Directory]::Delete($tmp)
}
