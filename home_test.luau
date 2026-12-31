local fs = require("@lune/fs")
local luau = require("@lune/luau")
local V = require("@lune/roblox").Vector3
local watch = require("./src/features/field_check")
local s = { field_check = true, field = "Rose", autofarm = true, field_check_seconds = 2 }
local state = {
	Root = { Position = V.zero },
	Humanoid = { Health = 100 },
	Context = {},
	Active = true,
	Console = {
		Status = function() end,
	},
}
for _, name in
	{
		"puffshrooms",
		"planters",
		"quests",
		"rbc",
		"claim_quests",
		"windy",
		"vicious",
		"mondo",
		"sprouts",
		"mobs",
		"field_boost",
		"guiding",
	}
do
	state.Task1 = { Name = name }
	assert(watch.check(s, state, "Clover", false):find("Busy"))
	assert(not state.Context.Cancelled and not watch.consume(s, "Clover"))
end
state.Task1 = { Name = "set_field" }
for _, name in { "token_link", "prio_token", "token", "convert", "lobs", "sprinklers" } do
	state.Task2 = { Name = name }
	assert(watch.check(s, state, "Clover", false):find("Busy"))
end
state.Task2 = nil
state.Context.LootOnly = true
assert(watch.check(s, state, nil, false):find("Busy"))
state.Context = {}
assert(watch.check(s, state, nil, true) == "Paused")
state.Task2 = { Name = "move_to_field" }
state.FieldName = "Rose"
assert(watch.check(s, state, "Clover", false):find("Travel"))
state.Root.Position = V.new(10, 0, 0)
assert(watch.check(s, state, nil, false):find("Travel"))
assert(watch.check(s, state, nil, false):find("Retry") and state.Context.Cancelled)
local jobs, callbacks, actions = {}, {}, {}
local moved, started = 0, 0
state.Humanoid.Move = function(_, v)
	assert(v == V.zero)
	moved += 1
end
local deps = {
	["@s/features/field_check"] = watch,
	["@s/state"] = state,
	["@s/core/config"] = {
		State = s,
		Subscribe = function(k, f)
			callbacks[k] = f
		end,
		GetUpdateEvent = function() end,
	},
	["@s/core/tasks"] = {
		Add = function(k, f)
			jobs[k] = f
		end,
		Cancel = function(k)
			jobs[k] = nil
		end,
		Get = function(k)
			return jobs[k]
		end,
	},
	["@s/listeners/state"] = { Items = {} },
	["@s/remotes"] = {
		IsPlayerFrozen = function()
			return false
		end,
	},
	["@s/features/manual_pause"] = function()
		return false
	end,
	["@s/movement"] = {
		GummyLeave = function()
			return true
		end,
	},
	["@s/core/manager"] = {
		EnabledTasks = {},
		Add = function(k, f)
			actions[k] = f
		end,
	},
	["@s/movement/field"] = {
		FieldNames = { Rose = true },
		Find = function(p)
			return if p.X > 90 then "Rose" else "Clover"
		end,
		Set = function(name)
			state.FieldName = name
			state.FieldPosition = V.new(100, 0, 0)
		end,
	},
	["@s/movement/pathfinding"] = {
		GetPath = function(_, goal, c, j)
			assert(c == false and j == false)
			if goal.X == 110 then
				return {}
			end
		end,
		Pathfind = function(p, _, route)
			assert(route)
			state.Root.Position = p
			return true
		end,
	},
}
local function loadModule(path)
	return luau.load("local require,Vector3,task=...\n" .. fs.readFile("src/" .. path .. ".luau"))(function(k)
		return assert(deps[k], k)
	end, V, { wait = coroutine.yield })
end
loadModule("tasks/main/set_field")
loadModule("tasks/farm/move_to_field")
state.Context = {}
assert(actions.set_field(state.Context) == "farm" and state.Context.FieldRetry)
assert(actions.move_to_field(state.Context) and state.Root.Position.X == 110)
assert(watch.check(s, state, "Rose", false):find("Farming"))
loadModule("features/home_control")(function()
	started += 1
	jobs.farm = true
end)
assert(jobs.farm and jobs.field_check)
local timer = coroutine.wrap(jobs.field_check)
assert(timer() == 2)
s.field_check_seconds = 30
callbacks.field_check_seconds()
assert(coroutine.wrap(jobs.field_check)() == 30)
s.stop_everything = true
callbacks.stop_everything()
assert(not jobs.farm and not jobs.field_check and moved == 1 and state.Context.Cancelled and not state.Task1)
s.stop_everything = false
callbacks.stop_everything()
callbacks.stop_everything()
assert(started == 2 and jobs.farm and jobs.field_check and s.autofarm)
jobs.farm = nil
local restarted = coroutine.wrap(jobs.field_check)
assert(restarted() == 30 and restarted() == 30 and jobs.farm and started == 3)
s.field_check = false
callbacks.field_check()
assert(not jobs.field_check and jobs.farm)
print(
	"PASS global stop/resume, 2/30s intervals, priority and token protection, progress, stale field retry and alternate route"
)
