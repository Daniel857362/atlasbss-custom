# Manual Combat amulet comparison (pure module)

Module: `src/features/combat_amulet_compare.luau`. Accepts only explicitly entered comparison rows. The caller must identify the same supported amulet type (King Beetle, Shell or Ant) on both sides and separately confirm the complete, comparable characteristics, units, and any non-numeric effects. The module receives no game state and does not infer a type, statistics, missing values, hidden effects or preference. It does not choose, buy, discard, replace or apply anything.

`Compare(rows)` expects a nonempty dense array of 1–25 records:
- name: nonempty string, up to 64 UTF-8 characters, leading/trailing whitespace ignored;
- unit: string, up to 16 UTF-8 characters; empty string is permitted for dimensionless values;
- current, candidate: finite numbers, absolute value at most 10^12 (input validation limit only, not a game-stat ceiling);
- prefer: exactly "higher" or "lower", supplied explicitly by the user.

Duplicate normalized stat names (ASCII English and Russian Cyrillic case-insensitive), holes, additional array keys, malformed text, missing fields, wrong types, NaN and infinity invalidate the **entire** comparison. Different units for the same name are not a second statistic. Units must already match between the two amulets; a row's single unit field is not a conversion.

Returns `{ outcome, stats }`. On invalid input outcome is "incomplete" and stats is empty. Otherwise each normalized stat contains name, unit, current, candidate, delta (candidate minus current), and verdict ("improved", "worse", "equal"). Both directions improved/worse yield "tradeoff"; only improved yields "candidate"; only worse yields "current"; otherwise "equal". This is dominance **only among the explicitly supplied numerical characteristics**, not a recommendation to replace something in the game. If an effect is missing or cannot be expressed as an agreed comparable number, the caller should not mark the input complete.

No mutation or stored state, no dependencies or remote/game APIs. The caller supplies data and renders the result for manual review. This module by itself is not a UI or a functioning in-game amulet action.

## Isolated test

`lune run combat_amulet_compare_test.luau` uses only manually constructed synthetic rows. No live game behavior is tested.
