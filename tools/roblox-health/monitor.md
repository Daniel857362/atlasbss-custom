# Live Roblox memory monitor (Windows)

This is a standalone PowerShell utility, not part of the Atlas loader. Run it in a separate terminal **after joining a game**; you can keep playing. It reads Windows counters. It does not attach to the game, inspect its contents, adjust its working set, run garbage collection, delete files, restart the client, or transmit results.

From the repository root in Windows PowerShell 5.1 or PowerShell 7 on Windows:

~~~powershell
# One console snapshot; does not create a file.
.\tools\roblox-health\Measure-RobloxMemory.ps1 -Samples 1

# Five-minute observations for about 12 hours (145 points including the initial one).
# Give it a NEW filename in an existing local directory; no overwriting or appending.
.\tools\roblox-health\Measure-RobloxMemory.ps1 -CsvPath .\roblox-session.csv
~~~

If the default local Windows PowerShell policy blocks the downloaded script, review its source first. A locally authored copy can be run with `powershell.exe -NoProfile -ExecutionPolicy RemoteSigned -File .\tools\roblox-health\Measure-RobloxMemory.ps1 -CsvPath .\roblox-session.csv`; this sets policy for that one process, not for the machine. A managed policy or unsigned file marked as downloaded may still be blocked; use your approved signing/IT process rather than disabling protection.

Stop with **Ctrl+C**; each completed CSV row is flushed immediately. To watch only one client add `-ProcessId 1234` (choose the PID shown in your snapshot). The monitor tracks desktop `RobloxPlayerBeta.exe` processes already running at launch. Separate rows/identities are used for each process, and a replacement process with a recycled PID is never included. If all original clients have exited or become unreadable, monitoring ends at the next sample. Start a fresh run and log after a restart. Unsupported player builds with other process names are not detected.

The CSV contains UTC sample/start timestamps, PID, working set (resident physical memory), private memory (not necessarily resident), private growth from the first readable sample of that process, available system RAM, total CPU seconds since process start (not utilization), and handle count. Memory units are MiB. A missing counter is blank. Optional flags, disabled by default:

~~~powershell
.\tools\roblox-health\Measure-RobloxMemory.ps1 -CsvPath .\another-session.csv -GrowthWarningMiB 1024 -AvailableWarningMiB 1024
~~~

These are example thresholds, not universal targets. Note when stutters start and compare readings **at similar workload** (same field/settings). A jump in working set alone does not establish a leak; sustained private growth while system memory is low is worth investigating. The monitor **does not measure FPS/frame time**, diagnose which script holds memory, or improve performance by itself. Compare equivalent sessions before drawing conclusions.

References: [Microsoft: process working set](https://learn.microsoft.com/en-us/windows/win32/procthread/process-working-set) and [monitoring a suspected user-mode leak](https://learn.microsoft.com/en-us/windows-hardware/drivers/debugger/using-performance-monitor-to-find-a-user-mode-memory-leak).

## Optional stall diagnostics

Use this when diagnosing stuttering later in a long play session. Start when the client is already running. Example: one hour of observations about every 15 seconds (including the first point).

~~~powershell
.\tools\roblox-health\Measure-RobloxMemory.ps1 -Diagnostics -CsvPath .\roblox-15s.csv
~~~

Diagnostic mode defaults to 241 samples and a 15-second interval, independent of the regular 145 samples / 300 seconds. For a ~12-hour capture use `-Diagnostics -Samples 2881`. Intervals below ten seconds are refused; each sweep is sequential, with no overlapping queries or catch-up burst if a Windows provider responds slowly. Each row is stamped when the target process is sampled. System counters are read immediately afterwards and are not perfectly simultaneous.

Diagnostic mode appends eight CSV fields:

| Field | Reading |
| --- | --- |
| SystemCpuPct | Overall processor busy percentage reported by the Windows provider |
| MaxCoreCpuPct | Highest logical-CPU busy percentage, not an average |
| ProcessCpuPct | Roblox CPU seconds gained over elapsed monotonic time, normalized by logical CPUs visible to Windows (or to the monitor if the provider is unavailable). Empty on first sample or after missing samples. |
| TotalSystemMiB | Physical memory visible to Windows |
| PagesInputPerSec, PagesOutputPerSec | Pages read from or written to disk by system memory management per second |
| DiskQueueLength | Current queue length across physical disks (system-wide) |
| Gpu3dEnginePct | Highest reported 3D-engine utilization for that client PID (not a sum or device-wide GPU usage) |

Unreliable or unavailable counters stay blank, not zero. CIM uses invariant Windows counter names without network access; a missing provider or driver does not stop the rest of the capture. A missing 3D engine cannot be interpreted as idle GPU. These are coarse samples, not frame events. Brief stalls between samples may be missed, memory paging and disk queue activity have several possible causes, and high CPU/GPU utilization alone does not establish a bottleneck or a leak.

See [Microsoft: troubleshoot Windows performance](https://learn.microsoft.com/troubleshoot/windows-server/performance/troubleshoot-performance-problems-in-windows) for how resource counters fit into a performance investigation.

Developer smoke test: `.\tools\roblox-health\monitor-tests.ps1` uses synthetic readings and a temporary CSV; no game launch or admin rights required.
