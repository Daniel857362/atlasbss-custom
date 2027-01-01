#Requires -Version 5.1
<#
.SYNOPSIS
Preview, quarantine, or restore only the desktop Roblox Cache directory.
.DESCRIPTION
Preview is read-only. Close all Roblox apps and launchers before applying or
restoring. No files are deleted. This is not a RAM cleaner or an FPS fix.
.PARAMETER Apply
Rename the current cache to a reversible backup in the same parent directory.
.PARAMETER Restore
Exact backup name shown by preview or apply. The live Cache must not exist.
.EXAMPLE
.\Reset-RobloxCache.ps1
.EXAMPLE
.\Reset-RobloxCache.ps1 -Apply -WhatIf
.EXAMPLE
.\Reset-RobloxCache.ps1 -Apply
#>
[CmdletBinding(SupportsShouldProcess=$true, DefaultParameterSetName='Preview')]
param(
    [Parameter(Mandatory=$true, ParameterSetName='Apply')][switch]$Apply,
    [Parameter(Mandatory=$true, ParameterSetName='Restore')][ValidateNotNullOrEmpty()][string]$Restore
)
Set-StrictMode -Version 2
$ErrorActionPreference = 'Stop'
if ([Environment]::OSVersion.Platform -ne [PlatformID]::Win32NT) { throw 'This tool is only for the Windows desktop Roblox client.' }
. (Join-Path $PSScriptRoot 'Cache.Internal.ps1')
$mode = if ($Restore) { 'Restore' } elseif ($Apply) { 'Apply' } else { 'Preview' }
$cmdlet = $PSCmdlet
$approve = { param($target,$action) $cmdlet.ShouldProcess($target,$action) }
Invoke-CacheOperation -Mode $mode -BackupName $Restore -Approve $approve
