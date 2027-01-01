#Requires -Version 5.1
# Offline-only analysis. Reads user-specified local CSV(s); does not query/play/control Roblox.
[CmdletBinding()]
param(
    [Parameter(Mandatory=$true)][string]$CsvPath,
    [string[]]$StutterUtc = @(),
    [string]$FrameCsvPath,
    [string]$OutputPath,
    [ValidateRange(1,86400)][int]$MaxGapSeconds=900,
    [ValidateRange(0,86400)][int]$MatchToleranceSeconds=150,
    [ValidateRange(1,86400)][int]$GrowthWindowSeconds=600,
    [ValidateRange(1,1048576)][double]$GrowthMiB=512,
    [ValidateRange(1,86400)][int]$PressureWindowSeconds=10,
    [ValidateRange(1,1048576)][double]$LowFreeMiB=1024,
    [ValidateRange(0,100)][double]$LowFreePct=10,
    [ValidateRange(0.001,1000000000)][double]$PagingPagesPerSec=20,
    [ValidateRange(1,100)][double]$SystemCpuThresholdPct=90,
    [ValidateRange(1,100)][double]$CoreCpuThresholdPct=95,
    [ValidateRange(1,100)][double]$GpuThresholdPct=95,
    [ValidateRange(0.01,1000000)][double]$DiskQueueThreshold=2,
    [ValidateRange(0.1,600000)][double]$LongFrameMs=50
)
Set-StrictMode -Version 2
$ErrorActionPreference='Stop'
$metricNames=@('WorkingSetMiB','PrivateMiB','PrivateDeltaMiB','AvailableSystemMiB','CpuTotalSeconds','HandleCount','SystemCpuPct','MaxCoreCpuPct','ProcessCpuPct','TotalSystemMiB','PagesInputPerSec','PagesOutputPerSec','DiskQueueLength','Gpu3dEnginePct')

function Resolve-HealthLocalPath([string]$Path,[string[]]$Extensions,[switch]$NewFile) {
    $provider=$null; $drive=$null
    $full=$ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($Path,[ref]$provider,[ref]$drive)
    if ($provider.Name -ne 'FileSystem' -or $full -notmatch '\A[a-z]:\\' -or
        $full.Substring(2).Contains(':') -or [IO.Path]::GetExtension($full) -notin $Extensions) {
        throw 'Use an ordinary local file with the expected extension (not a device, stream or network path).'
    }
    $di=[IO.DriveInfo]::new([IO.Path]::GetPathRoot($full))
    if ($di.DriveType -notin @([IO.DriveType]::Fixed,[IO.DriveType]::Removable,[IO.DriveType]::Ram)) { throw 'Use a local drive.' }
    $item=[IO.DirectoryInfo]::new([IO.Path]::GetDirectoryName($full))
    $parents=[Collections.Generic.Stack[string]]::new()
    while ($null -ne $item) { $parents.Push($item.FullName); $item=$item.Parent }
    while ($parents.Count) {
        $p=$parents.Pop()
        $attrs=[IO.File]::GetAttributes($p)
        if (($attrs -band [IO.FileAttributes]::ReparsePoint) -or !(($attrs -band [IO.FileAttributes]::Directory))) { throw "Not a plain directory: $p" }
    }
    if ($NewFile) {
        # CreateNew below is the final guard against preexisting files or links.
        try { $null=[IO.File]::GetAttributes($full); throw 'Output already exists; choose a different filename.' }
        catch [IO.FileNotFoundException] {}
        catch [IO.DirectoryNotFoundException] { throw 'Output directory must already exist.' }
    } else {
        $attrs=[IO.File]::GetAttributes($full)
        if (($attrs -band [IO.FileAttributes]::ReparsePoint) -or ($attrs -band [IO.FileAttributes]::Directory)) { throw 'Not an ordinary file.' }
    }
    return $full
}

