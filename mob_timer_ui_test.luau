local fs = require("@lune/fs")
local luau = require("@lune/luau")
local M = luau.load(fs.readFile("src/features/mob_timer_labels.luau"))()
local count = 0
local function check(ok, label)
	assert(ok, label)
	count += 1
	print("PASS " .. label)
end
local allowed = function(field)
	return field ~= "Locked"
end
local format = tostring
local records = {
	a = { mob = "Ladybug", field = "Rose", status = "cooldown", remaining = 34 },
	b = { mob = "Ladybug", field = "Clover", status = "cooldown", remaining = 12 },
	c = { mob = "Ladybug", field = "Locked", status = "ready", remaining = 0 },
	d = { mob = "Rhino Beetle", field = "Rose", status = "ready", remaining = 0 },
}
check(M.Text(records, "Ladybug", allowed, format) == "12", "minimum across eligible independent timers")
check(M.Text(records, "Rhino Beetle", allowed, format) == "Ready", "ready category")
check(M.Text(records, "Scorpion", allowed, format) == "Unavailable", "unknown category no false zero")
records.b.status = "unknown"
check(M.Text(records, "Ladybug", allowed, format) == "Known min 34", "partial timer explicitly labelled")
records.a.status = "ready"
records.a.remaining = 0
check(M.Text(records, "Ladybug", allowed, format) == "Ready", "confirmed ready beats unknown")
records.a.status = "cooldown"
records.a.remaining = 0
check(M.Text(records, "Ladybug", allowed, format) == "Unavailable", "invalid zero not ready")
local callbacks, updates = {}, {}
local deps = {
	["@s/core/config"] = {
		GetUpdateEvent = function(id)
			return function(value)
				updates[id] = value
			end
		end,
	},
	["@s/core/tasks"] = {
		Add = function(name, fn)
			callbacks[name] = fn
		end,
	},
	["@s/features/mob_timers"] = {
		Refresh = function()
			return records
		end,
	},
	["@s/features/mob_timer_labels"] = M,
	["@s/features/mob_timer_core"] = require("./src/features/mob_timer_core"),
	["@s/features/field_available"] = allowed,
	["@s/utils/format"] = { FormatTime = format },
}
local world = {
	FindFirstChild = function()
		return nil
	end,
}
luau.load("local require,workspace,task=...\n" .. fs.readFile("src/startup/3.combat.luau"))(
	function(k)
		return assert(deps[k], k)
	end,
	world,
	{
		wait = function()
			error("end fixture tick")
		end,
	}
)
pcall(callbacks.boss_timers)
check(updates.timer_mob_ladybug == "Ladybug next: Unavailable", "actual startup update ladybug")
check(updates.timer_mob_beetle == "Rhino Beetle next: Ready", "actual startup update beetle")
check(updates.timer_crab == "Coconut Crab: Unavailable", "boss timer remains independent")
check(
	updates.timer_mob_spider and updates.timer_mob_mantis and updates.timer_mob_scorpion and updates.timer_mob_werewolf,
	"all six labels updated"
)
local schema = fs.readFile("src/ui_schema/3.combat.luau")
for _, entry in M.Categories do
	check(schema:find('"timer_mob_' .. entry[2] .. '"', 1, true) ~= nil, "UI label exists: " .. entry[1])
end
print("Auto Kill UI checks:", count)
