local Manager = require("@s/core/manager")
local Config = require("@s/core/config")
local State = require("@s/state")
local Items = require("@s/listeners/state").Items
local Field = require("@s/movement/field")
local Remotes = require("@s/remotes")
local nextCheck = 0
local ready = false
local arrived, retryAt = nil, 0
Manager.Add("stump_snail", function(context)
	if not Config.State.snail or not Field.FieldNames["Stump Field"] then
		return true
	end
	if os.clock() >= nextCheck then
		nextCheck = os.clock() + 4
		ready = Remotes.IsMobReady("StumpSnail")
	end
	local model = Items.StumpSnail
	local hp = model and model:FindFirstChildOfClass("Humanoid")
	local now = os.clock()
	if model and model.Parent and (not hp or hp.Health > 0) then
		arrived, retryAt = nil, 0
	elseif not ready or now < retryAt then
		arrived = nil
		return true
	elseif Field.Find(State.Root.Position) == "Stump Field" then
		arrived = arrived or now
		if now - arrived >= 10 then
			arrived, retryAt = nil, now + 300
			return true
		end
	else
		arrived = nil
	end
	Field.Set("Stump Field", true, true)
	context.SkipConvert = true
	State.Console.Status(true, "Training Stump Snail")
	return "farm"
end)
local function refresh()
	nextCheck = 0
	arrived, retryAt = nil, 0
	Manager.Cancel("stump_snail", Config.State.snail, State.Task1, "Cancelled", true)
end
Config.Subscribe("snail", refresh)
refresh()
return nil