function Read-BoundedCsv([string]$File,[string[]]$Required,[int]$MaxRows) {
    # Snapshot at most 32 MiB of the named file. No network or recursive discovery.
    $full=Resolve-HealthLocalPath $File @('.csv')
    $stream=[IO.File]::Open($full,[IO.FileMode]::Open,[IO.FileAccess]::Read,[IO.FileShare]::ReadWrite)
    try {
        $length=$stream.Length
        if ($length -gt 32MB) { throw 'CSV is larger than 32 MiB. Export a smaller time range.' }
        $bytes=New-Object 'byte[]' ([int]$length)
        $offset=0
        while ($offset -lt $length) {
            $read=$stream.Read($bytes,$offset,[int]($length-$offset))
            if ($read -eq 0) { throw 'CSV changed during snapshot; finish the recording and retry.' }
            $offset += $read
        }
    } finally { $stream.Dispose() }
    $str=[Text.UTF8Encoding]::new($false,$true).GetString($bytes).TrimStart([char]0xFEFF)
    Add-Type -AssemblyName Microsoft.VisualBasic -ErrorAction Stop
    $reader=[Microsoft.VisualBasic.FileIO.TextFieldParser]::new([IO.StringReader]::new($str))
    $reader.SetDelimiters(',')
    $reader.HasFieldsEnclosedInQuotes=$true
    $reader.TrimWhiteSpace=$true
    $rows=[Collections.Generic.List[object]]::new()
    $bad=0; $records=0
    try {
        if ($reader.EndOfData) { throw 'CSV is empty (no header).' }
        $header=$reader.ReadFields()
        $index=@{}
        for ($i=0; $i -lt $header.Length; $i++) {
            if (!$header[$i] -or $index.ContainsKey($header[$i])) { throw 'CSV contains a blank or duplicate header.' }
            $index[$header[$i]]=$i
        }
        foreach ($name in $Required) { if (!$index.ContainsKey($name)) { throw "CSV is missing '$name'." } }
        $lastErrorLine=-1
        while (!$reader.EndOfData) {
            if (++$records -gt $MaxRows) { throw "CSV exceeds the limit of $MaxRows data records. Export a smaller time range." }
            try { $fields=$reader.ReadFields() }
            catch [Microsoft.VisualBasic.FileIO.MalformedLineException] {
                if ($reader.ErrorLineNumber -le $lastErrorLine) { throw 'CSV parser could not recover. Export a valid CSV.' }
                $lastErrorLine=$reader.ErrorLineNumber
                $bad++; continue
            }
            if ($fields.Length -ne $header.Length) { $bad++; continue }
            $rows.Add($fields)
        }
    } finally { $reader.Dispose() }
    [pscustomobject]@{ Rows=$rows.ToArray(); Index=$index; BadRecords=$bad; Records=$records }
}

function Get-Field($Csv,$Row,[string]$Name) {
    if ($Csv.Index.ContainsKey($Name)) { return $Row[$Csv.Index[$Name]] }
    return $null
}

function Get-Time([string]$Value) {
    # Explicit timezone required; timestamps without an offset are ambiguous.
    if (!$Value -or $Value -notmatch '(?i)\A\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}(?:\.\d{1,7})?(?:Z|[+-]\d{2}:\d{2})\z') { return $null }
    $t=[DateTimeOffset]::MinValue
    if ([DateTimeOffset]::TryParse($Value,[cultureinfo]::InvariantCulture,[Globalization.DateTimeStyles]::None,[ref]$t)) { return $t.UtcDateTime }
    return $null
}

function Get-ProcessNumber([string]$Value) {
    $n=0
    if ($Value -match '\A[0-9]+\z' -and [int]::TryParse($Value,[Globalization.NumberStyles]::None,[cultureinfo]::InvariantCulture,[ref]$n) -and $n -gt 0) { return $n }
    return $null
}

