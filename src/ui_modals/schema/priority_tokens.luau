const UI = require("@s/ui_schema/builder")
const DupedTokens = require("@s/utils/constants/priority/duped")
const Tokens = require("@s/utils/constants/priority/tokens")
const Legacy = require("@s/utils/token_levels")
const Preferences = require("@s/utils/token_preference_editor")

const names: { string } = {}
const default: { [string]: boolean? } = {}
const controls = {}

-- Retain all original values because existing profiles and the legacy engine
-- still use them. A separate editor key uses 0 as the uninitialized sentinel.
const function add_level(name: string)
 table.insert(controls, UI.Slider(name .. " (active)", Legacy.liveKey(name), -1, 100, -1))
	table.insert(controls, UI.Slider(name, Legacy.key(name), 1, 10, Legacy.default(name)))
	table.insert(
		controls,
		UI.Slider(name .. " (manual preference)", Preferences.key(name), Preferences.Unset, Preferences.Max, Preferences.Unset)
	)
	if not Preferences.isSpecial(name) then
		table.insert(
			controls,
			UI.Slider(name .. " (manual draft selection)", Preferences.enabledKey(name), Preferences.Inherit, Preferences.Disabled, Preferences.Inherit)
		)
	end
end

add_level("Sticker")
add_level("Token Link")

for _, list in { DupedTokens, Tokens.Ability, Tokens.Loot, Tokens.Treats } do
	for _, token in list do
		table.insert(names, token.Name)
		add_level(token.Name)
		if token.Default then
			default[token.Name] = true
		end
	end
end

table.insert(controls, UI.Dropdown("Priority Tokens", "priority_tokens", names, default, { Multiple = true }))
return UI.Tab("Priority Tokens", "", { UI.Folder("Priority Tokens", controls) })