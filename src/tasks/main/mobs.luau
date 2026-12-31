local Manager = require("@s/core/manager")
local Config = require("@s/core/config")
local State = require("@s/state")
local Field = require("@s/movement/field")
local MobTimers = require("@s/features/mob_timers")

local function wantedMobs()
	local wanted = {}
	for mob, setting in MobTimers.Settings do
		if Config.Values[setting] then
			wanted[mob] = true
		end
	end
	return wanted
end

Manager.Add("mobs", function(context)
	local wanted = wantedMobs()
	if not next(wanted) then
		MobTimers.Clear("selected")
		return true
	end
	local target = MobTimers.Choose("selected", wanted)
	if not target then
		return true
	end
	Field.Set(target.field, true, true)
	State.Console.Status(true, "Normal mobs:", target.mob, "in", target.field)
	-- Existing farm scheduler handles ordinary movement, combat and collection.
	-- No kill timestamp is written by a visit or local model disappearance.
	return "farm"
end)

local function refresh()
	local enabled = next(wantedMobs()) ~= nil
	if not enabled then MobTimers.Clear("selected") end
	Manager.Cancel("mobs", enabled, State.Task1, "Cancelled", true)
end

for _, setting in MobTimers.Settings do
	Config.Subscribe(setting, refresh)
end
refresh()
return nil