function Get-Number([string]$Value,[double]$Maximum=[double]::MaxValue,[switch]$Signed) {
    if ([string]::IsNullOrWhiteSpace($Value)) { return $null }
    $n=0.0
    if (![double]::TryParse($Value,[Globalization.NumberStyles]::Float,[cultureinfo]::InvariantCulture,[ref]$n) -or
        [double]::IsNaN($n) -or [double]::IsInfinity($n) -or (!$Signed -and $n -lt 0) -or [math]::Abs($n) -gt $Maximum) { return $null }
    return $n
}

function Get-Iso([DateTime]$Date) { return $Date.ToString('o',[cultureinfo]::InvariantCulture) }

function Read-ResourceSessions($Csv) {
    $pidColumn=if ($Csv.Index.ContainsKey('ProcessId')) { 'ProcessId' } elseif ($Csv.Index.ContainsKey('PID')) { 'PID' } else { throw 'Resource CSV must include ProcessId (or PID).' }
    $sessions=@{}
    $badIdentity=0
    foreach ($row in $Csv.Rows) {
        $ts=Get-Time (Get-Field $Csv $row 'TimestampUtc')
        $start=Get-Time (Get-Field $Csv $row 'ProcessStartUtc')
        $pidNumber=Get-ProcessNumber (Get-Field $Csv $row $pidColumn)
        if ($null -eq $ts -or $null -eq $start -or $null -eq $pidNumber -or $ts -lt $start) { $badIdentity++; continue }
        $key='{0}/{1}' -f $pidNumber,(Get-Iso $start)
        if (!$sessions.ContainsKey($key)) {
            if ($sessions.Count -ge 128) { throw 'Too many sessions (max 128); export a smaller set.' }
            $sessions[$key]=[pscustomobject]@{ProcessId=$pidNumber;ProcessStartUtc=(Get-Iso $start);
                Rows=[Collections.Generic.List[object]]::new(); Seen=@{}; DuplicateRows=0 }
        }
        $session=$sessions[$key]
        if ($session.Seen.ContainsKey($ts.Ticks)) { $session.DuplicateRows++; continue }
        $session.Seen[$ts.Ticks]=$true
        $data=[ordered]@{ Time=$ts }
        foreach ($name in $metricNames) {
            $raw=Get-Field $Csv $row $name
            $max=if ($name.EndsWith('Pct')) { 100 } else { 1e15 }
            $v=Get-Number $raw $max -Signed:($name -eq 'PrivateDeltaMiB')
            if ($name -eq 'TotalSystemMiB' -and $v -eq 0) { $v=$null }
            $data[$name]=$v
            $data["$name.Invalid"]=($null -eq $v -and ![string]::IsNullOrWhiteSpace($raw))
        }
        $session.Rows.Add([pscustomobject]$data)
    }
    [pscustomobject]@{ Sessions=@($sessions.Values | Sort-Object ProcessStartUtc,ProcessId); BadIdentityRows=$badIdentity }
}

function Get-Coverage($Rows,[string]$Name,[bool]$ColumnPresent) {
    $valid=0; $invalid=0; $min=$null; $max=$null
    foreach ($row in $Rows) {
        $v=$row.$Name
        if ($row."$Name.Invalid") { $invalid++ }
        if ($null -eq $v) { continue }
        $valid++
        if ($null -eq $min -or $v -lt $min) { $min=$v }
        if ($null -eq $max -or $v -gt $max) { $max=$v }
    }
    [pscustomobject]@{Present=$ColumnPresent; Valid=$valid; Missing=$Rows.Count-$valid-$invalid; Invalid=$invalid; Min=$min; Max=$max}
}

function New-Run($Start,$End,[int]$Count) {
    [pscustomobject]@{FromUtc=(Get-Iso $Start.Time);ToUtc=(Get-Iso $End.Time);Samples=$Count;DurationSeconds=[math]::Round(($End.Time-$Start.Time).TotalSeconds,3)}
}

