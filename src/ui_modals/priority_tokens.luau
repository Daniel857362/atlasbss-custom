const Types = require("@s/types")
const Config = require("@s/core/config")
const Levels = require("@s/utils/token_levels")
const ShowIf = require("@s/library/show_if")
const Utils = require("@s/library/utils")
const CreateButton = require("@s/library/elements/button")
const MultiActions = require("@s/library/elements/multi_actions")
const CreateModal = require("@s/library/elements/modal")
const CreateFolder = require("@s/library/elements/folder")
const CreateSlider = require("@s/library/elements/slider")
const CreateLabel = require("@s/library/elements/label")
const DupedTokens = require("@s/utils/constants/priority/duped")
const Tokens = require("@s/utils/constants/priority/tokens")

const folders = {
	{ Title = "Ability Tokens", Lists = { DupedTokens, Tokens.Ability }, Icons = false },
	{ Title = "Loot", Lists = { Tokens.Loot }, Icons = true },
	{ Title = "Treats", Lists = { Tokens.Treats }, Icons = true },
}
local modal_instance: Frame?

const function create_buttons(parent: Instance, lists: typeof(folders[1].Lists), commit)
	const row = Instance.new("Frame")
	row.BackgroundTransparency = 1
	row.Size = UDim2.new(1, 0, 0, 20)
	Utils.AddListLayout(row, 4).FillDirection = Enum.FillDirection.Horizontal
	row.Parent = parent
	const function add(title: string, mode: string)
		CreateButton(row, title).Activated:Connect(function()
			const updated = table.clone(Config.State.priority_tokens)
			for _, list in lists do
				for _, token in list do
					local name = token.Name
					if mode == "reset" then
						Config.Set(Levels.key(name), Levels.default(name))
						updated[name] = if token.Default then true else nil
					else
						updated[name] = if mode == "enable" then true else nil
					end
				end
			end
			commit(updated)
		end)
	end
	add("Enable All", "enable")
	add("Disable All", "disable")
	add("Reset", "reset")
end

return function(library: Types.UI)
	if modal_instance then
		modal_instance:Destroy()
		modal_instance = nil
		return
	end
	const modal = CreateModal(library.Screen, library.Main, "Priority Tokens", Vector2.new(340, 230))
	modal_instance = modal.Instance
	const box = modal.Box
	const search = box.TextBox
	CreateLabel(box, "0 = off | 1 = low | 10 = highest")
	const rows: { [GuiObject]: string } = {}
	const updates: { [string]: () -> () } = {}
	const cleanup = {}
	const names = {}
	for _, data in folders do for _, list in data.Lists do for _, token in list do table.insert(names,token.Name) end end end
	const actions = MultiActions(box,"priority_tokens",function() return names end,
		function() return Config.State.priority_tokens end,
		function(value) Config.Set("priority_tokens",value) end,false)

	const function add_level(parent: Instance, name: string, icon: string?, special: boolean?)
		const key = Levels.key(name)
		const view_id = key .. "_view"
		const slider = CreateSlider(parent, name, view_id, if special then 1 else 0, 10,
			Levels.display(Config.State, name), function(_id, value)
				if value > 0 then Config.Set(key, value) end
				if not special then
					const updated = table.clone(Config.State.priority_tokens)
					updated[name] = if value > 0 then true else nil
					actions.Commit(updated)
				end
			end, { Step = 1, Scale = true, Release = true })
		if icon then
			const image = Instance.new("ImageLabel")
			image.BackgroundTransparency = 1
			image.Image = `rbxassetid://{icon}`
			image.Position = UDim2.fromOffset(5, 0)
			image.Size = UDim2.fromOffset(20, 20)
			image.Parent = slider
			slider.Title.Position = UDim2.new(0, 22, 0.5, -10)
		end
		const function render()
			local update = Config.GetUpdateEvent(view_id)
			if update then update(Levels.display(Config.State, name)) end
		end
		rows[slider] = string.lower(name)
		updates[name] = render
		table.insert(cleanup, Config.Subscribe(key, render))
	end

	const special = CreateFolder(nil, "Special Loot", box, nil, { Enabled = true })
	special.Instance.BackgroundColor3 = Utils.ModalTabsBackColor
	add_level(special.Box, "Sticker", nil, true)
	add_level(special.Box, "Token Link", "1629547638", true)
	for _, data in folders do
		const folder = CreateFolder(nil, data.Title, box, nil, { Enabled = true })
		folder.Instance.BackgroundColor3 = Utils.ModalTabsBackColor
		create_buttons(folder.Box, data.Lists, actions.Commit)
		for _, list in data.Lists do
			for _, token in list do
				add_level(folder.Box, token.Name, if data.Icons then token.Icon else nil)
			end
		end
	end
	search:GetPropertyChangedSignal("Text"):Connect(function()
		local text = string.lower(search.Text)
		for row, name in rows do
			ShowIf.SetVisible(row, string.find(name, text, 1, true) ~= nil, false)
		end
	end)
	table.insert(cleanup, Config.Subscribe("priority_tokens", function()
		actions.External()
		for _, render in updates do render() end
	end))
	modal.Instance.Destroying:Once(function()
		modal_instance = nil
		for _, stop in cleanup do stop() end
	end)
end