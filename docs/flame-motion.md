# Flame and ordinary movement stability

## Observed source-level causes

- Both Flames and X-Flame previously re-scored all grid points on every scheduler visit. Newly spawned or expiring fires can move the best center by one grid step, even while the player is already covered by the same flames.
- LocalFlames woke X-Flame every time a new flame appeared whenever the Scorching option was enabled, even if the aura was inactive. The Face Fires option also recorded flames and could wake flame farming when the actual automatic flame feature was disabled. New bubbles, clouds and fuzz bombs could continually cancel lower-priority movement.
- Ordinary FarmParticle calls previously accepted a new target immediately; the older two-action pacing was applied only to selected ordinary token, leaf and bloom handlers. Multiple overlapping targets can cause abrupt changes in movement, independently of camera/Face Lock smoothing.

## Changes

- A single scoped motion gate (300 ms) limits distinct routine movement goals across ordinary tokens, leaves, flowers, flames, X-Flame clusters, bubbles, clouds and fuzz bombs. It does not delay a target already being followed or collecting within reach, and does not delay priority tokens, Token Link, Precise targets, conversion, travel, combat, hazards or dedicated loot tasks. During a rejected switch it stops the previous routine motion once and yields at most 30 ms before scheduler re-evaluation; no worker or extra input loop is created.
- Flames and X-Flame share one safe, field/character-scoped cluster selection. A valid center is held for up to 600 ms while coverage remains useful, then re-evaluated. A safe center covering almost as many flames is preferred to avoid small shifts. The existing 15-stud coverage and 5-stud movement range remain; when current coverage is equivalent, no new movement is required. Invalid, expired or out-of-range flame targets are not retained. During an ordinary cluster walk, live coverage is rechecked every 150 ms so a completely vanished cluster cannot keep pulling the player.
- Routine environmental wakeups share a 300 ms coalescing window and do not interrupt urgent priority/Precise actions. Fire wakes only when the actual Flame Heat refresh or Scorching Aura condition warrants it; Face Fires still observes the fire for direction without waking the farming task. True passive activation and hazard handlers retain their existing priority. Outside routine farming, existing special task timing is preserved.

These are code-level changes and isolated mock tests. Actual movement under a crowded live field, network latency, camera controls and real buff throughput still need an in-game comparison. This does not claim that every visual jerk is caused by the script.