function Get-SustainedSignal($Rows,[scriptblock]$Predicate) {
    # A breach must last over a contiguous run of >=3 samples; missing values
    # and excessive intervals split runs rather than filling gaps with guesses.
    $known=0; $high=0; $qualified=$null; $observed=$false
    $knownFirst=$null; $knownCount=0; $highFirst=$null; $highCount=0
    $previous=$null
    foreach ($row in $Rows) {
        if ($null -ne $previous -and ($row.Time-$previous.Time).TotalSeconds -gt $MaxGapSeconds) {
            $knownFirst=$highFirst=$null; $knownCount=$highCount=0
        }
        $previous=$row
        $state=& $Predicate $row
        if ($null -eq $state) { $knownFirst=$highFirst=$null; $knownCount=$highCount=0; continue }
        $known++
        if ($null -eq $knownFirst) { $knownFirst=$row }
        $knownCount++
        if ($knownCount -ge 3 -and ($row.Time-$knownFirst.Time).TotalSeconds -ge $PressureWindowSeconds) { $observed=$true }
        if (!$state) { $highFirst=$null; $highCount=0; continue }
        $high++
        if ($null -eq $highFirst) { $highFirst=$row }
        $highCount++
        if ($highCount -ge 3 -and ($row.Time-$highFirst.Time).TotalSeconds -ge $PressureWindowSeconds) {
            $run=New-Run $highFirst $row $highCount
            if ($null -eq $qualified -or $run.DurationSeconds -gt $qualified.DurationSeconds) { $qualified=$run }
        }
    }
    $status=if ($null -ne $qualified) { 'Sustained signal' } elseif ($observed) { 'Not observed in covered samples' } else { 'Unknown (insufficient contiguous coverage)' }
    [pscustomobject]@{Status=$status;ValidSamples=$known;BreachSamples=$high;LongestQualifiedRun=$qualified}
}

function Get-PrivateGrowth($Rows) {
    # Sustained private allocation growth, not equivalent to a memory leak.
    # Require >=3 points, >=2 increases, >=GrowthWindowSeconds, and net growth.
    # Require two meaningful gains (>=10% of threshold), including the closing
    # sample; a one-off jump followed by a plateau cannot qualify. Drops
    # >10% of threshold reset the run.
    $observed=$false; $best=$null; $known=0
    $prev=$null; $knownFirst=$null; $knownCount=0
    $origin=$null; $count=0; $increases=0
    $dropTolerance=$GrowthMiB/10
    foreach ($row in $Rows) {
        if ($null -eq $row.PrivateMiB) { $prev=$knownFirst=$origin=$null; $knownCount=$count=$increases=0; continue }
        $known++
        if ($null -ne $prev -and ($row.Time-$prev.Time).TotalSeconds -gt $MaxGapSeconds) { $prev=$knownFirst=$origin=$null; $knownCount=$count=$increases=0 }
        if ($null -eq $knownFirst) { $knownFirst=$row }
        $knownCount++
        if ($knownCount -ge 3 -and ($row.Time-$knownFirst.Time).TotalSeconds -ge $GrowthWindowSeconds) { $observed=$true }
        if ($null -eq $origin -or ($null -ne $prev -and ($prev.PrivateMiB-$row.PrivateMiB) -gt $dropTolerance)) {
            $origin=$row; $count=1; $increases=0
        } else {
            $count++
            if (($row.PrivateMiB-$prev.PrivateMiB) -ge $dropTolerance) { $increases++ }
        }
        $net=$row.PrivateMiB-$origin.PrivateMiB
        if ($count -ge 3 -and $increases -ge 2 -and $net -ge $GrowthMiB -and ($row.PrivateMiB-$prev.PrivateMiB) -ge $dropTolerance -and ($row.Time-$origin.Time).TotalSeconds -ge $GrowthWindowSeconds) {
            if ($null -eq $best -or $net -gt $best.NetGrowthMiB) {
                $run=New-Run $origin $row $count
                $best=[pscustomobject]@{FromUtc=$run.FromUtc;ToUtc=$run.ToUtc;DurationSeconds=$run.DurationSeconds;Samples=$count;Increases=$increases;NetGrowthMiB=[math]::Round($net,2)}
            }
        }
        $prev=$row
    }
    $status=if ($null -ne $best) {'Sustained signal'} elseif ($observed) {'Not observed in covered samples'} else {'Unknown (insufficient contiguous coverage)'}
    [pscustomobject]@{Status=$status;ValidSamples=$known;BestQualifiedRun=$best}
}

