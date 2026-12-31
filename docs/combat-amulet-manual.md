# Combat · Manual Amulet editors

The three previously unhandled **Configure Amulet** actions now open the same manual editor for distinct drafts:

- Bosses / King Beetle (`amulet_kb_open`)
- Stump Snail / Shell (`amulet_snail_open`)
- Ant Challenge (`amulet_ant_open`)

The selected type is visible in the modal title. Opening another type closes the current modal; pressing the same action closes it. Enter relevant comparable stat names, units (or blank only for unitless quantities), current and candidate numbers (plain decimals; decimal comma is accepted), and explicitly select Higher/Lower. Confirm all relevant effects and the matching amulet type before comparing. The result states whether the supplied criteria favor the current item, the candidate, neither, or a tradeoff; a per-stat verdict is displayed. Duplicate names, incomplete fields and invalid values are rejected by the data-only comparator or UI. Do not treat this as proof of overall game value: unsupported effects still require human review.

Each amulet type retains up to eight draft rows **in memory for the current session only**. No config, file or server write. Reopening or editing any field invalidates the completeness confirmation. The editor does not receive any item data from the game, claim rewards, replace equipment, select amulets automatically or implement Auto Keep Old.

## Verification

- `lune run combat_amulet_ui_test.luau`: 63/63 UI mock checks. Actual modal registry and existing button-action callback sources tested; synthetic GUI Instances and the actual pure comparator. Independent drafts, duplicate prevention, row cap/removal, incomplete/invalid values, manual confirmation, different preferences, tradeoff, unchanged auto settings, stale callbacks, close/reopen.
- `lune run combat_amulet_compare_test.luau`: 27/27 pure numeric checks (independent module).
- `lune run lock_field_faq_test.luau`: 60/60 existing unrelated UI-action regression checks.

No visual Studio/game run was performed. No loader rebuild. This source-only addition implements the three **manual Configure Amulet button handlers**, not the six Auto Amulet/Auto Keep Old switches. Existing source audit describes the pre-change baseline; these three rows now have a manual UI handler in source, and the unchanged shipped loader still does not include them.
