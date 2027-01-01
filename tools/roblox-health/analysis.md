# Analyze your Roblox health recording (Windows)

This is the offline companion to the standalone `Measure-RobloxMemory.ps1`. It reads only named local CSVs, does not inspect game contents, manipulate a process, install capture software, connect online, or change any game/monitor settings. Prefer running the analysis **after** finishing the recording. It is not a cache or RAM cleaner.

From the repository root, using Windows PowerShell 5.1 or PowerShell 7:

~~~powershell
# Console report only, old and extended monitor CSVs both accepted.
.\tools\roblox-health\Analyze-RobloxHealth.ps1 -CsvPath .\roblox-session.csv

# Same report + NEW local report file. .md = Markdown; .json = structured data.
.\tools\roblox-health\Analyze-RobloxHealth.ps1 -CsvPath .\roblox-session.csv -OutputPath .\roblox-analysis.md
~~~

If your current PowerShell execution policy blocks local scripts, see the policy notes in [monitor.md](monitor.md). No administrator access needed. A saved report contains local sample timestamps, process IDs and counters; review it before sharing.

## What counts as evidence?

Each process is grouped by both PID and process-start time (UTC); PID reuse does not merge sessions. Results cover *samples*, not everything that happened in between. The analyzer sorts samples, discards repeated timestamps (first row wins within a session), counts malformed records and excludes rows with invalid process identities/timestamps. Missing, invalid and valid numeric readings are counted separately for each counter. Old CSVs have no extended-counter evidence. A blank reading is **never zero**.

Indicators deliberately use conservative, adjustable heuristics, not universal hardware limits:

| Signal | Default evidence required |
| --- | --- |
| Sustained private-memory growth | At least three contiguous readings over at least 600 s with net growth >=512 MiB and at least two meaningful gains (each >=10% of the growth threshold, including the final gain). A drop >10% of that threshold resets this candidate. This is potential allocation pressure, not proof of a leak. |
| Low available RAM | Available RAM <=1024 MiB **or** <=10% of known total physical RAM. If total is unknown only the absolute threshold applies. Inconsistent free > total is not usable. |
| Low RAM **and** paging | Low RAM simultaneously with measured page input or output >=20 pages/s. If neither rate proves high and one is missing, paging status is unknown. This is possible memory pressure, not proof it caused stutter. |
| CPU | System-wide CPU >=90%, or busiest logical core >=95% (reported separately). Normalized process CPU appears in the counter coverage table; CPU/core saturation can originate elsewhere. |
| GPU | Highest visible 3D-engine utilization for this PID >=95%. This is not total GPU utilization; drivers may omit counters. |
| Disk queue | Queue length >=2, a weak, system-wide clue whose significance depends on the drive, workload and other measurements. |

Other than the private-growth rule, a sustained signal requires at least three consecutive measured breaches over at least 10 seconds. An interval greater than 900 seconds or an unknown reading breaks a contiguous run. “Not observed in covered samples” means there was enough contiguous usable data to try that rule, not that the entire session was free of problems. “Unknown” means no qualifying evidence and not enough contiguous coverage to rule in/out a sustained signal.

Thresholds can be tuned through the CLI; for example, for a 15-second diagnostic cadence, a gap beyond 60 seconds can be treated as missing coverage:

~~~powershell
.\tools\roblox-health\Analyze-RobloxHealth.ps1 -CsvPath .\short-interval.csv -MaxGapSeconds 60 -MatchToleranceSeconds 30 -PressureWindowSeconds 20 -GrowthWindowSeconds 300 -GrowthMiB 256
~~~

The report lists the actual configuration. More options: `-LowFreeMiB`, `-LowFreePct`, `-PagingPagesPerSec`, `-SystemCpuThresholdPct`, `-CoreCpuThresholdPct`, `-GpuThresholdPct`, `-DiskQueueThreshold`, `-MatchToleranceSeconds`, and `-LongFrameMs`.

No combination of these indicators alone measures actual FPS, establishes a memory leak/cache problem, or proves the cause of stutter. Compare sessions under similar settings, workloads and game locations. See [Microsoft's performance troubleshooting guidance](https://learn.microsoft.com/troubleshoot/windows-server/performance/troubleshoot-performance-problems-in-windows).

## Relate resource samples to observed stutter

If you noticed an issue at a specific time, provide a UTC or offset timestamp. These are **your observations**, not measurements of frame time:

~~~powershell
.\tools\roblox-health\Analyze-RobloxHealth.ps1 -CsvPath .\roblox-session.csv -StutterUtc '2026-01-01T22:17:30+01:00','2026-01-01T22:28:10+01:00'
~~~

The nearest resource sample for a candidate session is shown within a default 150-second tolerance (configurable via `-MatchToleranceSeconds`). Its signed offset is sample time minus event time. Multiple candidate sessions are explicitly ambiguous; no nearby sample means unknown. A near match is not a causal relationship. For finer correlation, measure resources more frequently; long capture traces can have more overhead.

## Optional **measured** frame times

An independent capture with actual frame durations (for example one produced by [PresentMon](https://github.com/GameTechDev/PresentMon)) can help tell a slow frame from a resource-only suspicion. The analyzer does **not** install, start or interact with PresentMon or ETW. It does not interpret PresentMon's raw timestamps. Supply a **normalized** CSV from your independently verified capture, using one row per actual frame, timestamps mapped to an absolute UTC or explicit offset wall clock, duration in milliseconds, and optionally the measured PID:

~~~csv
TimestampUtc,FrameTimeMs,ProcessId
2026-01-01T21:17:30.100Z,16.7,1234
2026-01-01T21:17:30.167Z,66.7,1234
~~~

Filter to the relevant game process before exporting. A blank/absent PID permits all nearby sessions as candidates and may be ambiguous. No timezone-less/relative timing values accepted; do not guess the time mapping. Frame durations must be positive and finite. This format is a user-supplied measurement, not a feature of the game or the resource monitor.

~~~powershell
.\tools\roblox-health\Analyze-RobloxHealth.ps1 -CsvPath .\roblox-session.csv -FrameCsvPath .\normalized-frames.csv -LongFrameMs 50 -OutputPath .\frames-analysis.json
~~~

The report counts valid measured frame records >= the threshold and shows the maximum, rejected record count and up to 50 longest examples. Resource matches for each example are shown separately. Without the frame CSV, actual frame behavior remains unknown.

## Input and output limits

UTF-8 comma-separated CSV, up to 32 MiB per file; max 50,000 resource records and 128 sessions, 250,000 frame records, 100 user markers, and 10 candidate resource matches displayed per observation (remaining candidates counted). For long/dense frame recordings, export a shorter period around the issue. Resource CSV requires TimestampUtc, ProcessStartUtc and ProcessId (or PID), matching the monitor. Report outputs are optional, local, new files only; existing files are never overwritten. Network paths and reparse points are refused.

Developer checks: `.\tools\roblox-health\tests\Analyze.Tests.ps1` uses temporary synthetic CSVs and tests the actual CLI. No real capture, game performance, frame timing accuracy or long-running soak is verified by those tests.
