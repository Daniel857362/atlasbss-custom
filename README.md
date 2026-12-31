# Atlas BSS Custom

An unofficial, experimental build of [Atlas BSS](https://github.com/Chris12089/atlasbss) for Bee Swarm Simulator. This fork focuses on farming controls, combat, quest handling, local decision scoring, and Discord session reports.

> [!IMPORTANT]
> **Development build — not a finished replacement for Atlas.** The features below are implemented in source or are explicitly marked experimental. Local/mock tests are available, but live in-game behavior and Discord delivery have not been comprehensively verified. Several inherited UI switches still have no implementation. Use only in environments where the game's rules permit the relevant automation.

## Contents

- [Feature status](#feature-status)
- [Farming and field management](#farming-and-field-management)
- [Combat and boss timers](#combat-and-boss-timers)
- [Quests, planters and toys](#quests-planters-and-toys)
- [Scoring and quality assessment](#scoring-and-quality-assessment)
- [Robo Bear Challenge](#robo-bear-challenge)
- [Discord webhook reports](#discord-webhook-reports)
- [Farm graphs and session statistics](#farm-graphs-and-session-statistics)
- [Current limitations](#current-limitations)
- [Development and testing](#development-and-testing)
- [Credits and license](#credits-and-license)

## Feature status

| Area | Available in source | Status |
| --- | --- | --- |
| Home / controls | Session counters, current activity, global pause, field recovery | Implemented |
| Farming | Field selection, token priorities, boosts, Guiding Star, conversion, sprouts and Puffshrooms | Implemented; live validation pending |
| Combat | Boss cooldown labels, normal-mob timers and selected field visits, Vicious Bee, Windy Bee, Mondo Chick, Stump Snail training | Implemented / experimental |
| Quests | NPC selection, objective handling, separate claiming, progress display | Implemented; objective-specific limitations |
| Planters | Nectar, cycle and manual modes; growth data | Implemented |
| Scoring | Optional RBC token scoring; local bee and quest ranking; Dapper Shop potential | Implemented / experimental |
| Robo Bear Challenge | Entry, quest and bee selection, basic cog upgrades, gathering and reward collection | Experimental; mock tested |
| Discord reports | Configurable text embeds and active garden PNG | Implemented; live delivery pending |
| Graph | Local high-resolution PNG with rates, buffs and optional activity | Implemented; live delivery pending |
| Dashboard | Inherited interface | Not implemented |

## Farming and field management

### Farming and token selection

- Smooth regular farming: stable valid token, leaf and bloom targets; a short 0.3–0.5 second pause after a burst of two new ordinary actions; gentler facing and limited ShiftLock retries. This is scoped to regular set_field farming, not quests, conversion, Windy loot, boss safety or priority jobs. It may trade some ordinary throughput for less abrupt movement. [Details & limitations](docs/smooth-farming.md).
- Routine movement stability: at least 300 ms between distinct ordinary movement targets; moving versions of the same target remain followable. Flame centers are held for up to 600 ms while coverage remains useful, and no movement is issued solely to recenter when current coverage is equivalent. Environmental wakeups are coalesced, and facing-only/inactive fire effects no longer interrupt routine walking. Urgent tokens, precise targets, conversion, combat and avoidance bypass the motion guard. See [Flame motion](docs/flame-motion.md).

- Selected and actual field are shown separately in Home. The activity panel also shows the current target, action, NPC, quest and objective when available.
- Multi-select lists have one button: **Reset All** deselects every available option (0/N), including search-hidden entries, then changes to **Undo** to restore the exact pre-reset selection. Allowed Fields and other inverse lists save all current choices as exclusions to reach 0/N. Restoring spending/destructive selections still requires confirmation. Individual edits, closing the list, or external changes invalidate undo. Custom token, sticker and Memory Match blacklist windows clear their checked selections too. Numeric settings and master toggles are unchanged.
- The farming UI retains token priority selection, farming priorities and configurable handlers for in-field abilities, including petals, bubbles, clouds, marks, lobs, coconuts and showers.
- **Unified Mob Loot (global slot #4)**: after confirmed normal or boss kills, collect remaining observable item/sticker/honey/treat drops and delayed tokens before returning to quests or the next mob. Includes Windy's previous-field transition handling, bounded local outside-field loot, and death/respawn recovery for known fields. RBC remains slot #3. [Details & limitations](docs/mob-loot.md).
- Token priority is higher by default: precise and petals, Token Link (#3), Priority Tokens (#4), then Digital and timed abilities; Other Tokens precede clouds, fuzz bombs, leaves and flowers. Conversion, safety, quest tasks and unified post-kill Mob Loot retain their own precedence. Reachable stickers outrank ordinary selected loot at default levels; all existing named Loot switches (including eggs) default on; Treats remain optional. New reachable link/priority tokens can interrupt only replaceable regular farm work; custom saved priorities and token selection are respected. [Exact order and limitations](docs/token-priorities.md).
- **Manual 1–100 token preference draft (source only):** opens as a separate mode of Priority Tokens and retains the original 1–10 editor. Legacy 7 is projected as 70, a legacy displayed 0 becomes draft 1, and new 7 is stored as 7; separate profile keys preserve drafts and optional selections through export/import. No effect on automatic collection, task order, movement, or the unchanged distributed script. [Documentation and tests](docs/token-preference-editor.md).
- Individual token levels: in Farming > Priority Tokens, set 1–10 (10 highest), or 0 to disable optional priority. Legacy enabled tokens start at level 5. Sticker and Token Link default to 10 and stay enabled. In regular farming, Link and other priority tokens share the higher available farm slot, with higher level winning; Link wins equal-level ties and stickers outrank ordinary equal-level loot. Task-required loot, safety and dedicated Windy/RBC behavior retain special handling. Saved profiles keep their original enable/disable choices.
- Sprout and Puffshroom tasks include field/rarity selection; the Puffshroom implementation has rarity and level/field preferences.
- Conversion code supports configurable backpack and hive balloon behavior. Not every inherited conversion or hive-color control has separate live verification.

### Field boosts and Guiding Star

- Field boost selection follows the strongest available allowed boost. Minimum and Wanted are separate thresholds; an empty booster selection follows existing boosts only.
- Booster machines, Dice and Glitter have a bounded consumption policy. Dice and Glitter caps default to zero, count attempts during the script run, and are shared across toggles. Unconfirmed consumable requests pause further attempts.
- Existing boost selection takes precedence over Guiding Star by default. Guiding Star follows accessible allowed fields; its behavior has been tested with simulated events only.
- Field Wind selection code exists, but Farm Winds is not wired to enable the task.

### Controls and movement

| Control | Behavior |
| --- | --- |
| Stop Everything | Pauses automation without clearing individual toggles; interface and local counters stay active. Automatic webhook delivery is also paused. |
| Pause on WASD / Space | Enabled by default; movement input pauses farming until 2.5 seconds after the last movement key is released. Text-box input is ignored. |
| Check Field | Checks actual versus selected field while Autofarm is active, defers to higher-priority jobs and retries stalled travel. Configurable 2–30 seconds (default 10). |
| Lock Farm Field | Blocks Follow Player, Field Boost selection, Farm Winds, Guiding Star and Farm in Planter Field; conversion, quests, bosses, loot and toys remain enabled when configured. Open **Lock Field FAQ** next to the switch for details. Toggling can interrupt the current routine task. |
| Face settings | Shift Lock preserves pitch and zoom and yields to mouse movement; facing methods share a turn-rate limit. |
| Lob Bounce | Adjustable rebound wait (0–5 seconds, default 1); a token that expires before the wait ends is skipped. |

## Combat and boss timers

**Combat audit:** [all 67 controls and test results](docs/combat-audit.md). 11 timer indicators passed isolated display tests, 28 settings have source consumers, 4 cover only some advertised contexts, and 24 remain stubs or observation-only. The boss timer source now presents an invalid visible `0?` as `Unavailable` rather than a countdown; this does not repair missing game data. The distributed `script.luau` is unchanged, so the source-only presentation fix is not yet in that artifact.

**Manual amulet editors (source only):** The three existing Configure Amulet buttons for King Beetle, Shell and Ant now open independent session drafts for manually entered comparable statistics. The result is advisory, never an equipment selection or a purchase. [Editor documentation and tests](docs/combat-amulet-manual.md). The six Auto Amulet/Auto Keep Old settings remain unimplemented; the distributed `script.luau` is unchanged.

**Manual companion:** [Combat observation journal](offline/combat/index.html) records separate user-observed locations, cooldowns and defeat history, and compares manually supplied King Beetle, Shell and Ant Amulet stats. It is an offline notebook, not a game integration or an automatic combat implementation. [Instructions and limitations](offline/combat/README.md).

### Combat features

| Target | Current implementation |
| --- | --- |
| Vicious Bee | Dedicated task, visible level / gifted filters and optional daily reward tracking. |
| Windy Bee | Visible level filters, bounded grounded cloud jumps, priority old-field loot, warning-disk evasion and observed knockback recovery, local daily kill cap. Live behavior unverified. |
| Mondo Chick | Dedicated task with preparation/loot settings. Its countdown is estimated from detection. |
| Stump Snail | Training task and optional low-health distance handling. |

Vicious and Windy daily histories are **local to this device** and reset at midnight UTC. Windy's “Stop Farming Degraded Loot” is a configurable cap on observed kills, not a direct measurement of degraded drops.

Mondo and Stump Snail have separate, opt-in distance controls below 30% health. Distances are displayed in meters (0.28 m per stud); actual movement is limited by the available field space. The guard avoids direct routes through the danger zone where possible.

### Boss timer display

The Boss Timers panel contains cooldown labels for:

- Commando Chick
- Coconut Crab
- Tunnel Bear
- King Beetle
- Stump Snail

A timer display **does not imply an implemented auto-kill task**. Coconut Crab, Tunnel Bear, King Beetle and Commando Chick automation remain unfinished. Do not treat combat UI controls as a guarantee of functionality.

### Normal mobs and Auto Kill timers

- Six categories: Ladybug, Rhino Beetle, Spider, Mantis, Scorpion and Werewolf, using 16 individual known game spawner IDs. Each keeps a separate last confirmed server kill time and current cooldown in a session-wide cache, surviving quest changes, farming and character respawn.
- Combat → Monsters displays the minimum confirmed timer among eligible fields for each category. Ready means at least one confirmed ready spawner; Known min indicates incomplete data, and Unavailable means no confirmed usable value. Avoid Mobs and Aphid do not display a respawn timer; Aphid is event-driven.
- Selected Auto Kill switches and ordinary mob quests perform bounded visits to fields containing confirmed ready spawners. Quest mob actions precede routine selected mobs; a shared attempt/backoff prevents switching tasks from restarting the same visit. These are normal field-movement/farm attempts, not guaranteed kills or fabricated timestamps.

### Windy Bee movement and loot

- A dormant observed Windy NPC/cloud is approached and jumped into with a grounded, rate-limited sequence. A failed awakening has bounded timeout and retry backoff. No guessed spawn remote or teleport is used.
- A confirmed kill, disappearance, or observed field change opens a separate high-priority drain of the previous field. Stickers, item tokens and honey/treat drops observed in that field are tracked until collection/expiration, with a short late-drop window and bounded safety timeout. Actual token events do not identify their source.
- Visible warning disks trigger in-field evasive movement where an escape exists. Abnormal horizontal motion during a fight is treated as possible knockback, allowing normal landing/recovery before following the target. An exact Windy-specific pre-attack signal has not been verified.
- Loot is ahead of the next Windy field, quests and routine farm but respects stop, manual pause, menus and death. It can return to the old field after knockback or respawn while relevant tokens remain. No live game testing has been performed.

[Combat update and limitations](docs/combat-timer-windy.md).

## Quests, planters and toys

### Quests

- Separate selection of main and repeatable NPC quests, and separate auto-claim selection.
- Supports objective-aware field selection (including pollen color and field-specific petals), goo, selected token/ability objectives, Memory Match and planter-related tasks.
- Optional **Prioritize Petals & Blooms** (off by default) checks observed matching quest targets every 10 seconds when the quest scheduler runs. It respects quest field/color restrictions and returns to regular quest/farm selection if no matching target exists. [Details & limitations](docs/petal-priority.md).
- Home shows the active quest, NPC, target field and objective.
- Seasonal NPC settings are conditional on Beesmas.
- Ordinary mob goals use confirmed per-spawner timers and shared bounded visits; Rage visits remain separate timed attempts, not guaranteed completions. Quest donation requires a matching item and amount of 1; independent Toys functionality may still consume its own configured items.
- Ant Challenge and automated crafting remain unavailable. Unsupported quest objectives are not guaranteed to complete.

### Planters and nectars

- Nectar, cycle and manual planter modes, with planting, harvest and retry handling.
- Separate allowed planter selection and quest-specific planter settings.
- Reporting shows the five nectar timers and active planter growth percentages and fields when data is available.
- Sticker, Ticket and Festive planters are protected until fully grown. Cycles wait for remaining previous-cycle planters even when a time or percentage threshold has passed. Manual mode supports independent planting and harvesting.
- The presence of 14 planter icons does not imply implementation of every possible planter optimization.

### Toys and other activities

See the [64-control Toys source audit](docs/toys-audit.md) and [manual observation checklist](offline/toys/index.html). The checklist does not interact with the game.

- Configurable toy handling, Field Boosters and selected Memory Match games are present.
- Wind Shrine logic and item-use settings remain separate from quest-specific donation limits.
- Badge farming and other inherited controls may still be placeholders. See [Current limitations](#current-limitations).

### Stickers

- **Auto Sticker Stacker** uses only selected, unplaced, eligible stickers that the game reports as donatable. Optional 25-ticket activation is off by default. A confirmed server cooldown transition is required before another attempt.
- **Auto Discard Stickers** acts only on the explicit discard list of unplaced ordinary stickers. Protected/system stickers, Star Signs and types selected for stacking are excluded. The discard switch must be confirmed again after a profile load or allowlist edit; it is not saved as enabled. Missing confirmation stops the task instead of retrying automatically.
- Sticker Printer retains its existing egg selection. Hidden wall-sticker collection is not implemented: the live collectible interface is not established, and dropped sticker tokens are a separate mechanic.
- The new sticker actions are mock-tested, not verified in the live game. Review the selected types and use expendable test items if you choose to verify them.

## Scoring and quality assessment

Atlas uses **local, deterministic heuristics**, not an external AI model.

| Assessment | What it considers | Limitation |
| --- | --- | --- |
| RBC bee choices | User-editable bee type priority per color preset, then level at equal priority | Heuristic ranking, not a guaranteed optimal hive. |
| RBC quest choices | Reward, supported objective type, accessible field, hive color and difficulty | A heuristic for the presented options; not a guarantee of completion. |
| Adaptive RBC token scoring | Estimated travel time, remaining token lifetime and nearby priority-token density | Optional and experimental. |
| Dapper Bear Shop | Reported offer name, potential and reset time when available | Reports offer data; automatic purchase and shop quality selection are not implemented. |
| Farm performance | Honey rates, backpack utilization, buff durations/stacks and observed activity | Based on available session samples; not a validated long-term efficiency score. |
| Windy daily cap | Observed server kill events recorded locally | Counts kills, not actual drop quality. |

The score implementation is in [`src/features/rbc_score.luau`](src/features/rbc_score.luau). Amulet quality comparison and automatic keep/replace logic are **not implemented** in the current task module despite inherited settings.

## Robo Bear Challenge

**Experimental; tested with mocks only.**

**Separate offline manual companion:** [RBC Decision Lab](offline/rbc/START.html) provides a balanced / maximum-round / Cogs strategy planner, editable bee presets, intermission resource budgets and Cog Amulet comparison. Download the folder and open START.html. It accepts manually supplied data only and does not connect to Roblox, send actions or modify the Atlas runtime. See [Russian instructions](offline/rbc/README.ru.md), the [20-control RBC feasibility audit](docs/rbc-feasibility.md), and the [manual equipment checklist](offline/rbc/equipment.html).

Current scope includes NPC dialogue, challenge entry using owned Robo Passes, choosing a quest and bees, local scoring against a color preset, basic gathering and reward collection. When enabled, it chooses one matching affordable cog upgrade per round.

Under **RBC > Preset > Configure Bee Priority**, edit all 46 bee types listed in the repository for the selected Red, Blue or White preset. Each has an independent saved 0-20 priority (20 highest, 0 last resort); bee level breaks ties. Reset Preset restores the original type/color weights for that preset only. The next unsubmitted bee choice uses the current settings; previously submitted choices are unchanged. The default type weights are unchanged, but level can no longer outweigh a higher priority.

Owned passes can be used for successive challenges; the implementation does not buy passes. The selection interface depends on live challenge options, so its availability is not guaranteed after entering an already-started challenge.

Not implemented: advanced combat, special objectives, rerolls, drive purchases, equipment switching, amulet selection and some legacy challenge controls. Source audit confirms the inherited Quit When Reached Round, Reroll Bees For Digital, Kill Gold Cogmowers, Drives To Buy and custom upgrades/equipment switches do not yet have RBC task handlers. Disable RBC When Reached Round does have a handler. No live challenge was run for this change.

## Discord webhook reports

Normal reports use a configurable Discord webhook. Only selected fields are included, unavailable data is omitted, and empty reports are skipped.

### Report contents

| Block | Information |
| --- | --- |
| Honey | Honey per hour, session honey and uptime (each separately opt-in). |
| Balloon | Current pollen and blessing multiplier when available. |
| Nectars | Remaining time for all five nectar types. |
| Planters | Active planter name, growth and field. |
| Items | Session inventory changes for tracked eggs, jellies, treats, waxes, rare materials and other items (41 tracked item types, with aliases for game data keys). |
| Quests | Completed quests grouped by NPC. |
| Stickers / Beequips | Counts of newly observed IDs since startup, including items placed in the inbox. |
| Digital Bee | Counts of Red, Blue, White and Glitched Drives. |
| Dapper Bear Shop | Offer names, potential and reset time, if available. |
| Console | Latest Atlas status only, not a full console log. |
| Disconnect | Optional disconnect notification. |

### Delivery and visuals

- Normal report interval: **1–60 minutes** (default 3).
- Standard reports include a locally rendered PNG of selected **active nectars and planters**, independent of Graph Settings. A rejected image attachment (HTTP 400, 413 or 415) falls back to text.
- The extended graph has its own webhook settings and schedule.
- The external websocket image relay is disabled; PNG rendering occurs locally and is submitted directly to the configured webhook. Binary multipart HTTP support is required.
- The report's in-game values and live delivery still require end-to-end testing.

Use the Webhook panel's test control to validate the destination before relying on scheduled reports. Do not share webhook URLs, tokens or configuration files, and never commit them to GitHub.

> **Icon status:** original nectar and planter icons are already present in the rendered reports. A full inline custom-emoji system for items, NPCs, fields, drives and Beequip is not part of this build. Server emoji IDs must not be assumed to work across all Discord servers.

## Farm graphs and session statistics

Graph Settings produces a locally rendered **2240 px wide** PNG with adaptive height and anti-aliased strokes. It can include:

- Honey rate (rolling 60-second rate) and one-hour session charts.
- Optional backpack history, buff uptime and approximate activity.
- Buff uptime for 18 effects across 16 rows; the three Boost traces share one axis. Game icons are embedded in the renderer.
- Live buff stacks and durations, nectar rings relative to 24 hours, planter growth and selected balloon information.

Graph delivery requires Send Session Honey and the graph settings to be active. It has a separate interval of **1–120 minutes** (default 60). Sampling is every second with Include Buff Uptime enabled, otherwise every five seconds; the rolling history retains up to 12 hours in memory.

### How to read the statistics

- S/M = active seconds per observed minute while in Gather mode.
- Average stacks are time-weighted; intervals are clipped to known buff expiration times.
- Observation gaps above 2.5 seconds are excluded from buff uptime calculations; a dash indicates insufficient data.
- Sticker and Beequip counts are sampled every two seconds and before reports. Reloading starts a new session.
- Inventory numbers show net changes from startup, not necessarily independently verified drops.

## Current limitations

**Not yet implemented or not verified:**

- Automated Coconut Crab, King Beetle, Tunnel Bear and Commando Chick kill tasks; ordinary mob field visits and Windy behavior have mock coverage but not live acceptance.
- Ant Challenge, automatic crafting, automated amulet selection, automatic Dapper Shop buying, badge farming and other inherited placeholder tasks.
- Advanced Robo Bear Challenge features listed above, hidden wall-sticker collection and monthly planter rewards.
- Automatic reporting of per-boss / per-mob kill totals, cross-session farm statistics by field and persistent Dashboard history.
- Full inline custom emoji for Discord across arbitrary servers. The locally attached report PNG is already independent of server emoji slots.
- Complete in-game regression testing, live webhook/PNG delivery and real challenge performance.

The fork is changing quickly; source implementation, local/mock verification and live acceptance are separate milestones. UI labels alone are not evidence that a feature works.

## Development and testing

The repository retains the original source layout and AGPL license. Source is under [`src/`](src/); the build uses [Lune 0.11.2](https://github.com/lune-org/lune), darklua and StyLua.

Local build and validation commands (from the repository root):

```sh
lune run .vscode/build.luau
lune run test.luau
lune run check.luau
```

The build produces `dist/script.luau`; the existing repository workflow copies it to `script.luau`.

Additional local tests:

| Test | Coverage |
| --- | --- |
| `lune run quest_test.luau` | Quest selection and simulated objective handling. |
| `lune run rbc_test.luau` | Mock RBC flow and scoring, including edited bee picks. |
| `lune run rbc_bee_priority_test.luau` | 635 checks of all three bee presets, UI, ranking and profile import/export. |
| `lune run guard_test.luau` | Low-health boss distance logic. |
| `lune run face_test.luau` | Facing behavior. |
| `lune run field_return_test.luau` | Field recovery and task interaction. |
| `lune run sticker_test.luau` | Sticker selections, spend/discard guards, confirmation, and Sticker Planter cycle/manual regressions using mocks. |
| `lune run petal_priority_test.luau` | Petal/Bloom quest priority and farming fixtures. |
| `lune run mob_timer_test.luau` | Per-spawner timers, shared visit bounds, respawn and quest integration. |
| `lune run mob_timer_ui_test.luau` | Per-category minimum timer, unknown handling and UI binding. |
| `lune run lock_field_faq_test.luau` | FAQ content, adjacent button binding, opening, closing and reopening. |
| `lune run smooth_farm_test.luau` | Regular action pacing, target retention, bypasses, and camera/ShiftLock mocks. |
| `lune run token_priority_test.luau` | Default priorities, named loot defaults, safety/override gates, sticker selection and real token-event hook mocks. |
| `lune run token_level_ui_test.luau` | Individual sliders, bulk controls, legacy profile migration, actual config import/export and modal lifecycle. |
| `lune run flame_motion_test.luau` | 300 ms target gate, 600 ms cluster hold, event coalescing, actual task and LocalFX mocks. |
| `lune run windy_test.luau` | Dormant jumps, priority loot, target changes, recovery, cancellation and death. |
| `lune run mob_loot_test.luau` | Shared global loot slot, confirmed kills, exact field, late drops, duplicates, respawn and bounded local fallback. |
| `lune run multiselect_test.luau` | Real dropdown/toolbar mocks, reset all, search-hidden options, undo, inverse filters, dynamic lists and spending safety. |

These tests don't replace live game or Discord verification. Keep private user settings and webhook credentials outside the repository.

## Credits and license

- Original project: [Chris12089 / Atlas BSS](https://github.com/Chris12089/atlasbss), with contributions from upstream [PR #73](https://github.com/Chris12089/atlasbss/pull/73) and [PR #76](https://github.com/Chris12089/atlasbss/pull/76). Sticker adapter interfaces informed by the AGPL-licensed [upstream PR #46](https://github.com/Chris12089/atlasbss/pull/46); ordinary spawner identities referenced from [PR #62](https://github.com/Chris12089/atlasbss/pull/62).
- Original script credit: chris12089. Original Dashboard credit: rosegoldisntgay.
- This is an unofficial modified fork (2026-12-31). All original copyright notices and [AGPL-3.0-only license](LICENSE) are retained.
- Graph label masks derived from Lato Bold are distributed under the SIL Open Font License; see [Lato-OFL.txt](Lato-OFL.txt).
- Game names, artwork and icons remain the property of their respective rights holders. Their presence does not imply official affiliation.
