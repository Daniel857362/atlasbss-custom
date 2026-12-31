# Smooth ordinary farming

Selected changes from the corrected `atlasbss-smooth.zip`, reviewed against the
old 525201e base and ported to the integrated 1452902 source. The
[supplied Russian report](smooth-farming-report.ru.md) is archived with line
endings normalized; its references to an older compiled distribution and its
original test methodology describe the upload, not this integration.

## Behavior

- Regular selected-field farming (`set_field`) keeps an eligible ordinary
  token or leaf target while still passing the existing lifetime, range,
  overlap, field and avoidance checks. A higher-priority bloom may replace the
  previous bloom, while equal-priority blooms retain a still-valid target.
- After every two new eligible ordinary actions, the existing scheduler is
  allowed to re-evaluate work during a bounded 0.3–0.5 second pacing interval
  (wait slices capped at 30 ms). A repeated valid target does not consume
  another action. Replaced or expired targets must be revalidated.
- The ordinary leaf wait returns to the scheduler after at most 0.2 seconds
  plus one Heartbeat, unless collection finishes earlier. It does not keep
  waiting on a replaced leaf.
- In ordinary farming only, Shift Lock activation retries are spaced at least
  0.5 seconds apart, the face task waits for lock confirmation before rotating
  the camera, and camera/gyro steering is smoothed at a 90°/s maximum with
  coefficient 3.2. Unlocking is not delayed.

## Scope and limitations

The regular pacing policy is not applied to boss/normal-mob/Windy tasks,
loot collection, quests (including Petal & Bloom Priority), RBC, follow or
other automatic field redirects, priority-token handlers, conversion,
manual pause, safety/avoidance, precision/scorching contexts or cancelled
actions. Existing nonordinary camera parameters and task behavior are retained.
The trade-off is that deliberately slower ordinary interactions can reduce
ordinary collection throughput; no real-game performance gain is claimed.

No new worker, UI options, or external service is introduced. The old archive's
compiled script was not imported. The release build must be regenerated from
combined current source before publishing.

## Verification

- Lune 0.11.2: `lune run smooth_farm_test.luau` PASS (185 checks including
  actual edited task entry points with local mocks, 100 repeated Shift Lock
  activation calls, expiry/replacement, ordinary/quest priority separation,
  Windy loot, RBC and NoField bypasses, and camera speed limits).
- Lune/darklua 0.19.0 full normal/dev build and distribution compile check PASS.
- All existing offline test files PASS, including Petal Priority (239 checks),
  normal mob timers, Windy, sticker/planter, quest, and face controls.
- No live Roblox client, executor, or real account was used. Actual camera
  smoothness and collection speed in-game remain unverified.
