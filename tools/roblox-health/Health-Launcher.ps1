# Windows PowerShell 5.1+; local launcher only, no game state or settings changes.
[CmdletBinding()]
param(
    [Parameter(Mandatory=$true)][ValidateSet('Diagnostics','Analyze')][string]$Mode,
    [switch]$Snapshot
)
$ErrorActionPreference = 'Stop'
Set-StrictMode -Version 2

function Assert-PlainLocalPath([string]$Path) {
    $full = [IO.Path]::GetFullPath($Path)
    if ($full -notmatch '\A[A-Za-z]:\\' -or $full.Substring(2).Contains(':')) {
        throw 'Use an ordinary local drive path (not a device, stream or network path).'
    }
    $drive = [IO.DriveInfo]::new([IO.Path]::GetPathRoot($full))
    if ($drive.DriveType -notin @([IO.DriveType]::Fixed,[IO.DriveType]::Removable,[IO.DriveType]::Ram)) {
        throw 'Use a local drive.'
    }
    return $full
}
function Ensure-PlainDirectory([string]$Path) {
    $full = Assert-PlainLocalPath $Path
    $dirs = [Collections.Generic.Stack[string]]::new()
    $dir = [IO.DirectoryInfo]::new($full)
    while ($null -ne $dir) { $dirs.Push($dir.FullName); $dir = $dir.Parent }
    while ($dirs.Count) {
        $p = $dirs.Pop()
        if (-not [IO.Directory]::Exists($p)) {
            # No overwrite; a conflicting file or directory link fails the later check.
            [void][IO.Directory]::CreateDirectory($p)
        }
        $a = [IO.File]::GetAttributes($p)
        if (($a -band [IO.FileAttributes]::ReparsePoint) -or -not ($a -band [IO.FileAttributes]::Directory)) {
            throw "Not a plain local directory: $p"
        }
    }
    return $full
}
function Resolve-LocalLog([string]$Path) {
    $name = $Path.Trim()
    # Windows terminals can insert a quoted path when a file is dragged onto them.
    if ($name.StartsWith('"') -and $name.EndsWith('"') -and $name.Length -gt 2) { $name = $name.Substring(1,$name.Length-2) }
    if ($name -notmatch '\A[A-Za-z]:\\' -or [IO.Path]::GetExtension($name) -ine '.csv') {
        throw 'Choose a full local .csv file path.'
    }
    $full = Assert-PlainLocalPath $name
    if (-not [IO.File]::Exists($full)) { throw "CSV does not exist: $full" }
    for ($dir=[IO.DirectoryInfo]::new([IO.Path]::GetDirectoryName($full)); $null -ne $dir; $dir=$dir.Parent) {
        $a = [IO.File]::GetAttributes($dir.FullName)
        if ($a -band [IO.FileAttributes]::ReparsePoint) { throw "Not a plain local directory: $($dir.FullName)" }
    }
    $attrs = [IO.File]::GetAttributes($full)
    if (($attrs -band [IO.FileAttributes]::ReparsePoint) -or ($attrs -band [IO.FileAttributes]::Directory)) {
        throw 'Use a regular local CSV, not a link.'
    }
    return $full
}
function New-LogName([string]$Directory,[string]$Prefix,[string]$Extension) {
    $stamp = [DateTime]::UtcNow.ToString('yyyyMMdd-HHmmssfff',[cultureinfo]::InvariantCulture)
    return (Join-Path $Directory ("$Prefix-$stamp-" + [guid]::NewGuid().ToString('N') + '.' + $Extension))
}
try {
    if ($Mode -eq 'Diagnostics' -and $Snapshot) {
        # Explicit one-point smoke test; no files or directories are created.
        Write-Host 'Snapshot only; no file will be created.'
        & (Join-Path $PSScriptRoot 'Measure-RobloxMemory.ps1') -Diagnostics -Samples 1
        exit 0
    }
    if ($Snapshot) { throw 'Snapshot is available only in the Diagnostics launcher.' }
    if ([string]::IsNullOrWhiteSpace($env:LOCALAPPDATA) -or $env:LOCALAPPDATA -notmatch '\A[A-Za-z]:\\') {
        throw 'Windows LOCALAPPDATA is unavailable or not a local drive path.'
    }
    $logs = Ensure-PlainDirectory (Join-Path $env:LOCALAPPDATA 'AtlasRobloxHealth\Logs')
    Write-Host "Log folder: $logs"
    if ($Mode -eq 'Diagnostics') {
        $path = New-LogName $logs 'roblox-diagnostics' 'csv'
        Write-Host "Recording: $path"
        Write-Host 'Keep this window open (you can minimize it); Ctrl+C stops only this recorder.'
        Write-Host 'Once every ~15 seconds for up to 12 hours. Start Roblox yourself if it is not running.'
        & (Join-Path $PSScriptRoot 'Measure-RobloxMemory.ps1') -Diagnostics -Samples 2881 -CsvPath $path
        if ([IO.File]::Exists($path)) { Write-Host "Recording ended. CSV: $path" }
        else { Write-Host 'No running readable Roblox player was found; no recording was created.' }
    } else {
        # Only the tool's own folder, and only its generated diagnostic log pattern.
        $latest = Get-ChildItem -LiteralPath $logs -Filter 'roblox-diagnostics-*.csv' -File -ErrorAction Stop |
            Where-Object { -not ($_.Attributes -band [IO.FileAttributes]::ReparsePoint) } |
            Sort-Object -Property LastWriteTimeUtc,Name -Descending | Select-Object -First 1
        if ($null -ne $latest) {
            Write-Host "Most recent diagnostics log: $($latest.FullName)"
            $entry = Read-Host 'Press Enter to select this file, or drag/type another full local CSV path (Q to cancel)'
            if ([string]::IsNullOrWhiteSpace($entry)) { $entry = $latest.FullName }
        } else {
            Write-Host 'No diagnostics recordings found in this tool folder yet.'
            $entry = Read-Host 'Drag/type a full local CSV path (Enter or Q to cancel)'
        }
        if ([string]::IsNullOrWhiteSpace($entry) -or $entry.Trim() -ieq 'Q') { Write-Host 'Cancelled.'; exit 0 }
        $source = Resolve-LocalLog $entry
        Write-Host "Selected CSV: $source"
        Write-Host 'Stop the recorder first to analyze a finished recording.'
        if ((Read-Host 'Read this file and create a local report? Type Y to confirm') -ine 'Y') {
            Write-Host 'Cancelled. No CSV data was read.'; exit 0
        }
        $report = New-LogName $logs 'roblox-analysis' 'md'
        # Known diagnostic recordings use a short coverage gap; arbitrary/old manually
        # named logs use the analyzer's generic defaults, useful for 5-minute sessions.
        $settings = @{}
        if ([IO.Path]::GetDirectoryName($source) -ieq $logs -and
            [IO.Path]::GetFileName($source) -like 'roblox-diagnostics-*.csv') {
            $settings.MaxGapSeconds = 60
            $settings.MatchToleranceSeconds = 30
        }
        & (Join-Path $PSScriptRoot 'Analyze-RobloxHealth.ps1') -CsvPath $source -OutputPath $report @settings | Out-Host
        if (-not [IO.File]::Exists($report)) { throw 'Analyzer did not produce the expected report.' }
        Write-Host "Saved report: $report"
    }
    exit 0
} catch {
    Write-Host "Could not complete the request: $($_.Exception.Message)" -ForegroundColor Red
    exit 1
}
