const UI = require("@s/ui_schema/builder")
const Priorities = require("@s/features/rbc_bee_priorities")
const folders = {}
for _, color in Priorities.Colors do
	const controls = {}
	for _, name in Priorities.Names do
		table.insert(
			controls,
			UI.Slider(
				name .. " Bee",
				Priorities.key(color, name),
				Priorities.Min,
				Priorities.Max,
				Priorities.default(color, name),
				{ Step = 1 }
			)
		)
	end
	table.insert(folders, UI.Folder(color, controls))
end
return UI.Tab("RBC Bee Priorities", "", folders)
