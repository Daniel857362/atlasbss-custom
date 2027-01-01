# Windows PowerShell 5.1+; launcher smoke tests only. No 12-hour collection.
$ErrorActionPreference = 'Stop'
Set-StrictMode -Version 2
$tool = Split-Path $PSScriptRoot -Parent
$oldLocalAppData = $env:LOCALAPPDATA
$testRoot = Join-Path ([IO.Path]::GetTempPath()) ('atlas-launcher-test-'+[guid]::NewGuid().ToString('N')+' & spaces')
[void][IO.Directory]::CreateDirectory($testRoot)
$env:LOCALAPPDATA = $testRoot
$logDir = Join-Path $testRoot 'AtlasRobloxHealth\Logs'
[void][IO.Directory]::CreateDirectory($logDir)
$fixtureFiles = [Collections.Generic.List[string]]::new()
function Assert-True([bool]$Condition,[string]$Message) { if (-not $Condition) { throw $Message } }
function Run-Cmd([string]$Path,[string]$Argument,[string[]]$InputLines) {
    # All commands are static, test inputs are written to stdin, not a command string.
    $info = [Diagnostics.ProcessStartInfo]::new()
    $info.FileName = $env:ComSpec
    $info.Arguments = '/d /s /c ""' + $Path + '" ' + $Argument + '"'
    $info.UseShellExecute = $false
    $info.CreateNoWindow = $true
    $info.RedirectStandardInput = $true
    $info.RedirectStandardOutput = $true
    $info.RedirectStandardError = $true
    $p = [Diagnostics.Process]::Start($info)
    try {
        $stdout = $p.StandardOutput.ReadToEndAsync()
        $stderr = $p.StandardError.ReadToEndAsync()
        foreach ($line in $InputLines) { $p.StandardInput.WriteLine($line) }
        $p.StandardInput.Close()
        if (-not $p.WaitForExit(60000)) {
            # Never target Roblox or other processes; this is our own fixture command.
            $p.Kill()
            throw 'Launcher smoke-test command did not finish in one minute.'
        }
        $o = $stdout.GetAwaiter().GetResult()
        $e = $stderr.GetAwaiter().GetResult()
        return [pscustomobject]@{ ExitCode=$p.ExitCode; Output=$o; Error=$e }
    } finally { $p.Dispose() }
}
$fixture=@'
TimestampUtc,ProcessId,ProcessStartUtc,WorkingSetMiB,PrivateMiB,PrivateDeltaMiB,AvailableSystemMiB,CpuTotalSeconds,HandleCount,Flags,SystemCpuPct,MaxCoreCpuPct,ProcessCpuPct,TotalSystemMiB,PagesInputPerSec,PagesOutputPerSec,DiskQueueLength,Gpu3dEnginePct
2026-01-01T10:00:00Z,42,2026-01-01T09:00:00Z,3000,3500,0,500,20,300,,99,100,,8000,50,5,4,99
2026-01-01T10:00:15Z,42,2026-01-01T09:00:00Z,3000,3600,100,500,40,300,,99,100,25,8000,50,5,4,99
2026-01-01T10:00:30Z,42,2026-01-01T09:00:00Z,3000,3700,200,500,60,300,,99,100,25,8000,50,5,4,99
'@
$fixtureDir = Join-Path $testRoot 'fixture'
[void][IO.Directory]::CreateDirectory($fixtureDir)
try {
    # Short real read-only entrypoint; no CSV or process changes.
    # Use the same production wrapper with its bounded diagnostic snapshot switch;
    # neither production CMD accepts shell arguments or expands a user-entered filename.
    $snapshotCmd = Join-Path $fixtureDir 'Snapshot.cmd'
    [IO.File]::WriteAllText($snapshotCmd,('@echo off' + [Environment]::NewLine + '"%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe" -NoLogo -NoProfile -ExecutionPolicy RemoteSigned -File "' + (Join-Path $tool 'Health-Launcher.ps1') + '" -Mode Diagnostics -Snapshot' + [Environment]::NewLine))
    $fixtureFiles.Add($snapshotCmd)
    $snapshot = Run-Cmd $snapshotCmd '' @('')
    Assert-True ($snapshot.ExitCode -eq 0) ('Snapshot wrapper failed: '+$snapshot.Error)
    Assert-True ($snapshot.Output -match 'Snapshot only') 'Snapshot path was not selected'
    Assert-True (@(Get-ChildItem -LiteralPath $logDir -File).Count -eq 0) 'Snapshot wrote a file'
    # Test the normal double-click path with a no-client *fixture* in an isolated
    # folder, so the real running game can neither be stopped nor recorded for hours.
    foreach ($name in @('Start-Diagnostics.cmd','Health-Launcher.ps1')) {
        $target = Join-Path $fixtureDir $name
        [IO.File]::Copy((Join-Path $tool $name),$target)
        $fixtureFiles.Add($target)
    }
    $mock = Join-Path $fixtureDir 'Measure-RobloxMemory.ps1'
    [IO.File]::WriteAllText($mock,@'
param([switch]$Diagnostics,[int]$Samples,[string]$CsvPath)
if (-not $Diagnostics -or $Samples -ne 2881 -or [string]::IsNullOrWhiteSpace($CsvPath)) { throw 'Incorrect diagnostic defaults' }
Write-Warning 'No matching RobloxPlayerBeta client.'
'@)
    $fixtureFiles.Add($mock)
    $noClient = Run-Cmd (Join-Path $fixtureDir 'Start-Diagnostics.cmd') '' @('')
    Assert-True ($noClient.ExitCode -eq 0) ('No-client launcher failed: '+$noClient.Error)
    Assert-True ($noClient.Output -match 'no recording was created') 'No-client notice missing'
    Assert-True (@(Get-ChildItem -LiteralPath $logDir -File).Count -eq 0) 'No-client run created an empty log'
    $older = Join-Path $logDir 'roblox-diagnostics-old.csv'
    $newer = Join-Path $logDir 'roblox-diagnostics-new.csv'
    foreach ($f in @($older,$newer)) { [IO.File]::WriteAllText($f,$fixture); $fixtureFiles.Add($f) }
    [IO.File]::SetLastWriteTimeUtc($older,[DateTime]::UtcNow.AddDays(-1))
    [IO.File]::SetLastWriteTimeUtc($newer,[DateTime]::UtcNow)
    $analyze = Join-Path $tool 'Analyze-Log.cmd'
    $cancel = Run-Cmd $analyze '' @('','N','')
    Assert-True ($cancel.ExitCode -eq 0) ('Cancelled launcher did not exit: '+$cancel.Error)
    Assert-True ($cancel.Output.Contains($newer)) 'Newest generated log not offered'
    Assert-True ($cancel.Output -match 'No CSV data was read') 'Cancelled analysis was not explicit'
    Assert-True (@(Get-ChildItem -LiteralPath $logDir -Filter '*.md' -File).Count -eq 0) 'Cancelled analysis wrote a report'
    $result1 = Run-Cmd $analyze '' @('','Y','')
    Assert-True ($result1.ExitCode -eq 0) ('Analysis failed: '+$result1.Output+$result1.Error)
    $reports = @(Get-ChildItem -LiteralPath $logDir -Filter 'roblox-analysis-*.md' -File)
    Assert-True ($reports.Count -eq 1) 'Expected one report'
    $first = $reports[0].FullName
    $fixtureFiles.Add($first)
    $original = [IO.File]::ReadAllText($first)
    Assert-True ($original -match 'No measured frame times') 'Expected honest timing limitation in report'
    # Simulated file drag / full path with spaces and ampersand, not shell evaluation.
    $manual = Join-Path $fixtureDir 'manual & test.csv'
    [IO.File]::WriteAllText($manual,$fixture)
    $fixtureFiles.Add($manual)
    $result2 = Run-Cmd $analyze '' @(('"'+$manual+'"'),'Y','')
    Assert-True ($result2.ExitCode -eq 0) ('Manual-path analysis failed: '+$result2.Output+$result2.Error)
    Assert-True ($result2.Output.Contains($manual)) 'Manual selected path not shown'
    $reports2 = @(Get-ChildItem -LiteralPath $logDir -Filter 'roblox-analysis-*.md' -File)
    foreach ($f in $reports2) { if (-not $fixtureFiles.Contains($f.FullName)) { $fixtureFiles.Add($f.FullName) } }
    Assert-True ($reports2.Count -eq 2) 'Expected a separate second report'
    Assert-True ([IO.File]::ReadAllText($first) -eq $original) 'First report overwritten'
    Assert-True ([IO.File]::ReadAllText($manual) -eq $fixture) 'Source fixture changed'
    'PASS: actual CMD snapshot entrypoint; no-client fixture; most recent log; confirm/cancel; local path with spaces and ampersand; unique reports.'
} finally {
    $env:LOCALAPPDATA = $oldLocalAppData
    # Remove only the exact synthetic files created here; no recursive removal.
    foreach ($f in $fixtureFiles) { if ([IO.File]::Exists($f)) { [IO.File]::Delete($f) } }
    foreach ($d in @($fixtureDir,$logDir,(Split-Path $logDir -Parent),$testRoot)) {
        if ([IO.Directory]::Exists($d) -and @([IO.Directory]::EnumerateFileSystemEntries($d)).Count -eq 0) {
            [IO.Directory]::Delete($d)
        }
    }
}
