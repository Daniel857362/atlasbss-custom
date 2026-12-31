const Config = require("@s/core/config")
const Tasks = require("@s/core/tasks")
local MobTimers = require("@s/features/mob_timers")
local MobLabels = require("@s/features/mob_timer_labels")
local available = require("@s/features/field_available")
local format = require("@s/utils/format").FormatTime

const bosses = {
	{ "Commando Chick", "Commando Chick", "timer_commando" },
	{ "Coconut Crab", "CoconutCrab", "timer_crab" },
	{ "Tunnel Bear", "TunnelBear", "timer_tunnel" },
	{ "King Beetle", "King Beetle Cave", "timer_beetle" },
	{ "Stump Snail", "StumpSnail", "timer_snail" },
}

-- MonsterTimers hides TimerLabel when the cooldown expires. Read its text
-- directly so the display follows the game's cooldown modifiers and formatting.
const function status(spawners: Instance?, name: string): string
	const spawner = spawners and spawners:FindFirstChild(name)
	const attachment = spawner and (spawner:FindFirstChild("TimerAttachment") or spawner:FindFirstChild("Attachment"))
	const gui = attachment and attachment:FindFirstChild("TimerGui")
	const label = gui and gui:FindFirstChild("TimerLabel")
	if not label or not label:IsA("TextLabel") then
		return "Unavailable"
	end
	if not label.Visible then
		return "Ready ✅"
	end
	const text = string.gsub(label.Text, "^[^:0-9]+:%s*", "")
	return if text ~= "" then text else "Unavailable"
end

Tasks.Add("boss_timers", function()
	while true do
		const spawners = workspace:FindFirstChild("MonsterSpawners")
		for _, boss in bosses do
			const update = Config.GetUpdateEvent(boss[3])
			if update then
				update(`{boss[1]}: {status(spawners, boss[2])}`)
			end
		end
		local ok, records = pcall(MobTimers.Refresh)
		if not ok or type(records) ~= "table" then
			records = {}
		end
		for _, category in MobLabels.Categories do
			local update = Config.GetUpdateEvent("timer_mob_" .. category[2])
			if update then
				update(category[1] .. " next: " .. MobLabels.Text(records, category[1], available, format))
			end
		end
		task.wait(1)
	end
end)

return true
