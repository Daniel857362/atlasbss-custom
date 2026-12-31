# Priority Tokens

Farming → Tokens → Priority Tokens controls the active 0–100 scale. The step is one. Zero turns off priority, though ordinary collection and task requests can still collect items. Sticker and Token Link default to 100 and can be set to zero. Ordinary enabled rows default to 50. Task requests rank above 100. Adaptive RBC and special loot rules still apply.

Old enabled scores 1–10 map to 10–100. Disabled rows stay disabled. New priority_token_score_* values use -1 internally for inheritance. Explicit 7 stays 7 on reload. The priority_tokens selection map retains the last positive score when an ordinary row is disabled.

Manual 1–100 draft is a separate preview. Unset draft scores follow the active display with a minimum of 1. Editing a draft never changes the active scores. Use Back to active 0–100 priorities to edit the live settings.

Run lune run token_level_ui_test and lune run token_priority_test to verify the UI, persistence and token selection.