function Get-LowFree($row) {
    if ($null -eq $row.AvailableSystemMiB) { return $null }
    if ($null -ne $row.TotalSystemMiB -and $row.AvailableSystemMiB -gt $row.TotalSystemMiB) { return $null }
    return ($row.AvailableSystemMiB -le $LowFreeMiB -or
        ($null -ne $row.TotalSystemMiB -and 100*$row.AvailableSystemMiB/$row.TotalSystemMiB -le $LowFreePct))
}

function Get-Paging($row) {
    # A known high input or output rate is enough for a positive observation.
    # If only one rate is available and below threshold, a negative is unknown.
    if (($null -ne $row.PagesInputPerSec -and $row.PagesInputPerSec -ge $PagingPagesPerSec) -or
        ($null -ne $row.PagesOutputPerSec -and $row.PagesOutputPerSec -ge $PagingPagesPerSec)) { return $true }
    if ($null -eq $row.PagesInputPerSec -or $null -eq $row.PagesOutputPerSec) { return $null }
    return $false
}

function Get-Threshold($Value,[double]$Threshold) {
    if ($null -eq $Value) { return $null }
    return ($Value -ge $Threshold)
}

function Summarize-ResourceSession($Session,$Csv) {
    $rows=@($Session.Rows.ToArray() | Sort-Object Time)
    $coverage=[ordered]@{}
    foreach ($metric in $metricNames) { $coverage[$metric]=Get-Coverage $rows $metric ($Csv.Index.ContainsKey($metric)) }
    $gaps=0; $maxGap=0
    for ($i=1; $i -lt $rows.Count; $i++) {
        $gap=($rows[$i].Time-$rows[$i-1].Time).TotalSeconds
        if ($gap -gt $MaxGapSeconds) { $gaps++ }
        $maxGap=[math]::Max($maxGap,$gap)
    }
    $signals=[ordered]@{
        PrivateMemoryGrowth=(Get-PrivateGrowth $rows)
        LowAvailableRAM=(Get-SustainedSignal $rows {param($r) Get-LowFree $r})
        LowRAMAndPaging=(Get-SustainedSignal $rows {param($r)
            $low=Get-LowFree $r; $page=Get-Paging $r
            if ($null -eq $low -or $null -eq $page) { return $null }
            return ($low -and $page)
        })
        SystemCpuSaturation=(Get-SustainedSignal $rows {param($r) Get-Threshold $r.SystemCpuPct $SystemCpuThresholdPct})
        CoreCpuSaturation=(Get-SustainedSignal $rows {param($r) Get-Threshold $r.MaxCoreCpuPct $CoreCpuThresholdPct})
        Gpu3dEngineSaturation=(Get-SustainedSignal $rows {param($r) Get-Threshold $r.Gpu3dEnginePct $GpuThresholdPct})
        DiskQueueClue=(Get-SustainedSignal $rows {param($r) Get-Threshold $r.DiskQueueLength $DiskQueueThreshold})
    }
    $Session.Rows.Clear()
    # Internal lookup gets sorted data; only aggregate report is serialized.
    foreach ($row in $rows) { $Session.Rows.Add($row) }
    [pscustomobject]@{ProcessId=$Session.ProcessId;ProcessStartUtc=$Session.ProcessStartUtc;
        FirstSampleUtc=(Get-Iso $rows[0].Time);LastSampleUtc=(Get-Iso $rows[-1].Time);Samples=$rows.Count;
        DuplicatesIgnored=$Session.DuplicateRows;GapCount=$gaps;MaxObservedGapSeconds=[math]::Round($maxGap,3);
        Coverage=$coverage;Signals=$signals}
}

