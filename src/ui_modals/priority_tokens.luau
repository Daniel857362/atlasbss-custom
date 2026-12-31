const Types = require("@s/types")
const Config = require("@s/core/config")
const Levels = require("@s/utils/token_levels")
const Preferences = require("@s/utils/token_preference_editor")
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

-- Explicit draft edits only: never write the legacy selection map or numeric keys.
local function set_draft_enabled(name, enabled)
	Config.Set(Preferences.key(name), Preferences.get(Config.State, name))
	Config.Set(Preferences.enabledKey(name), if enabled then Preferences.Enabled else Preferences.Disabled)
end

const function create_buttons(parent: Instance, lists: typeof(folders[1].Lists), commit, draft: boolean, live)
	const row = Instance.new("Frame")
	row.BackgroundTransparency = 1
	row.Size = UDim2.new(1, 0, 0, 20)
	Utils.AddListLayout(row, 4).FillDirection = Enum.FillDirection.Horizontal
	row.Parent = parent
	const function add(title: string, mode: string)
		CreateButton(row, title).Activated:Connect(function()
			if not live() then return end
			if draft then
				for _, list in lists do
					for _, token in list do
						local name = token.Name
						if mode == "reset" then
							Config.Set(Preferences.key(name), Preferences.default(name))
							Config.Set(Preferences.enabledKey(name), if token.Default then Preferences.Enabled else Preferences.Disabled)
						else
							set_draft_enabled(name, mode == "enable")
						end
					end
				end
				return
			end
			const updated = table.clone(Config.State.priority_tokens)
			for _, list in lists do
				for _, token in list do
					local name = token.Name
					if mode == "reset" then
						Config.Set(Levels.liveKey(name), Levels.default(name)*10)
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

local function open(library: Types.UI, draft: boolean)
	const modal = CreateModal(
		library.Screen,
		library.Main,
		if draft then "Priority Tokens: manual draft" else "Priority Tokens",
		Vector2.new(340, 230)
	)
	local instance = modal.Instance
	modal_instance = instance
	const function live() return modal_instance == instance end
	const box = modal.Box
	const search = box.TextBox
	local mode = CreateButton(box, if draft then "Back to active 0–100 priorities" else "Manual 1–100 draft")
	mode.Activated:Connect(function()
		if not live() then return end
		modal_instance = nil
		instance:Destroy()
		open(library, not draft)
	end)
	if draft then
		local note = CreateLabel(box, "Manual draft only. Game priorities & selection unchanged.")
		note.TextWrapped = true
		note.Size = UDim2.new(1, -8, 0, 32)
		CreateLabel(box, "0 = draft off | 1 = low | 100 = highest")
		CreateLabel(box, "Unset draft: old x10; old off becomes 1")
	else
		CreateLabel(box, "0 = off | 1 = low | 100 = highest")
	end

	const rows: { [GuiObject]: string } = {}
	const updates: { [string]: () -> () } = {}
	const cleanup = {}
	const names = {}
	for _, data in folders do for _, list in data.Lists do for _, token in list do table.insert(names,token.Name) end end end

	local actions
	if not draft then
		actions = MultiActions(box,"priority_tokens",function() return names end,
			function() return Config.State.priority_tokens end,
			function(value) Config.Set("priority_tokens",value) end,false)
	end

	const function add_level(parent: Instance, name: string, icon: string?, special: boolean?)
		const key = if draft then Preferences.key(name) else Levels.liveKey(name)
		const view_id = key .. "_view"
		const function display()
			return if draft then Preferences.display(Config.State, name) else Levels.current(Config.State, name)
		end
		const slider = CreateSlider(parent, name, view_id, if draft and special then 1 else 0, 100,
			display(), function(_id, value)
				if not live() then return end
				if draft then
					if not Preferences.isInput(value, special) then return end
					if value > 0 then Config.Set(key, value) end
					if not special then set_draft_enabled(name, value > 0) end
					return
				end

				if not Preferences.isInput(value, false) then return end
 if special or value > 0 then Config.Set(key, value) end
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
			if not live() then return end
			local update = Config.GetUpdateEvent(view_id)
			if update then update(display()) end
		end
		rows[slider] = string.lower(name)
		updates[name] = render
		table.insert(cleanup, Config.Subscribe(key, render))
 if not draft then table.insert(cleanup,Config.Subscribe(Levels.key(name),render)) end
		if draft then
			table.insert(cleanup, Config.Subscribe(Preferences.legacyKey(name), render))
			if not special then table.insert(cleanup, Config.Subscribe(Preferences.enabledKey(name), render)) end
		end
	end

	const special = CreateFolder(nil, "Special Loot", box, nil, { Enabled = true })
	special.Instance.BackgroundColor3 = Utils.ModalTabsBackColor
	add_level(special.Box, "Sticker", nil, true)
	add_level(special.Box, "Token Link", "1629547638", true)
	for _, data in folders do
		const folder = CreateFolder(nil, data.Title, box, nil, { Enabled = true })
		folder.Instance.BackgroundColor3 = Utils.ModalTabsBackColor
		create_buttons(folder.Box, data.Lists, if actions then actions.Commit else nil, draft, live)
		for _, list in data.Lists do
			for _, token in list do
				add_level(folder.Box, token.Name, if data.Icons then token.Icon else nil)
			end
		end
	end
	search:GetPropertyChangedSignal("Text"):Connect(function()
		if not live() then return end
		local text = string.lower(search.Text)
		for row, name in rows do
			ShowIf.SetVisible(row, string.find(name, text, 1, true) ~= nil, false)
		end
	end)
	table.insert(cleanup, Config.Subscribe("priority_tokens", function()
		if not live() then return end
		if actions then actions.External() end
		for _, render in updates do render() end
	end))
	instance.Destroying:Once(function()
		if modal_instance == instance then modal_instance = nil end
		for _, stop in cleanup do stop() end
	end)
end

return function(library: Types.UI)
	if modal_instance then
		local previous = modal_instance
		modal_instance = nil
		previous:Destroy()
		return
	end
	open(library, false)
end