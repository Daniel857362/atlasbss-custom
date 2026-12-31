# Manual token preference scale 1–100 / Черновик приоритетов

Source-only change. The existing Priority Tokens editor and its actual **1–10** settings remain available, including the original category enable/disable, Reset All/Undo and zero-as-off behavior. The new **Manual 1–100 draft** button opens a separate preference mode with a Back button. The draft is explicitly labelled as a planning/configuration aid; it does not change automatic token collection or actual gameplay ordering.

- Ordinary draft values: 1–100, default 50. 0 in the draft UI disables only the draft preference and preserves its last numeric value.
- Sticker and Token Link: 1–100, default 100. They cannot be switched off in the draft.
- The draft category buttons update only draft properties; Reset explicitly saves the new logical default and draft selection. Legacy numeric preferences and the original boolean selection map remain unchanged.
- The historical 1–10 internal reserved rank remains 11. The separate preference scale reserves 101 above the user maximum conceptually, without a gameplay consumer.

## Migration and profiles

Legacy values remain under `priority_token_level_*`. New, independent preference values use `priority_token_preference_v2_*`. Each is registered in the existing modal config schema with **stored default/sentinel 0** = inherit. A missing/unset v2 numeric value is projected from the **old displayed value**, without a write: old 7 becomes draft 70, and old displayed 0 becomes draft 1 even if the hidden retained old number was 5 or 8. This does not enable the token in the actual game or replace the old hidden number. A committed v2 value of 7 remains **7**, regardless of the old value. No version is inferred from numeric magnitude.

Ordinary selections use separate `priority_token_preference_v2_enabled_*` entries: 0 = unset (draft starts enabled, including a previously unchecked old row), 1 = draft explicitly enabled, 2 = draft explicitly disabled. Existing explicit draft-disabled rows stay at 0, and explicit v2 values are not multiplied again. Special Sticker and Link have no separate enable flag. Draft editing never writes `priority_tokens` or `priority_token_level_*`. Turning a draft off preserves its last positive value. An explicit reset writes draft 50 (or manually selected 100 for special items), not sentinel 0, so export cannot mistake the reset for an omitted default and revive an old value.

The actual config schema registers all 65 original numerical keys, all 65 v2 numerical keys, 63 draft-selection keys and the original selection map. Config export/import and LoadConfig operate on those registered values; merely opening the mode does not rewrite a profile. Different profiles retain their own explicit preferences. An old application may ignore and lose unfamiliar v2 keys if it resaves the same profile; keep an exported copy when downgrading. Generated runtime/type artifacts are not rebuilt in this source-only change.

## Verification

With Lune 0.11.2:
- `lune run token_level_ui_test.luau`: **1033 assertions passed**. Exercises the original editor, the separate draft view, slider limits, stale callbacks, unique schema keys, independent draft flags, read-only projection of old positive values and all 63 ordinary old-zero rows (including hidden retained values), explicit draft-off preservation, explicit new 7, explicit 50 after reset, actual mocked Config.Export/ImportJSON/LoadConfig, and switching between profiles. Mock GUI and file data are synthetic, no actual player state/files.
- `lune run multiselect_test.luau`: **158 assertions passed** (existing common reset/undo regression).
- `git diff --check`: passed.

No movement, token scanner, scheduler, task/rank consumer or legacy token-level module edited. No actual Roblox/injected-client session, real account action, generated loader or publication. The existing loader has not changed; 1–100 remains a separate source-level manual editor rather than implemented gameplay ordering.
