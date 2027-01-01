# Lag Analytics and Anti Lag

Open Webhook → Lag Analytics and turn on FPS Monitoring. Enable the main webhook or enter a separate Webhook URL. Send Report Now includes a partial sample marked with an asterisk and leaves the automatic schedule unchanged. Turning monitoring off or rejoining starts a new session.

The first complete sample is the baseline. Delta compares the latest sample with the previous one. Long reports show selected rows with the sampling step and always include the latest row. Totals and peaks cover all complete samples in the reporting period, up to five hours. A ring buffer holds 302 samples and retains the baseline separately. Unfinished samples carry over to the next scheduled report.

- Average FPS is the frame count divided by elapsed frame time. Minimum and maximum FPS use individual frames. The 1% low is the reciprocal of the average duration of the slowest 1% of frames. A histogram estimates p95 and 1% low in 0.25 ms bins up to one second, 10 ms bins up to two seconds and one overflow bin. Maximum frame time is measured directly.
- Each slow frame counts once. Freezes are excluded from stutters. Timestamps record when rendering resumed. Frames delivered while minimized are included.
- Low FPS alerts use the average of each completed sample and run at most once every 15 minutes. A scheduled report takes precedence. Analytics sends are spaced at least 15 seconds apart. After an error, the minimum wait is one minute, extended by Retry-After.
- Lua and total memory use MB. Instances is the global Stats count. Workspace, PlayerGui, Effects or Particles, and Debris include only direct children. A dash indicates missing data. Sample measures Atlas session stats collection time. Growth alone does not establish a leak.
- Anti Lag runs independently. Auto Cleanup is off by default. Console rows return to the pool after 30 minutes. Cleanup preserves the baseline and latest two samples when removing history older than five hours. Token records expire one second after their End timestamp. Active connections are preserved. Optional visual cleanup only removes Atlas debug route markers older than five minutes without children.
- Memory is sampled immediately before and after cleanup. Garbage collection is not forced, so readings may stay flat or rise.

Run `lune run lag_test` for synthetic tests with a simulated Discord webhook.
