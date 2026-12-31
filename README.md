# Atlas BSS Custom

Unofficial AGPL-3.0-only build, modified 2026-12-31. Based on https://github.com/Chris12089/atlasbss and contributions from pull requests 73 and 76. Copyright notices and license retained.

Includes boss timer labels, Mondo and Vicious tasks adapted to current task names, token icon matching and Discord reports. In-game behavior is unverified. Daily Vicious history is local. Mondo time is estimated from detection. Shop data may be unavailable. Console reports send only the latest Atlas status. Graph Settings sends a locally generated PNG directly to the graph webhook. Enable Webhook, Send Session Honey and Graph Settings for automatic delivery every 1-120 minutes (default 60). Backpack, buff uptime and approximate activity are separately opt-in. One-second samples with Include Buff Uptime enabled (otherwise five seconds) feed the rolling 60-second honey rate and one-hour charts. History covers up to 12 hours in memory. Requires binary multipart HTTP support.

Use Webhook > Webhook URL > Send Test. Enable Webhook for periodic reports. Keep URLs private. Do not commit configuration files.

Build with Lune 0.11.2, darklua and StyLua on PATH. Run lune run .vscode/build.luau, lune run test.luau and lune run check.luau. Copy dist/script.luau to script.luau.

Quest update 2026-12-31. Run lune run quest_test.luau for mocked quest checks. Enable Autofarm, Auto Complete Quests and the relevant NPC toggles. Choose Auto Claim NPCs separately. Let Lobs Bounce suppresses chasing lobs for active bounce goals. Mob and Rage field visits are timed attempts. Choose individual Memory Match games in Toys. Quest donation requires a matching item and amount 1. Independent Toys automation can still use items. Ant Challenge and automated crafting remain unavailable.

## Experimental Auto RBC

Enable Farming > Autofarm and RBC > Auto RBC before speaking to Robo Bear. Use owned Robo Pass permits starting successive challenges until existing passes run out. No pass purchases. Turn this option off for manual entry. Choose a color preset and preferred fields. Automated steps include the NPC dialog, quest and bee selection, one matching affordable cog upgrade per round when enabled, field gathering and claiming rewards. Selection uses local heuristics, not an external model. Special objectives, rerolls, drives, equipment, amulets and advanced combat are not implemented. Some legacy controls are placeholders. Enable before entering because selection options are received live. Tested with mocks only. Run lune run rbc_test.luau.

Keyboard pause is enabled by default. Farm tasks resume 2.5 seconds after releasing the last key. Typing in a text box is ignored. The game clock keeps running.

## Discord reports and farming

Only checked report fields are sent. Honey Per Hour, Session Honey and Uptime are separately opt-in. The graph requires Session Honey. Items show changes since startup for tracked categories. Shop rows and nectar timers appear when data is available. Empty reports are skipped. The external websocket image relay is disabled.

Under Farming enable Farm Lobs and Lob Bounce to wait after the first bounce. Default delay is 1 second, adjustable from 0 to 5 in quarter-second steps. This setting takes precedence over Let Lobs Bounce in quests. A Lob that expires before the delay ends is skipped. Shift Lock preserves pitch and zoom and yields to mouse movement.

## Low health and session reports

Combat > Mondo Chick and Stump Snail have separate opt-in distance controls below 30% health. Distances use 0.28 m per stud. The player tries to stay near the selected radius for Mondo and near the field center for Stump Snail when safe. The task avoids direct paths crossing the danger zone. Available field space can limit the distance. BodyGyro and Shift Lock share a turn-rate limit.

The Discord report now groups quest completions by NPC. Stickers and Beequips count newly observed IDs since startup, including items placed in the inbox. They are sampled every two seconds and before reports. Reloading the script starts a new session. Run lune run guard_test.luau and lune run face_test.luau for the additional tests.

### Field Boosts and Guiding Star

With Auto Farm running, enable Auto Boosters in Toys / Field Boosts to follow the strongest available allowed boost. An empty Allowed Boosters selection only follows existing boosts. Minimum controls field selection. Wanted (at least Minimum) stops further activation. A boost takes priority over Guiding Star in the default queue.

Selected machines are tried first. Require Field Booster gates consumables on a machine activation recorded in the last 15 minutes. Set Dice Limit and Glitter Limit explicitly (both default to zero). Caps count attempts per script run and are shared across toggles. Item order is Glitter, Field Dice, Smooth Dice, Loaded Dice. Loaded Dice and Glitter require standing on the target field. Min Time Left To Roll Dice is in seconds and applies when an allowed boost is already active. Random rolls can land on excluded fields. If an item use is not confirmed within 12 seconds, further consumable attempts pause until Auto Boosters is toggled.

Farm Guiding Star in Farming follows stars over allowed accessible fields until they disappear. Tested with simulated events only.

Full Graph reports render at 2240 pixels wide with adaptive height with anti-aliased strokes. Label masks derived from Lato Bold are distributed under the SIL Open Font License (see Lato-OFL.txt).
Buff Uptime plots 18 effects in 16 rows. The three Boost traces share one axis. S/M measures active seconds per observed minute in Gather mode only. A dash means insufficient observation. The live table also includes other effects. Active durations and time-weighted average stacks include observed intervals only, clipped to known expiration times. Gaps over 2.5 seconds are excluded. Nectar rings represent remaining time relative to 24 hours. Planters show growth. Live details respect the nectar, planter and balloon report switches.

Auto Kill Windy Bee runs under Auto Farm after Vicious Bee. It checks accessible fields, follows visible Windy targets, and reserves six seconds for loot after a confirmed kill. Dormant NPC detection is experimental. Level limits apply when the level is visible. Stop Farming Degraded Loot uses Max Daily Kills as a local UTC cap, counting observed server kill events on this device. It does not measure drop quality or donate items.

Home / Global Controls: Stop Everything pauses automation without changing individual toggles. The interface and local counters stay active. Check Field runs with Auto Farm every 2–30 seconds (default 10). It compares the actual field to the selected field, defers to the priority queue and loot actions, and retries stalled travel via walking routes. It never starts parallel movement.

Standard Discord reports include a local PNG with the selected active nectars and planters, independent of Graph Settings. A rejected attachment (400, 413 or 415) falls back to text.
