const Config = require("@s/core/config")
const Priorities = require("@s/features/rbc_bee_priorities")
const CreateModal = require("@s/library/elements/modal")
const CreateLabel = require("@s/library/elements/label")
const CreateButton = require("@s/library/elements/button")
const CreateSlider = require("@s/library/elements/slider")
const ShowIf = require("@s/library/show_if")
local instance
return function(library)
	if instance then
		instance:Destroy()
		return
	end
	const modal = CreateModal(library.Screen, library.Main, "RBC Bee Priorities", Vector2.new(340, 230))
	instance = modal.Instance
	const box = modal.Box
	const search = box.TextBox
	const heading = CreateLabel(box, "")
	CreateLabel(box, "20 = highest | 0 = last resort")
	CreateLabel(box, "Equal priority: higher bee level first")
	const reset = CreateButton(box, "Reset Preset")
	const cleanup = {}
	const rows = {}
	local function color()
		return Priorities.color(Config.State.rbc_preset)
	end
	local function renderHeading()
		heading.Text = "Editing " .. color() .. " preset"
	end
	for _, name in Priorities.Names do
		const view = "rbc_bee_priority_view_" .. string.lower(name)
		const slider = CreateSlider(
			box,
			name .. " Bee",
			view,
			Priorities.Min,
			Priorities.Max,
			Priorities.priority(Config.State, color(), name),
			function(_, value)
				Config.Set(Priorities.key(color(), name), value)
			end,
			{ Step = 1, Scale = true, Release = true }
		)
		rows[slider] = string.lower(name)
		const function render()
			const update = Config.GetUpdateEvent(view)
			if update then
				update(Priorities.priority(Config.State, color(), name))
			end
		end
		table.insert(cleanup, Config.Subscribe("rbc_preset", render))
		for _, preset in Priorities.Colors do
			table.insert(
				cleanup,
				Config.Subscribe(Priorities.key(preset, name), function()
					if color() == preset then
						render()
					end
				end)
			)
		end
	end
	renderHeading()
	table.insert(cleanup, Config.Subscribe("rbc_preset", renderHeading))
	reset.Activated:Connect(function()
		const preset = color()
		for _, name in Priorities.Names do
			Config.Set(Priorities.key(preset, name), Priorities.default(preset, name))
		end
	end)
	search:GetPropertyChangedSignal("Text"):Connect(function()
		const query = string.lower(search.Text)
		for row, name in rows do
			ShowIf.SetVisible(row, string.find(name, query, 1, true) ~= nil, false)
		end
	end)
	modal.Instance.Destroying:Once(function()
		instance = nil
		for _, stop in cleanup do
			stop()
		end
	end)
end
