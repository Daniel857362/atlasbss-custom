local fs = require("@lune/fs")
local luau = require("@lune/luau")
local modules = {}
local toyCalls = 0
local folder = {
	FindFirstChild = function(self)
		return self
	end,
	IsA = function()
		return true
	end,
}
local workspace = { NPCs = folder, Toys = folder }
modules["features/toys"] = {
	GetCooldown = function()
		return 0
	end,
	DoToy = function()
		toyCalls += 1
	end,
}
modules["features/wind_shrine"] = {
	FindItem = function()
		return "StarJelly"
	end,
}
local now = 100
local function loadModule(path)
	local code = fs.readFile("src/" .. path .. ".luau")
	return luau.load("local require,os,task,workspace=...\n" .. code)(function(k)
		return modules[k:sub(4)]
	end, {
		clock = function()
			return now
		end,
	}, { wait = function() end }, workspace)
end
local s = {
	quest_claim = { ["Black Bear"] = true },
	quest_enabled = true,
	quest_blackbear = true,
	quest_mobs = true,
	quest_pollen = true,
	quest_rage_tokens = true,
}
local jobs = {}
local noop = function() end
local dialog = { Visible = false }
local state = { Console = { Warn = noop, Status = noop, Error = noop }, Context = {}, Bees = 35 }
local data = { Quests = { Active = { { Name = "Q" } } } }
local goal = { Type = "Collect Pollen", Zone = "Spider Field", Description = "Collect", Amount = 12 }
local phase = "Start"
local progress = 0
local calls = 0
local npc = {
	Name = "Black Bear",
	Model = {
		FindFirstChild = function()
			return {
				IsA = function()
					return true
				end,
			}
		end,
	},
	Events = { { Type = "Single Quest", Quest = "Q" } },
}
local r = {
	Cache = function()
		return data
	end,
	QuestData = { Q = { Name = "Q", NPC = "Black Bear", Tasks = { goal } } },
	QuestProgress = function()
		return { { progress } }
	end,
	NPCData = { ["Black Bear"] = npc },
	GetNextEventPhase = function()
		return 1, phase
	end,
	ResolveOverrideEvent = noop,
	Button = function()
		calls += 1
		dialog.Visible = true
	end,
}
modules["core/config"] = { State = s, OnChange = noop, Subscribe = noop }
modules["core/manager"] = {
	Add = function(k, f)
		jobs[k] = f
	end,
	Cancel = noop,
}
modules.state = state
modules.services = { WaitWhile = noop }
modules.remotes = r
modules.movement = {
	Move = function()
		return true
	end,
}
modules["movement/field"] = {
	FieldNames = { ["Spider Field"] = true },
	Set = function(f)
		state.FieldName = f
	end,
}
modules["features/field_available"] = function()
	return true
end
modules["listeners/state"] = { Items = {} }
modules["features/dialog"] = { Gui = dialog }
for _, k in { "listeners/events/flowers", "listeners/events/puffshrooms", "listeners/hooks/blooms" } do
	modules[k] = noop
end
modules["utils/constants/petal_fields"] = require("./src/utils/constants/petal_fields")
local quests = loadModule("features/quests")
modules["features/quests"] = quests
local mobReady = true
modules["features/mob_timers"] = {
	Settings = { Ladybug = "ladybug" },
	Clear = noop,
	Choose = function(owner, wanted)
		assert(owner == "quest")
		if mobReady and wanted.Ladybug then
			return { mob = "Ladybug", field = "Mushroom Field", spawners = {"MushroomBush"} }
		end
	end,
}
for _, k in { "quests", "quests_priority", "claim_quests" } do
	loadModule("tasks/main/" .. k)
end
assert(jobs.quests({}) == "farm" and state.FieldName == "Spider Field")
now += 1
progress = 1
assert(jobs.quests({}) == true)
print("PASS field selection and completed objective skipped")
progress = 0
for _, t in { { "Defeat Monsters", "Mob" }, { "Collect Tokens", "Rage" } } do
	now += 1
	goal.Type = t[1]
	goal.MonsterType = "Ladybug"
	goal.Tag = "Rage"
	assert(jobs.quests({}) == true and quests.State.Priority[1].Type == t[2] and jobs.quests_priority({}) == "farm")
	print("PASS", t[2])
end
goal.Type = "Defeat Monsters"
mobReady = false
now += 1
assert(jobs.quests_priority({}) == true, "No guessed field visit while normal spawners are unknown/cooling down")
mobReady = true
print("PASS normal-mob quest waits on confirmed ready spawners")
for _, p in { "Start", "Finish", "Finish", "Progress" } do
	now += 4
	phase = p
	dialog.Visible = false
	jobs.claim_quests({})
	print(p, "dialog opened", dialog.Visible, "total", calls)
end
assert(calls == 2)

goal.Description = nil
goal.Type = "Have Total"
goal.Tag = "LobBounces"
s.quest_bounces = true
now += 2
assert(jobs.quests_priority({}) == true and state.QuestBounce)
progress = 1
now += 2
assert(jobs.quests_priority({}) == true and not state.QuestBounce)
now += 64
phase = "Start"
jobs.claim_quests({})
assert(calls == 3)
print("PASS bounce without description and dialog retry")

progress = 0
goal.Type = "Donate To Wind Shrine"
goal.Item = "StarJelly"
s.quest_windshrine = true
s.windshrine_amount = 2
now += 3
assert(jobs.quests_priority({}) and toyCalls == 0)
s.windshrine_amount = 1
now += 3
assert(not jobs.quests_priority({}) and toyCalls == 1)
now += 3
assert(jobs.quests_priority({}) and toyCalls == 1)
goal.Type = "Match Pairs"
s.quest_memory_match = true
s.memorymatch_basic = true
now += 3
assert(not jobs.quests_priority({}) and toyCalls == 2)
print("PASS shrine amount, cooldown and selected Memory Match")

local display = require("./src/features/activity")
s.field = "Pine Tree Forest"
s.autofarm = true
s.quest_petals = true
state.Humanoid = { Health = 100 }
state.Task1 = { Name = "quests" }
goal.Type = "Have Total"
for _, case in
	{
		{ "Cyan", "Stump Field" },
		{ "Blue", "Pine Tree Forest" },
		{ "White", "Dandelion Field" },
		{
			"Any",
			"Pine Tree Forest",
		},
	}
do
	now += 3
	goal.Tag = { "Petals", "Caught", case[1] }
	assert(jobs.quests(state.Context) == "farm" and state.FieldName == case[2])
	local rows = display(s, state, "Stump Field", false)
	assert(
		rows[1] == "Activity: Quest"
			and rows[4] == "Target: " .. case[2]
			and rows[5] == "NPC: Black Bear"
			and rows[7] == "Objective: " .. case[1]:lower() .. " Bloom Petals"
	)
end
now += 3
goal.Tag = { "Petals", "Caught", "InByColor", "Spider Field", "Grey" }
assert(jobs.quests(state.Context) == "farm" and quests.State.Tasks.PetalColor == "Grey")
state.Task1 = nil
state.Context.FarmSource = "quests"
assert(display(s, state, "Spider Field", false)[5] == "NPC: Black Bear")
state.Task1 = { Name = "set_field" }
assert(display(s, state, "Stump Field", false)[5] == "NPC: -")
assert(display(s, state, nil, true)[1] == "Activity: Manual pause")
print("PASS Home activity, Cyan/Blue/White/Any, field plus color, stale quest cleared")
