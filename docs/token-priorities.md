# Token priorities

The main scheduler uses unified Mob Loot at global #4 after RBC; ordinary field tokens still do not launch a global task or interrupt conversion. Confirmed mob drops and Windy field transitions use the bounded shared loot stage; active bosses/events, quests, planters and selected mob tasks otherwise retain their order. During a farm cycle, conversion, equipment, field arrival, hazard avoidance, coconut combo, sprinklers, materials, X-Flame and precise preparation remain ahead of the configurable list.

## Default configurable priorities (highest first)

1. Precise
2. Petals
3. Token Link (was 9)
4. Priority Tokens (was 10)
5. Digital Smiley
6. Digital Bear Morphs
7. Digital Duped Tokens
8. Showers
9. Coconuts
10. Lobs
11. Blooms
12. Bubbles
13. Fires
14. Other Tokens (was 16; marks/balloon overlap still computed)
15. Clouds
16. Fuzz Bombs
17. Leaves
18. Flowers

Priority Tokens ranks reachable eligible tokens by individual levels 1–10 (10 highest), with nearest wins at equal level except the sticker wins an equal-level tie. Sticker defaults to 10, other enabled named tokens default to 5; a user can set Sticker lower to prioritize eggs or other loot. Task-required tokens remain above optional loot. RBC and dedicated loot-only behavior retain the previous sticker tier and adaptive scoring; default buff refresh occurs if appropriate. The existing named Loot list defaults to enabled, including eggs, jelly, tickets, waxes, rare materials, and other listed items. This does not invent unknown token IDs or classify every unrecognized item. Treats and ordinary ability tokens retain their previous defaults; user selections still apply. Token Link retains its own configurable farm task slot. In ordinary farming, its 1–10 level is compared against the other eligible priority candidates at the first available of the two priority task slots.

New same-field reachable links and priority tokens can cancel a lower-priority ordinary token/cloud/fuzz/leaf/flower action through the existing scheduler cancellation flag. No preemption during travel, conversion, combat, quests, danger handling, active bubbles/flames, manual pause, or a more important task. Duplicate spawn IDs and expired/unreachable tokens do not request cancellation. Smooth Farming pacing still applies only to regular token/leaf/bloom actions; priority tokens are exempt.

Saved custom preferences are not overwritten. Use Farming > Farming Priorities > Reset for the new order, and Priority Tokens > Loot > Reset for the new default loot selection. The defaults apply to new/reset settings immediately. The next farm cycle rechecks higher main tasks as before. Testing is isolated and does not establish live reward capture or farm throughput.
## Individual levels

The Priority Tokens modal has a 0–10 slider per existing named item. 0 removes optional priority, retaining the previous level for Enable All. Sticker and Token Link have 1–10 sliders (both always enabled, default 10). The legacy checked-token map is unchanged, and each numeric preference is saved through the normal profile schema. Enable All/Disable All changes enabled state for that group, Reset also restores default levels. Existing live named token observations reclassify on changing the enabled map; levels affect the next target selection. Tokens already walked past or expired are never restored. Link wins equal-level comparisons to preserve its old precedence. A higher reachable loot level wins over a lower Link level, regardless of which task slot comes first. The shared comparison is disabled in special combat, quest, safety and RBC/loot-only contexts, and respects either task skip flag. Digital routes retain separate controls. Conversion, travel, danger, quest tasks and special Windy/RBC behavior are not reordered.
