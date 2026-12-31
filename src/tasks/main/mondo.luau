const Manager = require("@s/core/manager")
const Config = require("@s/core/config")
const StateConfig = Config.State

const State = require("@s/state")
const Context = State.Context

const Services = require("@s/services")
const RunService = Services.RunService
const Player = Services.LocalPlayer

const Items = require("@s/listeners/state").Items
const Field = require("@s/movement/field")
const Farm = require("@s/tasks").Farm

const FIELD = "Mountain Top Field"
const DESPAWN_SECONDS = 15 * 60
const MIN_BEES = 25
const MAX_DEATHS = 3

local seen: Model?
local seen_at = 0
local deaths = 0

--Mondo leaves after 15 minutes; "mondo_time" is how many minutes are left when we go
const function due(mondo: Model): boolean
	if seen ~= mondo then
		seen = mondo
		seen_at = os.clock()
		deaths = 0
	end
	return DESPAWN_SECONDS - (os.clock() - seen_at) <= StateConfig.mondo_time * 60
end

Manager.Add("mondo", function(context)
	const mondo = Items.Mondo
	if not StateConfig.mondo then
		return true
	end
	if
		not mondo
		and StateConfig.mondo_prep
		and State.Bees >= MIN_BEES
		and workspace:GetServerTimeNow() % 3600 >= 3600 - StateConfig.mondo_prep_time
	then
		Field.Set(FIELD, true)
		context.SkipConvert = true
		return "farm"
	end
	if not mondo or not mondo.Parent or (State.Bees or 0) < MIN_BEES or not due(mondo) or deaths >= MAX_DEATHS then
		return true
	end

	const console = assert(State.Console)
	console.Status(nil, "Killing Mondo Chick")
	Field.Set(FIELD, true)

	while StateConfig.mondo and mondo.Parent and RunService.Heartbeat:Wait() do
		if State.Humanoid.Health == 0 then
			deaths += 1
			console.Warn(
				if deaths < MAX_DEATHS then "Died to Mondo Chick" else "Died to Mondo Chick too often, leaving it alone"
			)
			Player.CharacterAdded:Wait()
			task.wait(1)
			return false
		end

		Farm({ SkipConvert = true })
		if Context.Cancelled then
			return false
		end
	end

	--it also disappears when nobody kills it in time
	const killed = not mondo.Parent and StateConfig.mondo and os.clock() - seen_at < DESPAWN_SECONDS - 5
	if killed then
		console.Log("Mondo Chick is dead")
		if StateConfig.mondo_loot then
			local deadline = os.clock() + 40
			while os.clock() < deadline and StateConfig.mondo and not Context.Cancelled do
				Farm({ SkipConvert = true, SkipFlower = true, LootOnly = true })
				task.wait(0.1)
			end
		end
	end
	return false
end)

const function refresh()
	Manager.Cancel("mondo", StateConfig.mondo, State.Task1, "Cancelled", true)
end

refresh()
Config.OnChange("mondo", refresh)

return nil