function Find-NearestResource($Session,[datetime]$Time) {
    $rows=$Session.Rows
    if ($Time -lt (Get-Time $Session.ProcessStartUtc)) { return $null }
    $left=0; $right=$rows.Count-1
    while ($left -lt $right) {
        $middle=[int][math]::Floor(($left+$right)/2)
        if ($rows[$middle].Time -lt $Time) { $left=$middle+1 } else { $right=$middle }
    }
    $best=$rows[$left]
    if ($left -gt 0 -and [math]::Abs(($rows[$left-1].Time-$Time).TotalSeconds) -le [math]::Abs(($best.Time-$Time).TotalSeconds)) { $best=$rows[$left-1] }
    $distance=($best.Time-$Time).TotalSeconds
    if ([math]::Abs($distance) -gt $MatchToleranceSeconds) { return $null }
    $snapshot=[ordered]@{
        ProcessId=$Session.ProcessId;ProcessStartUtc=$Session.ProcessStartUtc;
        SampleUtc=(Get-Iso $best.Time);SampleMinusEventSeconds=[math]::Round($distance,3)
    }
    foreach ($metric in $metricNames) { $snapshot[$metric]=$best.$metric }
    [pscustomobject]$snapshot
}

function Get-Observation([datetime]$Time,$EventPid,[string]$Kind,$FrameMs,$Sessions) {
    $matches=@(foreach ($session in $Sessions) {
        if ($null -ne $EventPid -and $EventPid -ne $session.ProcessId) { continue }
        $nearest=Find-NearestResource $session $Time
        if ($null -ne $nearest) { $nearest }
    })
    [pscustomobject]@{
        Kind=$Kind;TimestampUtc=(Get-Iso $Time);ProcessId=$EventPid;FrameTimeMs=$FrameMs;
        MatchStatus=$(if (!$matches.Count) {'No sample within tolerance'} elseif ($matches.Count -gt 1) {'Multiple possible sessions'} else {'Nearby sample, not causal evidence'});
        CandidateSessionCount=$matches.Count;OmittedResourceMatches=[math]::Max(0,$matches.Count-10)
        ResourceSamples=@($matches | Sort-Object @{Expression={ [math]::Abs($_.SampleMinusEventSeconds) }} | Select-Object -First 10)
    }
}

function Read-FrameEvidence($Csv,$Sessions) {
    $valid=0; $bad=0; $long=0; $max=$null
    $longest=[Collections.Generic.List[object]]::new()
    $pidColumn=if ($Csv.Index.ContainsKey('ProcessId')) {'ProcessId'} elseif ($Csv.Index.ContainsKey('PID')) {'PID'} else {$null}
    foreach ($row in $Csv.Rows) {
        $time=Get-Time (Get-Field $Csv $row 'TimestampUtc')
        $ms=Get-Number (Get-Field $Csv $row 'FrameTimeMs') 600000
        $pidNumber=$null
        if ($pidColumn) {
            $raw=Get-Field $Csv $row $pidColumn
            if (![string]::IsNullOrWhiteSpace($raw)) {
                $pidNumber=Get-ProcessNumber $raw
                if ($null -eq $pidNumber) { $bad++; continue }
            }
        }
        if ($null -eq $time -or $null -eq $ms -or $ms -le 0) { $bad++; continue }
        $valid++
        if ($null -eq $max -or $ms -gt $max) { $max=$ms }
        if ($ms -lt $LongFrameMs) { continue }
        $long++
        $longest.Add([pscustomobject]@{Time=$time;FrameMs=$ms;ProcessId=$pidNumber})
    }
    $exampleLimit=50
    $examples=@($longest.ToArray() | Sort-Object @{Expression='FrameMs';Descending=$true},Time | Select-Object -First $exampleLimit)
    $events=@(foreach ($frame in $examples) { Get-Observation $frame.Time $frame.ProcessId 'Measured long frame' $frame.FrameMs $Sessions })
    [pscustomobject]@{
        ValidFrames=$valid;MalformedRecords=$Csv.BadRecords;InvalidFrames=$bad;LongFrames=$long;MaxFrameTimeMs=$max;
        ThresholdMs=$LongFrameMs;ExamplesLimit=$exampleLimit;OmittedLongFrameExamples=[math]::Max(0,$long-$events.Count);Examples=$events
    }
}

