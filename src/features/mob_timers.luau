local Core = require("@s/features/mob_timer_core")
local R = require("@s/remotes")
local Items = require("@s/listeners/state").Items
local Field = require("@s/movement/field")
local available = require("@s/features/field_available")
local State = require("@s/state")

local records = {}
local nextRefresh = -math.huge
local visits = Core.NewVisits(45, 180)

local function labelFor(spawner)
	local attachment = spawner:FindFirstChild("TimerAttachment") or spawner:FindFirstChild("Attachment")
	local gui = attachment and attachment:FindFirstChild("TimerGui")
	local label = gui and gui:FindFirstChild("TimerLabel")
	return if label and label:IsA("TextLabel") then label else nil
end

local function Refresh()
	local clock = os.clock()
	if clock < nextRefresh then
		return records
	end
	nextRefresh = clock + 1

	local clockOK, now = pcall(workspace.GetServerTimeNow, workspace)
	local ok, cache = pcall(R.Cache)
	local times = if ok and type(cache) == "table" and type(cache.MonsterTimes) == "table" then cache.MonsterTimes else nil
	local folder = workspace:FindFirstChild("MonsterSpawners")
	local observations = {}

	if clockOK and folder then
		for _, spawner in folder:GetChildren() do
			local id = spawner.Name
			if Core.Spawners[id] then
				local obs = observations[id]
				if obs then
					obs.count += 1
				else
					observations[id] = { count = 1, spawner = spawner }
				end
			end
		end
		for id, obs in observations do
			if obs.count == 1 then
				local success, cooldown = pcall(R.GetSpawnerCooldown, id)
				obs.cooldown = if success then cooldown else nil
				obs.cacheAvailable = times ~= nil
				obs.cacheKill = if times then times[id] else nil
				obs.eventKill = Items.KillTime[id]
				local label = labelFor(obs.spawner)
				if label then
					obs.labelVisible = label.Visible
					obs.labelText = label.Text
				end
			end
		end
	end

	return Core.Update(records, observations, if clockOK then now else nil)
end

local function Choose(owner, wanted)
	local preferred = State.Root and Field.Find(State.Root.Position)
	return visits.Choose(owner, wanted, Refresh(), os.clock(), preferred, available, State.Character)
end

return {
	Refresh = Refresh,
	Choose = Choose,
	Clear = visits.Clear,
	Settings = Core.Settings,
}
