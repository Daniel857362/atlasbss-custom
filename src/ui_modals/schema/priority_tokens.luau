const UI = require("@s/ui_schema/builder")
const DupedTokens = require("@s/utils/constants/priority/duped")
const Tokens = require("@s/utils/constants/priority/tokens")
const Levels = require("@s/utils/token_levels")

const names: { string } = {}
const default: { [string]: boolean? } = {}
const controls = {
	UI.Slider("Sticker", Levels.key("Sticker"), 1, 10, Levels.default("Sticker")),
	UI.Slider("Token Link", Levels.key("Token Link"), 1, 10, Levels.default("Token Link")),
}

for _, list in { DupedTokens, Tokens.Ability, Tokens.Loot, Tokens.Treats } do
	for _, token in list do
		table.insert(names, token.Name)
		table.insert(controls, UI.Slider(token.Name, Levels.key(token.Name), 1, 10, Levels.default(token.Name)))

		if token.Default then
			default[token.Name] = true
		end
	end
end

table.insert(controls, UI.Dropdown("Priority Tokens", "priority_tokens", names, default, { Multiple = true }))
return UI.Tab("Priority Tokens", "", { UI.Folder("Priority Tokens", controls) })