function Format-HealthMarkdown($Report) {
    $lines=[Collections.Generic.List[string]]::new()
    $lines.Add('# Roblox health analysis')
    $lines.Add('')
    $lines.Add($Report.Interpretation)
    $lines.Add('')
    $lines.Add("Resource CSV: $($Report.ResourceData.Records) records; $($Report.ResourceData.MalformedRecords) malformed, $($Report.ResourceData.InvalidIdentityRows) invalid identity/time; $($Report.Sessions.Count) session(s).")
    $lines.Add("Run settings: " + (($Report.Thresholds.PSObject.Properties | ForEach-Object {"$($_.Name)=$($_.Value)"}) -join ', '))
    foreach ($session in $Report.Sessions) {
        $lines.Add('')
        $lines.Add("## PID $($session.ProcessId), started $($session.ProcessStartUtc)")
        $lines.Add("$($session.Samples) distinct observations ($($session.FirstSampleUtc) to $($session.LastSampleUtc)); duplicates ignored: $($session.DuplicatesIgnored); large gaps: $($session.GapCount) (maximum interval: $($session.MaxObservedGapSeconds) s).")
        $lines.Add('')
        $lines.Add('| Indicator | Result | Valid samples | Observation |')
        $lines.Add('|---|---|---:|---|')
        foreach ($item in $session.Signals.GetEnumerator()) {
            $s=$item.Value
            if ($item.Key -eq 'PrivateMemoryGrowth') {
                $run=$s.BestQualifiedRun
                $detail=if ($null -ne $run) { "$($run.NetGrowthMiB) MiB; $($run.Samples) samples over $($run.DurationSeconds) s ($($run.FromUtc) to $($run.ToUtc))" } else {'-'}
            } else {
                $run=$s.LongestQualifiedRun
                $detail="$($s.BreachSamples) breached"
                if ($null -ne $run) { $detail+="; $($run.Samples) samples over $($run.DurationSeconds) s ($($run.FromUtc) to $($run.ToUtc))" }
            }
            $lines.Add("| $($item.Key) | $($s.Status) | $($s.ValidSamples)/$($session.Samples) | $detail |")
        }
        $lines.Add('')
        $lines.Add('| Counter | Present | Valid | Missing | Invalid | Min | Max |')
        $lines.Add('|---|---|---:|---:|---:|---:|---:|')
        foreach ($item in $session.Coverage.GetEnumerator()) {
            $c=$item.Value
            $lines.Add("| $($item.Key) | $($c.Present) | $($c.Valid) | $($c.Missing) | $($c.Invalid) | $($c.Min) | $($c.Max) |")
        }
    }
    $lines.Add('')
    $lines.Add('## Timing evidence')
    if ($null -eq $Report.FrameEvidence) { $lines.Add('No measured frame times supplied. Actual FPS/stutter cannot be inferred. User markers, if supplied, are observations only.') }
    else {
        $f=$Report.FrameEvidence
        $lines.Add("$($f.LongFrames)/$($f.ValidFrames) valid measured frame records met the >= $($f.ThresholdMs) ms threshold. Max frame time: $($f.MaxFrameTimeMs) ms. Invalid: $($f.InvalidFrames); malformed: $($f.MalformedRecords). Showing up to $($f.ExamplesLimit) longest examples; omitted: $($f.OmittedLongFrameExamples).")
        $lines.Add('Measurement validity and timezone are the responsibility of the supplied capture; these figures are not a proof of cause.')
    }
    $observations=@($Report.UserMarkers)
    if ($null -ne $Report.FrameEvidence) { $observations+=@($Report.FrameEvidence.Examples) }
    foreach ($e in $observations) {
        $suffix=if ($null -ne $e.FrameTimeMs) {" ($($e.FrameTimeMs) ms)"} else {''}
        $lines.Add("- $($e.Kind): $($e.TimestampUtc)$suffix - $($e.MatchStatus)")
        if ($e.OmittedResourceMatches -gt 0) { $lines.Add("  - Omitted $($e.OmittedResourceMatches) additional candidate sessions.") }
        foreach ($m in $e.ResourceSamples) {
            $values=@(foreach ($metric in $metricNames) { if ($null -ne $m.$metric) { "$metric=$($m.$metric)" } })
            $lines.Add("  - PID $($m.ProcessId), start $($m.ProcessStartUtc), nearby sample $($m.SampleUtc) (offset $($m.SampleMinusEventSeconds) s): $($values -join ', ')")
        }
    }
    return ($lines -join [Environment]::NewLine)
}

