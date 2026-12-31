local Manager = require("@s/core/manager")
local Config = require("@s/core/config")
local State = require("@s/state")
local Items = require("@s/listeners/state").Items
local Field = require("@s/movement/field")
local Remotes = require("@s/remotes")
local nextCheck = 0
local ready = false
Manager.Add("stump_snail", function(context)
	if not Config.State.snail or not Field.FieldNames["Stump Field"] then
		return true
	end
	if os.clock() >= nextCheck then
		nextCheck = os.clock() + 4
		ready = Remotes.IsMobReady("StumpSnail")
	end
	if not Items.StumpSnail and not ready then
		return true
	end
	Field.Set("Stump Field", true, true)
	context.SkipConvert = true
	State.Console.Status(true, "Training Stump Snail")
	return "farm"
end)
local function refresh()
	nextCheck = 0
	Manager.Cancel("stump_snail", Config.State.snail, State.Task1, "Cancelled", true)
end
Config.Subscribe("snail", refresh)
refresh()
return nil
