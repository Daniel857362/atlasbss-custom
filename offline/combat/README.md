# Combat — manual notebook / Личный журнал Combat

Open [index.html](index.html). Standalone offline page, tested from local files, no account, game client, remote API, network, automatic attack, movement, actual spending or equipment replacement.

## Journal

- Choose an actual target and point/field. Ordinary mobs require a location, so separate groups cannot overwrite each other. Input the actual local date/time of observation and manually confirm it. Recording a defeat or visibility is not evidence that the target is currently absent/present or that a reward was granted.
- A cooldown can be entered only from a directly observed positive remaining time for one of the five boss-timer or six regular-mob-timer categories already visible in the Combat menu. No duration defaults are included. If its time basis is uncertain or game-time based, the tool retains the recorded value and does not subtract elapsed wall-clock time. Select the wall-clock basis only if directly established. On expiry the tool says recheck; it never concludes the mob is ready.
- Aphid, Vicious Bee, Windy Bee, Mondo Chick and other listed event subjects support observation and defeat entries, not estimated/fixed respawn schedules.
- Duplicate or conflicting observations for the same target, normalized field/point and timestamp are rejected. Later observation timestamps win even if older observations are imported afterward. No global cooldown state is overwritten.
- The daily counter counts only explicit manual defeat records on the chosen UTC date. It does not claim that UTC is the game server's daily boundary or that a game reward is due. There is no automatic rollover or game inference.
- JSON export/import is explicit. No persistence unless you save the JSON yourself. Invalid import leaves the existing journal unchanged. A valid import replaces it only after confirmation.

## Amulets

The standalone comparison accepts **one identical amulet type** (King Beetle, Shell or Ant) and manually entered paired numeric statistics in the same units. Choose whether a larger/smaller number is preferable. Missing or duplicated information blocks comparison. A Pareto result compares only those values, and a mixed tradeoff leaves the choice to the player. It does not assume any amulet stat table, passive, hidden effect, price, or automatic choice. Cog Amulet has its separate existing RBC page.

## Remaining gaps at 452e8f4

See the dedicated Combat source audit for the full menu-by-menu inventory. Direct observations of the files in this revision:
- Auto Crab, Tunnel Bear, King Beetle, Ant Challenge and Amulet task modules contain only return nil; src/features/amulets.luau is empty.
- src/tasks/farm/avoid/avoid_mobs.luau has a TODO and return nil.
- Wait/Farm Baby Love, Cloud Vials, Crab Oil, Ant Buy Pass, KB/Shell/Ant amulet controls, and Snowbear/Robo Party settings do not have confirmed active handlers in the tracked tree. Commando Chick controls are commented out.
- Stingers/Star Saw whitelist, Vicious/Windy daily observations, ordinary and boss timer labels, Mondo/Stump guard have partial code or local observation semantics; actual server behavior is not verified. The notebook cannot replace runtime implementations.

A legitimate integration would require a documented interface authorized by the game developer (or an owned game), reliable visible or approved timer/state data, confirmed success/results, and testing in that authorized environment. No private interface or automated gameplay is added here.

## Tests

From the repository root, run `node offline/combat/journal.test.cjs`. Real local-browser UI smoke test (hidden isolated profile): `node offline/combat/browser-test.cjs "C:\Program Files\Google\Chrome\Application\chrome.exe"`. Synthetic observations only. Browser tests check actual HTML entry point, confirmation, no fixed timers for event targets, two separate locations, UTC counter, duplicate click, export, invalid/valid import, and manual comparison. No Roblox session or physical game test.