if ($StutterUtc.Count -gt 100) { throw 'Provide at most 100 observed stutter timestamps.' }
$resources=Read-BoundedCsv $CsvPath @('TimestampUtc','ProcessStartUtc') 50000
$parsed=Read-ResourceSessions $resources
$resources.Rows=@()
$sessions=$parsed.Sessions
$summary=@(foreach ($session in $sessions) { Summarize-ResourceSession $session $resources })
$markers=@(foreach ($marker in $StutterUtc) {
    $time=Get-Time $marker
    if ($null -eq $time) { throw "Invalid stutter marker '$marker'; use ISO 8601 with explicit timezone." }
    Get-Observation $time $null 'User-observed marker' $null $sessions
})
$frameEvidence=$null
if ($FrameCsvPath) {
    $frames=Read-BoundedCsv $FrameCsvPath @('TimestampUtc','FrameTimeMs') 250000
    $frameEvidence=Read-FrameEvidence $frames $sessions
}
$report=[pscustomobject]@{
    SchemaVersion=1
    Interpretation='Sampled resource indicators are clues, not proof of cache problems, memory leaks, FPS, or the cause of stutter. Missing/insufficient evidence is unknown. Compare similar workloads; a disk queue is a particularly weak, system-wide clue.'
    Thresholds=[pscustomobject][ordered]@{
        MaxGapSeconds=$MaxGapSeconds;MatchToleranceSeconds=$MatchToleranceSeconds;GrowthWindowSeconds=$GrowthWindowSeconds;GrowthMiB=$GrowthMiB;
        PressureWindowSeconds=$PressureWindowSeconds;LowFreeMiB=$LowFreeMiB;LowFreePct=$LowFreePct;PagingPagesPerSec=$PagingPagesPerSec;
        SystemCpuThresholdPct=$SystemCpuThresholdPct;CoreCpuThresholdPct=$CoreCpuThresholdPct;GpuThresholdPct=$GpuThresholdPct;DiskQueueThreshold=$DiskQueueThreshold;LongFrameMs=$LongFrameMs
    }
    ResourceData=[pscustomobject]@{Records=$resources.Records;MalformedRecords=$resources.BadRecords;InvalidIdentityRows=$parsed.BadIdentityRows}
    Sessions=$summary;UserMarkers=$markers;FrameEvidence=$frameEvidence
}
$markdown=Format-HealthMarkdown $report
if ($OutputPath) {
    $output=Resolve-HealthLocalPath $OutputPath @('.md','.json') -NewFile
    $contents=if ([IO.Path]::GetExtension($output) -ieq '.json') { ConvertTo-Json -InputObject $report -Depth 12 } else { $markdown }
    $fs=[IO.File]::Open($output,[IO.FileMode]::CreateNew,[IO.FileAccess]::Write,[IO.FileShare]::Read)
    try { $bytes=[Text.UTF8Encoding]::new($false).GetBytes($contents+[Environment]::NewLine);$fs.Write($bytes,0,$bytes.Length) }
    finally {$fs.Dispose()}
}
Write-Output $markdown
