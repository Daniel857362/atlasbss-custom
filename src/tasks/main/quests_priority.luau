local Manager = require("@s/core/manager")
local Config = require("@s/core/config")
local S = Config.State
local State = require("@s/state")
local Q = require("@s/features/quests")
local Field = require("@s/movement/field")
local available = require("@s/features/field_available")
local R = require("@s/remotes")
local Services = require("@s/services")
local Toys = require("@s/features/toys")
local Shrine = require("@s/features/wind_shrine")
local MobTimers = require("@s/features/mob_timers")
local matches = {
	["Memory Match"] = "memorymatch_basic",
	["Night Memory Match"] = "memorymatch_night",
	["Mega Memory Match"] = "memorymatch_mega",
	["Extreme Memory Match"] = "memorymatch_extreme",
	["Winter Memory Match"] = "memorymatch_winter",
}
-- Rage quests are field visits, not kills of a particular spawner.
local rageFields = { "Mushroom Field", "Blue Flower Field", "Spider Field", "Rose Field", "Pine Tree Forest" }
local retry = {}
local active, untilTime
local nextCheck = 0
local function use(name, now)
	if now < (retry[name] or 0) then
		return false
	end
	local folder = if name == "Wind Shrine" then workspace.NPCs else workspace.Toys
	local toy = folder:FindFirstChild(name)
	local platform = toy and toy:FindFirstChild("Platform")
	if not platform or not platform:IsA("BasePart") or Toys.GetCooldown(name, toy, R.Cache()) > 0 then
		return false
	end
	retry[name] = now + 90
	Toys.DoToy(name, { Instance = toy, Position = platform.Position })
	return true
end
local function share(now)
	if now < (retry.beans or 0) or not State.Root or (R.Cache().Eggs.JellyBeans or 0) < 1 then
		return
	end
	local f = Field.Find(State.Root.Position)
	if not f then
		return
	end
	for _, p in Services.Players:GetPlayers() do
		local root = p.Character and p.Character:FindFirstChild("HumanoidRootPart")
		if
			p ~= Services.LocalPlayer
			and root
			and (root.Position - State.Root.Position).Magnitude < 35
			and Field.Find(root.Position) == f
		then
			retry.beans = now + 35
			R.Event.PlayerActivesCommand({ Name = "Jelly Beans" })
			return
		end
	end
end
Manager.Add("quests_priority", function(context)
	if not S.quest_enabled then
		MobTimers.Clear("quest")
		return true
	end
	local now = os.clock()
	Q.Refresh()
	local list = Q.State.Priority
	State.QuestBounce = false
	for _, q in list do
		if q.Type == "Bounce" then
			State.QuestBounce = true
		end
	end
	if now >= nextCheck then
		nextCheck = now + 2
		for _, q in list do
			if q.Type == "Share" and S.quest_share_beans then
				share(now)
			elseif q.Type == "Match" and S.quest_memory_match then
				for name, key in matches do
					if S[key] and use(name, now) then
						return false
					end
				end
			elseif
				q.Type == "Donate"
				and S.quest_windshrine
				and q.Item
				and q.Item == Shrine.FindItem()
				and S.windshrine_amount == 1
				and use("Wind Shrine", now)
			then
				return false
			elseif
				q.Type == "Toy"
				and S.quest_toys
				and table.find({
					"Wealth Clock",
					"Blueberry Dispenser",
					"Strawberry Dispenser",
					"Honey Dispenser",
					"Treat Dispenser",
					"Coconut Dispenser",
					"Free Ant Pass Dispenser",
					"Free Robo Pass Dispenser",
					"Free Royal Jelly Dispenser",
				}, q.Toy)
				and use(q.Toy, now)
			then
				return false
			end
		end
	end
	for _, q in list do
		if S.quest_mobs and q.Type == "Mob" and q.MonsterType and MobTimers.Settings[q.MonsterType] then
			local mobTarget = MobTimers.Choose("quest", { [q.MonsterType] = true })
			if mobTarget then
				active = nil
				context.ActiveQuest = q
				context.QuestGoal = "Defeat " .. mobTarget.mob
				Field.Set(mobTarget.field, true, true)
				State.Console.Status(true, "Auto Quest:", mobTarget.mob, "in", mobTarget.field)
				return "farm"
			end
		end
		if q.Type ~= "Rage" then
			continue
		end
		for _, f in rageFields do
			if not available(f) or now < (retry[f] or 0) then
				continue
			end
			if active ~= f then
				active = f
				untilTime = now + 40
			end
			if now >= untilTime then
				retry[f] = now + 180
				active = nil
				continue
			end
			MobTimers.Clear("quest")
			context.ActiveQuest = q
			context.QuestGoal = "Rage tokens"
			Field.Set(f, true, true)
			State.Console.Status(true, "Auto Quest:", "Rage", "in", f)
			return "farm"
		end
	end
	MobTimers.Clear("quest")
	active = nil
	return true
end)
local function refresh()
	MobTimers.Clear("quest")
	State.QuestBounce = false
	active = nil
	Q.Reset()
	Manager.Cancel("quests_priority", S.quest_enabled, State.Task1, "Cancelled", true)
end
Config.Subscribe("quest_enabled", refresh)
refresh()
return nil
