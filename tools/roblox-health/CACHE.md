# Roblox desktop cache: optional reset after exit (Windows)

This is separate from the live session monitor. Disk cache and live process memory are different. If FPS falls after 12 hours, this tool **cannot release that session's memory**; compare live measurements before deciding on a fix. No FPS improvement is promised. Roblox Support [documents the desktop Cache directory](https://en.help.roblox.com/hc/en-us/articles/41932984382356-Roblox-Error-Failed-to-Load-Library) for a launch error, not as a routine performance fix.

Run in PowerShell from this folder, without administrator rights. Default is **preview only**, including while playing:

```powershell
.\Reset-RobloxCache.ps1
```

Only if you want to test a **cold disk cache**: close Player, Studio, and Roblox launchers/installers yourself and leave them closed until the command exits. Run:

```powershell
.\Reset-RobloxCache.ps1 -Apply -WhatIf
.\Reset-RobloxCache.ps1 -Apply
```

Copy the exact `BackupName` in the output, or run preview later to list available names. Apply **renames** just `%LOCALAPPDATA%\Roblox\Cache` to a unique sibling. Nothing is deleted. This alone frees **zero disk space**; if Roblox later rebuilds its cache, the two copies may use more space. The next launch may load assets more slowly or download them again. If there is no such cache, nothing is created. Windows Store layouts, Studio caches, system temp, logs, settings, and other apps are outside scope. There is no scheduler or automatic reset.

**Restore**, with the apps closed and using the actual name printed on your machine:

```powershell
.\Reset-RobloxCache.ps1 -Restore 'paste-exact-BackupName-here'
```

Restore refuses to overwrite a current Cache. If Roblox created a new one and you want to return to the old one, close the apps, apply once more to set the new cache aside, then restore the **original** backup. The tool does not purge backups, stop processes, trim working sets, or run in the game. Keep or remove your backups yourself only after you know which copy you want to keep.

Both change modes check the Windows process inventory and refuse to act on an empty/failed check, known running clients (including Store, Studio and launchers), non-directory targets, or reparse points in the source/destination paths. The process inventory and paths are checked again after any confirmation. Windows cannot atomically lock another application's launch: don't start it during the command. Custom launchers with unrelated process names may not be recognizable.

**Offline checks**: run `.\tests\Cache.Tests.ps1`. Tests exercise the unchanged entry point and real directory renames with synthetic paths/process lists, not the user's game, cache or account. They do not measure performance or verify a 12-hour Roblox run.
