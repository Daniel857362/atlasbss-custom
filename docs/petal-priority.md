# Petal & Bloom Quest Priority

Optional quest behavior integrated from the supplied source archive (base main:
`525201ee6e35e74172b9c1af86847bc8cad0a66f`). The
[original Russian report](petal-priority-report.ru.md) is archived with line endings normalized;
its bundle line numbers and test description refer to the supplied archive,
not this rebuilt distribution.

## Enable

Quests → Auto Complete Quests → Farm Petals → Prioritize Petals & Blooms.
The final switch defaults to off. Farm Near Blooms is not required in the new
mode. Existing quest behavior remains unchanged when priority is disabled.

- The existing scheduler checks live observed petals and blooms immediately,
  then at most once per 10 seconds while its quest task is scheduled. There
  is no new background worker.
- A matching unfinished petal quest takes precedence within the quest task;
  higher-level task ordering remains intact. Selection respects required
  field/color, field availability, and petal lifetime. Matching loose petals
  rank above blooms; ties prefer the previous field and then the player's
  regular selected field.
- Matching blooms are tracked and considered regardless of the normal Bloom
  setting or its color toggles. The active priority-mode farm task also filters
  expired and unknown-color loose petals for specific-color objectives.
- The cache resets on quest settings/regular selection changes and invalidates
  early if its quest completes/changes or the field becomes unavailable.
  Disappeared objects may remain the selected target until the next scan.
  A completed quest or a lack of matching observed targets falls back to
  ordinary quest selection and then regular farming. It never writes the
  player's configured field.
- The current bloom listener's limitation remains: a bloom that spawned before
  tracking began may not be observed; its Update event does not update the
  local color list. Unknown event formats were not invented. Existing field
  eligibility checks are not a guarantee of route reachability.

## Verification

- Lune 0.11.2: `lune run petal_priority_test.luau` passed **239 checks** of the
  actual source task entry points with local mocks (scheduler, field and color
  restrictions, expiration, selection invalidation, 100 toggle cycles, normal
  fallback, actual bloom/petal filtering).
- Full normal/dev build: `lune run .vscode/build.luau` using darklua 0.19.0.
  Generated type files and the root distribution were rebuilt from reviewed
  source; the archive's precompiled bundle was not copied.
- Existing offline cases: `check.luau`, `test.luau`, `garden_test.luau`,
  `graph_test.luau`, `quest_test.luau`, `boost_test.luau`,
  `face_test.luau`, `field_return_test.luau`, `guard_test.luau`,
  `home_test.luau`, `rbc_test.luau`, `windy_test.luau` passed.
- No live Roblox client, executor, or real account was used, so navigation,
  timing in a live server and actual game events remain unverified.
