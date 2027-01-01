#Requires -Version 5.1
# Standalone offline tests. All mutable paths and process samples are synthetic.
[CmdletBinding()]param()
Set-StrictMode -Version 2
$ErrorActionPreference = 'Stop'
if ([Environment]::OSVersion.Platform -ne [PlatformID]::Win32NT) { throw 'Windows required.' }
$fixtureTemp = [IO.Path]::GetFullPath([IO.Path]::GetTempPath()).TrimEnd('\')
$fixtureId = [guid]::NewGuid().ToString('N')
$fixture = [IO.Path]::Combine($fixtureTemp, "atlas-cache-test-$fixtureId")
if ([IO.Directory]::Exists($fixture) -or [IO.File]::Exists($fixture)) { throw 'Fixture name collision.' }
$fixtureAppData = Join-Path $fixture 'LocalAppData'
$roblox = Join-Path $fixtureAppData 'Roblox'
$cache = Join-Path $roblox 'Cache'
$tools = Split-Path -Parent $PSScriptRoot
$entry = Join-Path $fixture 'Reset-RobloxCache.ps1'
$fixtureCore = Join-Path $tools 'Cache.Internal.ps1'
$fixtureProcessMode = 'Closed'
$fixtureCalls = @(0)
$count = 0

function Assert-True([bool]$Condition, [string]$Label) {
    if (!$Condition) { throw "FAIL: $Label" }
    $script:count++
    Write-Host "PASS $Label"
}
function Assert-Refused([scriptblock]$Action, [string]$Label, [string]$Pattern) {
    $message = ''
    try { $null = & $Action } catch { $message = $_.Exception.Message }
    Assert-True ($message.Length -gt 0 -and $message -match $Pattern) "$Label ($message)"
}
function Remove-FixtureItem([string]$Path) {
    $full = [IO.Path]::GetFullPath($Path)
    if ($full -cne $fixture -and !$full.StartsWith($fixture + '\', [StringComparison]::OrdinalIgnoreCase)) { throw 'Refusing cleanup outside fixture.' }
    $attrs = [IO.File]::GetAttributes($full)
    if (($attrs -band [IO.FileAttributes]::Directory) -eq 0) { [IO.File]::Delete($full); return }
    if (($attrs -band [IO.FileAttributes]::ReparsePoint) -eq 0) {
        foreach ($child in [IO.Directory]::GetFileSystemEntries($full)) { Remove-FixtureItem $child }
    }
    [IO.Directory]::Delete($full) # only empty directories or the junction itself
}

try {
    $null = [IO.Directory]::CreateDirectory($fixture)
    Copy-Item -LiteralPath (Join-Path $tools 'Reset-RobloxCache.ps1') -Destination $entry
    # The unmodified public entry calls the real core; only the Windows known
    # folder and process provider are replaced in this fixture-only loader.
    $adapter = @'
. $fixtureCore
function Get-CacheLocalData { $fixtureAppData }
function Get-CacheProcessNames {
    $fixtureCalls[0]++
    switch ($fixtureProcessMode) {
        'Closed' { 'Idle'; 'explorer' }
        'StartsLater' { if ($fixtureCalls[0] -gt 1) { 'RobloxPlayerBeta' } else { 'explorer' } }
        'Denied' { throw 'Synthetic process query error' }
        'Empty' { return }
        'Incomplete' { 'Idle'; '' }
        default { 'Idle'; $fixtureProcessMode }
    }
}
'@
    [IO.File]::WriteAllText((Join-Path $fixture 'Cache.Internal.ps1'), $adapter)
    $r = & $entry
    Assert-True ($r.Status -eq 'Preview' -and !$r.CachePresent -and !(Test-Path -LiteralPath $roblox)) 'Preview of a missing directory creates nothing'
    $r = & $entry -Apply
    Assert-True ($r.Status -eq 'NoCache' -and !(Test-Path -LiteralPath $roblox)) 'Apply with no cache is a no-op'
    $null = [IO.Directory]::CreateDirectory($cache)
    $payload = Join-Path $cache 'cache.bin'
    [IO.File]::WriteAllText($payload, 'fixture cache bytes')
    foreach ($sibling in @('Versions','logs','ClientSettings','LocalStorage')) {
        $p = [IO.Directory]::CreateDirectory((Join-Path $roblox $sibling))
        [IO.File]::WriteAllText((Join-Path $p.FullName 'sentinel'), $sibling)
    }
    $r = & $entry
    Assert-True ($r.CachePresent -and $r.AvailableBackups.Count -eq 0 -and $fixtureCalls[0] -eq 0) 'Default preview never enters the mutation gate'
    $r = & $entry -Apply:$false
    Assert-True ($r.Status -eq 'Preview') 'Explicit false does not apply'
    $r = & $entry -Apply -WhatIf
    Assert-True ($r.Status -eq 'NotChanged' -and (Test-Path -LiteralPath $payload)) 'WhatIf leaves cache unchanged'

    foreach ($running in @('RobloxPlayerBeta','RobloxStudioBeta','RobloxPlayerLauncher','RobloxCrashHandler','Windows10Universal','Bloxstrap','Fishstrap')) {
        $fixtureProcessMode = $running
        Assert-Refused { & $entry -Apply } "Blocks $running" 'Close Roblox'
    }
    foreach ($errorMode in @('Denied','Empty','Incomplete')) {
        $fixtureProcessMode = $errorMode
        Assert-Refused { & $entry -Apply } "Closed gate if inventory is $errorMode" 'process inventory|Cannot verify'
    }
    $fixtureCalls[0] = 0; $fixtureProcessMode = 'StartsLater'
    Assert-Refused { & $entry -Apply } 'Blocks Roblox appearing at final process check' 'Close Roblox'
    Assert-True ($fixtureCalls[0] -eq 2 -and (Test-Path -LiteralPath $payload)) 'No mutation when the second check blocks'

    $fixtureProcessMode = 'Closed'; $fixtureCalls[0] = 0
    $first = & $entry -Apply
    Assert-True ($first.Status -eq 'Quarantined' -and $fixtureCalls[0] -eq 2 -and !(Test-Path -LiteralPath $cache)) 'Confirmed rename only between two closed inventories'
    Assert-True ([IO.File]::ReadAllText((Join-Path $first.Target 'cache.bin')) -eq 'fixture cache bytes') 'Backup holds the original payload'
    $r = & $entry
    Assert-True ($r.AvailableBackups -contains $first.BackupName -and !$r.CachePresent) 'Preview lists exact restorable backup name'
    foreach ($invalid in @('..','..\Cache','C:\other\Cache','Cache.AtlasBackup.*',($first.BackupName + '.suffix'),('..\'+$first.BackupName))) {
        Assert-Refused { & $entry -Restore $invalid } "Rejects invalid backup name $invalid" 'exact backup name'
    }
    Assert-Refused { & $entry -Restore 'Cache.AtlasBackup.20000101T000000Z.00000000000000000000000000000000' } 'Restore of absent backup does not create cache' 'missing'
    $null = [IO.Directory]::CreateDirectory($cache)
    [IO.File]::WriteAllText((Join-Path $cache 'new.bin'),'regenerated')
    Assert-Refused { & $entry -Restore $first.BackupName } 'Restore never overwrites a regenerated cache' 'overwrite'
    $second = & $entry -Apply
    Assert-True ($first.BackupName -ne $second.BackupName -and [IO.Directory]::Exists($first.Target)) 'A second explicit reset preserves the first backup'
    $fixtureProcessMode = 'RobloxStudioBeta'
    Assert-Refused { & $entry -Restore $first.BackupName } 'Restore also blocks active Studio' 'Close Roblox'
    $fixtureProcessMode = 'Closed'
    $r = & $entry -Restore $first.BackupName -WhatIf
    Assert-True ($r.Status -eq 'NotChanged' -and !(Test-Path -LiteralPath $cache)) 'Restore WhatIf is non-mutating'
    $r = & $entry -Restore $first.BackupName
    Assert-True ($r.Status -eq 'Restored' -and [IO.File]::ReadAllText($payload) -eq 'fixture cache bytes' -and ![IO.Directory]::Exists($first.Target)) 'Restoring returns original cache bytes'
    foreach ($sibling in @('Versions','logs','ClientSettings','LocalStorage')) {
        Assert-True ([IO.File]::ReadAllText((Join-Path (Join-Path $roblox $sibling) 'sentinel')) -eq $sibling) "Untouched sibling: $sibling"
    }
    $null = & $entry -Apply
    [IO.File]::WriteAllText($cache, 'not a directory')
    Assert-Refused { & $entry -Apply } 'Plain file at Cache is never renamed' 'Expected a directory'
    [IO.File]::Delete($cache)
    $outside = [IO.Directory]::CreateDirectory((Join-Path $fixture 'unrelated'))
    $marker = Join-Path $outside.FullName 'must-survive'
    [IO.File]::WriteAllText($marker, 'unchanged')
    $null = New-Item -ItemType Junction -Path $cache -Target $outside.FullName
    Assert-Refused { & $entry -Apply } 'Refuses a Cache junction' 'reparse point'
    [IO.Directory]::Delete($cache)
    $falseBackup = 'Cache.AtlasBackup.20000101T000000Z.11111111111111111111111111111111'
    $null = New-Item -ItemType Junction -Path (Join-Path $roblox $falseBackup) -Target $outside.FullName
    Assert-Refused { & $entry -Restore $falseBackup } 'Refuses a backup junction' 'reparse point'
    $savedRoot = Join-Path $fixtureAppData 'temp-fixture-original'
    [IO.Directory]::Move($roblox,$savedRoot)
    $null = New-Item -ItemType Junction -Path $roblox -Target $outside.FullName
    Assert-Refused { & $entry -Apply } 'Refuses a Roblox root junction' 'reparse point'
    Assert-True ([IO.File]::ReadAllText($marker) -eq 'unchanged') 'Junction target is untouched'
    Write-Output "Cache tests: $count passed"
} finally {
    if ([IO.Path]::GetDirectoryName($fixture) -cne $fixtureTemp -or [IO.Path]::GetFileName($fixture) -cne "atlas-cache-test-$fixtureId") {
        throw 'Invalid fixture cleanup path.'
    }
    if ([IO.Directory]::Exists($fixture)) { Remove-FixtureItem $fixture }
}
