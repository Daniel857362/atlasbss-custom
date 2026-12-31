# Unified post-kill Mob Loot

## Global priority order

1. Graph status
2. Menus
3. Robo Bear Challenge
4. Mob Loot (replaces the former `windy_loot` task)
5. Hive and subsequent previous tasks in their existing relative order.

## Collection

The existing ServerMonsterEvent kill hook enqueues a bounded session for observed personal kills while autofarm is active; it does not add a remote listener, predict kills, or modify the per-spawner kill timer. Known normal spawners use their verified field; fixed bosses (Coconut Crab, Mondo, Stump Snail) and observed Vicious data use established locations. For unknown sources, use only the player's observed local area (35 studs), including outside-field drops, with no arbitrary cave route. The game token schema does not expose loot provenance; the collector therefore uses genuine observed item/sticker/honey/treat tokens, not claims that every item came from the killed mob. Known named loot is also recognized in the regular or priority token bucket. Ordinary ability tokens are excluded. It waits 3 seconds for delayed drops (extendable to 6), drains acknowledged/expired records and uses a hard 25-second generic field deadline (15 seconds outside fields). A blocked or unacknowledged target is retried with bounded backoff; the collector never fakes collection. Same-field simultaneous kills merge, stale/duplicate events do not prolong the queue (maximum eight sessions). Known-field sessions survive death/respawn until expiry.

Windy observed kill/field-change/despawn capture and 45-second bound remain intact inside the same global slot. The existing Windy daily counter is unchanged; disabling Windy clears only its tracking, not generic loot. Vicious Daily Reward Only still records its confirmed kill and refuses a new hunt as before; its former six-second local loot loop is replaced by this collector. Existing Mondo fallback behavior is not removed. RBC, menus, pause, hazard avoidance and low-health boss safety retain precedence. If RBC continues until loot expires there is no promise to retrieve it afterward, per the requested order.

Source and scheduler tests were run in isolation; a real crowded game, unknown remote source identities, server-specific drop timing, and exact attribution are not verified. Do not interpret the code as guaranteed capture of every in-game item or the implementation of previously stubbed boss kills.