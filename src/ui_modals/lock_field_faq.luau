const Types = require("@s/types")
const CreateModal = require("@s/library/elements/modal")

const sections = {
	{
		"What does Lock Farm Field do?",
		"Locks routine farming to your selected field. It does NOT force your character to stay there at all times.",
	},
	{
		"Blocked routine redirects",
		"• Follow Player\n• Field Boost field selection\n• Farm Winds\n• Farm Guiding Star\n• Farm in Planter Field",
	},
	{
		"Still enabled (if configured)",
		"• Hive honey and balloon conversion, instant converters\n• Quests, bosses, normal mobs and Windy loot\n• Planting and harvesting planters\n• Booster/toy visits and other priority tasks",
	},
	{
		"Does changing the switch interrupt conversion?",
		"Changing Lock Farm Field can cancel the current routine farming task, including a conversion in progress. Leaving it enabled does not disable conversion. The next eligible farming pass can resume it.",
	},
	{
		"When does farming return?",
		"When priority tasks finish, ordinary farming returns to your selected field. Combat and other priority tasks can still temporarily leave it.",
	},
}

local active: Frame?

const function add(box: ScrollingFrame, content: string, heading: boolean, order: number)
	const row = Instance.new("TextLabel")
	row.Name = if heading then "FAQHeading" else "FAQAnswer"
	row.LayoutOrder = order
	row.AutomaticSize = Enum.AutomaticSize.Y
	row.BackgroundTransparency = 1
	row.Font = if heading then Enum.Font.GothamBold else Enum.Font.GothamMedium
	row.TextColor3 = Color3.new(1, 1, 1)
	row.TextSize = if heading then 14 else 13
	row.TextXAlignment = Enum.TextXAlignment.Left
	row.TextYAlignment = Enum.TextYAlignment.Top
	row.TextWrapped = true
	row.Text = content
	row.Size = UDim2.new(1, -6, 0, if heading then 22 else 17)
	row.Parent = box
end

return function(library: Types.UI)
	if active then
		active:Destroy()
		return
	end

	const modal = CreateModal(library.Screen, library.Main, "Lock Field FAQ")
	const instance = modal.Instance
	active = instance
	instance.Destroying:Once(function()
		if active == instance then
			active = nil
		end
	end)
	const box = modal.Box
	box.TextBox:Destroy()

	for index, section in sections do
		add(box, section[1], true, index * 2 - 1)
		add(box, section[2], false, index * 2)
	end
end
