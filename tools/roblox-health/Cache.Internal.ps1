# Windows PowerShell 5.1+. Private helpers for Reset-RobloxCache.ps1.
function Get-CacheLocalData {
    [Environment]::GetFolderPath([Environment+SpecialFolder]::LocalApplicationData)
}

function Get-CacheProcessNames {
    foreach ($process in @(Get-Process -ErrorAction Stop)) {
        $process.ProcessName
    }
}

function Assert-CacheClientClosed {
    try { $names = @(Get-CacheProcessNames) }
    catch { throw 'Cannot verify that Roblox is closed. No cache changes were made.' }
    if ($names.Count -eq 0) { throw 'Empty process inventory. No cache changes were made.' }
    foreach ($name in $names) {
        if ([string]::IsNullOrWhiteSpace($name)) { throw 'Incomplete process inventory. No cache changes were made.' }
        if ($name -match 'roblox|^(?:Windows10Universal|Bloxstrap.*|Fishstrap.*)$') {
            throw "Close Roblox Player, Studio and launchers first ($name). No cache changes were made."
        }
    }
}

function Test-CacheBackupName([string]$Name) {
    $Name -cmatch '\ACache\.AtlasBackup\.[0-9]{8}T[0-9]{6}Z\.[0-9a-f]{32}\z'
}

function Test-CachePlainDirectory([string]$Path) {
    # Never follow junctions/symlinks, including a reparse point above Roblox or
    # a dangling link at the target. Missing is allowed; access errors are not.
    if ($Path -notmatch '\A[a-z]:\\' -or
        [IO.Path]::GetFullPath($Path) -cne $Path -or
        $Path.Substring(2).Contains(':')) { throw 'Expected a canonical local drive path.' }
    $item = [IO.DirectoryInfo]::new($Path)
    $chain = [Collections.Generic.Stack[string]]::new()
    while ($null -ne $item) {
        $chain.Push($item.FullName)
        $item = $item.Parent
    }
    while ($chain.Count -gt 0) {
        $next = $chain.Pop()
        try { $attributes = [IO.File]::GetAttributes($next) }
        catch [IO.DirectoryNotFoundException] { return $false }
        catch [IO.FileNotFoundException] { return $false }
        if (($attributes -band [IO.FileAttributes]::ReparsePoint) -ne 0) { throw "Refusing a reparse point: $next" }
        if (($attributes -band [IO.FileAttributes]::Directory) -eq 0) { throw "Expected a directory: $next" }
    }
    return $true
}

function Invoke-CacheOperation {
    param(
        [ValidateSet('Preview','Apply','Restore')][string]$Mode,
        [string]$BackupName,
        [scriptblock]$Approve
    )
    if ($Mode -eq 'Restore' -and !(Test-CacheBackupName $BackupName)) {
        throw 'Restore requires the exact backup name printed by this tool, not a path.'
    }
    $local = Get-CacheLocalData
    if ([string]::IsNullOrWhiteSpace($local) -or $local -notmatch '\A[a-z]:\\.' -or
        $local.TrimEnd('\') -cne [IO.Path]::GetFullPath($local).TrimEnd('\')) { throw 'Cannot resolve the local application data folder safely.' }
    $root = [IO.Path]::Combine($local, 'Roblox')
    $cache = [IO.Path]::Combine($root, 'Cache')
    $present = Test-CachePlainDirectory $cache

    if ($Mode -eq 'Preview') {
        $backups = @()
        if (Test-CachePlainDirectory $root) {
            $backups = @(foreach ($path in [IO.Directory]::EnumerateDirectories($root, 'Cache.AtlasBackup.*', [IO.SearchOption]::TopDirectoryOnly)) {
                $leaf = [IO.Path]::GetFileName($path)
                if (Test-CacheBackupName $leaf) {
                    if (Test-CachePlainDirectory $path) { $leaf }
                }
            })
        }
        return [pscustomobject]@{Status='Preview'; Target=$cache; CachePresent=$present; AvailableBackups=@($backups | Sort-Object)}
    }
    if ($Mode -eq 'Apply') {
        if (!$present) { return [pscustomobject]@{ Status='NoCache'; Target=$cache } }
        $stamp = [DateTime]::UtcNow.ToString('yyyyMMddTHHmmssZ',[Globalization.CultureInfo]::InvariantCulture)
        $BackupName = 'Cache.AtlasBackup.' + $stamp + '.' + [Guid]::NewGuid().ToString('N')
    }
    $backup = [IO.Path]::Combine($root, $BackupName)
    if ($Mode -eq 'Restore') {
        $source = $backup; $destination = $cache; $status = 'Restored'
    } else {
        $source = $cache; $destination = $backup; $status = 'Quarantined'
    }
    Assert-CacheClientClosed
    if (!(Test-CachePlainDirectory $source)) { throw "Source directory is missing: $source" }
    if (Test-CachePlainDirectory $destination) { throw "Will not overwrite an existing directory: $destination" }
    if (!(& $Approve $source "Rename directory to $destination")) { return [pscustomobject]@{Status='NotChanged'; Target=$source} }
    # Revalidate paths & process inventory AFTER any interactive confirmation.
    if (!(Test-CachePlainDirectory $source) -or (Test-CachePlainDirectory $destination)) { throw 'Cache paths changed. No rename attempted.' }
    Assert-CacheClientClosed
    [IO.Directory]::Move($source, $destination) # same parent, no overwrite, no recursive traversal
    [pscustomobject]@{Status=$status; Target=$destination; BackupName=$BackupName}
}
