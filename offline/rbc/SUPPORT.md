# RBC intermission resource advisor / Советник ресурсов RBC

**Standalone offline manual planning only.** Open [support.html](support.html) in a browser. It works from explicitly typed values; there is no connection to a game client, remote API, automation, background task, or live verification. The supplied example is synthetic and does not claim that any material, booster, or sticker has the example price or effect in the game.

## Usage and safety

- Open the page, enter confirmed values and choose **Проверить варианты**. No online resources or installation are needed.
- Recommendations are locked unless phase is explicitly "between", roundComplete is true and paused is false, with a valid user-defined session ID and positive completed round. No inference from elapsed time, "ready", game events, missing fields, or other phases.
- Each of materials, boosters and Sticker Stacker must be enabled within its own RBC category. No inheritance from unrelated settings. The minimum completed round, global use caps, category/plan use caps, and each spendable resource's session cap and reserve must be explicit, finite whole numbers. Zero caps allow no use.
- List only permitted candidates. Confirm known cost and cooldown manually, and assign each a priority from 1 to 10 (10 highest).
- All inventory counts are *current observed quantities*, not original quantities. History counts against session budgets, not against current inventory a second time.
- Enter a complete history of actual, manually confirmed uses for the session, with unique receipt IDs. Invalid, duplicate or future-round records invalidate the calculation. When a use is confirmed and recorded, the same plan is not recommended again in that round. The calculator does not record use by evaluating a recommendation.
- Sticker Stacker needs the exact approved sticker, confirmation it is not protected, the confirmed ticket cost (zero is supported), and approval for any positive ticket spending. Unknown or additional/stale costs prevent the recommendation. There is no discard/delete feature.
- Output is a single best candidate by priority, independently affordable alternatives, and explanations of any excluded options. **Alternatives must not be added together.** After manually spending a resource, update the current quantities, history, and readiness before another review. The advisor does not mutate history, start an action, or maintain any background state.
- No persistence is provided. Save your data separately if needed and reuse the correct session ID and complete history. The advisor cannot detect fabricated, incomplete, or outdated manually entered data. It cannot confirm what happens in the actual game.

## Input schema

See the synthetic `example` in support.js or use **Загрузить пример** in the UI.

- Top level: sessionId, phase, round, roundComplete, paused.
- support: enabled, minimumRound, sessionLimit, perRoundLimit, categories, resources, history and plans.
- categories keyed by material/booster/stacker with enabled, minimumRound and sessionLimit.
- resources keyed by user-defined resource ID with quantity, reserve and sessionLimit.
- history: confirmed, sessionId and entries; each entry has receiptId, round, planId, category and costs (map of resource IDs to positive quantities).
- plans: id, label, category, allowed, priority, minimumRound, sessionLimit, costConfirmed, cooldownReady and costs. Stacker plans additionally require a nested stacker object with stickerResourceId, stickerApproved, stickerProtected, ticketResourceId, ticketCost, ticketCostConfirmed and ticketSpendApproved (when paying tickets).

The API is a pure JavaScript function, `RBCSupport.evaluate(input)`, available as a browser global or via CommonJS. It returns status, reason, recommendations, alternatives, blocked, and when available the remaining session/round uses. Invalid and disabled snapshots yield empty recommendations.

## Verification

Run `node offline/rbc/support.test.js` from the repository root. Tests use synthetic data only: explicit intermission, pause and missing-fields rejection, opt-ins and minimum rounds, resource reserves and aggregate budgets, ledger integrity, duplicate use prevention, stacker exclusions, deterministic priority and non-mutation. Browser export and basic DOM event wiring are exercised in a local Node VM, not a physical browser or game session.

Русское резюме: советник только объясняет, что допустимо рассмотреть между раундами с учётом введённых лимитов и подтверждённых действий. Не расходует вещи и не взаимодействует с Roblox. Результаты реальной игры он проверить не может.
