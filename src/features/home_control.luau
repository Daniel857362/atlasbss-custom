local Config = require("@s/core/config")
local S = Config.State
local State = require("@s/state")
local Tasks = require("@s/core/tasks")
local Field = require("@s/movement/field")
local Watch = require("@s/features/field_check")
local Items = require("@s/listeners/state").Items
local paused = require("@s/features/manual_pause")
local frozen = require("@s/remotes").IsPlayerFrozen

return function(startFarm)
	local update = Config.GetUpdateEvent("field_check_status")
	local function status(msg)
		if update then
			update("Field Check: " .. msg)
		end
	end
	local function schedule()
		Tasks.Cancel("field_check")
		Watch.reset()
		if S.stop_everything then
			status("Stopped")
			return
		end
		if not S.field_check then
			status("Off")
			return
		end
		status("Waiting")
		Tasks.Add("field_check", function()
			while State.Active do
				task.wait(math.clamp(tonumber(S.field_check_seconds) or 10, 2, 30))
				if S.stop_everything or not S.field_check or not State.Active then
					break
				end
				local root = State.Root
				if not root or paused() or not S.autofarm or not State.Humanoid or State.Humanoid.Health <= 0 then
					Watch.reset()
					status("Paused")
				elseif not Field.FieldNames[S.field] then
					Watch.reset()
					status("Field unavailable")
				else
					if not Tasks.Get("farm") then
						State.Task1, State.Task2, State.Status = nil, nil, nil
						startFarm()
					end
					local actual = Field.Find(root.Position)
					status(Watch.check(S, State, actual, frozen()))
				end
			end
		end)
	end
	local function sync()
		if S.stop_everything then
			State.Context.Cancelled = true
			State.Context.Cancelled2 = true
			Tasks.Cancel("farm")
			Tasks.Cancel("rejoin")
			State.Task1, State.Task2, State.Status = nil, nil, nil
			State.RoboDialogUntil = nil
			Items.PuffshroomLooting, Items.SproutLooting = nil, nil
			if State.Humanoid then
				State.Humanoid:Move(Vector3.zero, false)
			end
		elseif State.Active and not Tasks.Get("farm") then
			startFarm()
		end
		schedule()
	end
	Config.Subscribe("stop_everything", sync)
	for _, key in { "field_check", "field_check_seconds", "field", "autofarm" } do
		Config.Subscribe(key, schedule)
	end
	sync()
end
