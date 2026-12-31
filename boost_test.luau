local fs = require("@lune/fs")
local luau = require("@lune/luau")
local now = 10000
local jobs, stars, tiles, actions = {}, {}, {}, {}
local S = {
	field = "A",
	boosters_enabled = true,
	boosters_allowed = {},
	boosters_fields_bl = {},
	boosters_wanted = 2,
	boosters_min = 1,
	boosters_dice_time = 90,
	boosters_dice_limit = 0,
	boosters_glitter_limit = 0,
	guiding = true,
	guidingfieldsbl = {},
}
local data =
	{ Eggs = { FieldDice = 9, SmoothDice = 9, LoadedDice = 9, Glitter = 9 }, ToyTimes = {}, PlayerActiveTimes = {} }
local world = {
	GetServerTimeNow = function()
		return now
	end,
	Toys = {
		FindFirstChild = function()
			return {
				FindFirstChild = function()
					return { Position = 1 }
				end,
			}
		end,
	},
}
local function noop() end
local state = { Root = { Position = "B" }, Console = { Status = noop, Log = noop } }
local mods = {
	["@s/core/config"] = { State = S, Subscribe = noop },
	["@s/core/manager"] = {
		Add = function(k, v)
			jobs[k] = v
		end,
		EnabledTasks = {},
		Cancel = noop,
	},
	["@s/state"] = state,
	["@s/features/field_available"] = function(n)
		return n ~= "C"
	end,
	["@s/listeners/state"] = { Items = { Guiding = stars } },
	["@s/features/toys"] = {
		GetCooldown = function()
			return 0
		end,
		DoToy = function(n)
			table.insert(actions, n)
			data.ToyTimes[n] = now
		end,
	},
	["@s/movement/field"] = {
		FieldNames = { A = true, B = true, C = true },
		FieldSearch = { { name = "B", height = 10, min = { X = 1, Z = 1 }, max = { X = 5, Z = 5 } } },
		Set = function(n)
			state.FieldName = n
		end,
		Find = function(p)
			return p
		end,
	},
	["@s/remotes"] = {
		Cache = function()
			return data
		end,
		GetBuffTile = function(k)
			return tiles[k]
		end,
		Event = {
			PlayerActivesCommand = function(v)
				table.insert(actions, v.Name)
			end,
		},
	},
}
local function load(path)
	return luau.load("local require,workspace=...\n" .. fs.readFile("src/" .. path .. ".luau"))(function(k)
		return assert(mods[k], k)
	end, world)
end
mods["@s/features/field_check"] = load("features/field_check")
mods["@s/features/boost_field"] = load("features/boost_field")
for _, name in { "field_boost", "guiding", "boosters", "set_field" } do
	load("tasks/main/" .. name)
end
local function boost()
	return jobs.boosters({})
end
local function tile(n, t)
	return { TimerStart = now, TimerDur = t, Combo = n }
end
tiles["A Boost"] = tile(1, 800)
tiles["B Boost"] = tile(2, 600)
tiles["C Boost"] = tile(4, 900)
assert(jobs.field_boost() == "farm" and state.FieldName == "B")
S.boosters_fields_bl.B = true
assert(jobs.field_boost() == "farm" and state.FieldName == "A")
S.boosters_min = 2
assert(jobs.field_boost() == true)
S.boosters_min = 1
S.boosters_fields_bl.B = nil
S.boosters_allowed["Field Dice"] = true
S.boosters_dice_limit = 1
boost()
assert(#actions == 0)
tiles["B Boost"] = tile(4, -1)
tiles["A Boost"] = tile(1, 20)
boost()
assert(#actions == 0)
table.clear(tiles)
local star = {
	Parent = true,
	Position = { X = 3, Y = 180, Z = 3 },
	IsA = function()
		return true
	end,
}
stars[star] = {}
assert(jobs.guiding() == "farm" and state.FieldName == "B")
S.guidingfieldsbl.B = true
assert(jobs.guiding() == true)
S.guidingfieldsbl.B = nil
stars[star] = nil
assert(jobs.guiding() == true and jobs.set_field() == "farm" and state.FieldName == "A")
S.boosters_dice_limit = 0
boost()
assert(#actions == 0)
S.boosters_dice_limit = 3
S.boosters_required = true
boost()
assert(#actions == 0)
now += 6
S.boosters_allowed["Blue Field Booster"] = true
boost()
assert(actions[1] == "Blue Field Booster")
S.boosters_allowed["Blue Field Booster"] = nil
now += 5
for i, name in { "Field Dice", "Smooth Dice", "Loaded Dice", "Glitter" } do
	S.boosters_allowed = { [name] = true }
	S.boosters_glitter_limit = 1
	state.Root.Position = "B"
	if i >= 3 then
		assert(boost() == "farm" and state.FieldName == "A" and #actions == i)
		state.Root.Position = "A"
	end
	boost()
	boost()
	assert(actions[i + 1] == name and #actions == i + 1)
	data.PlayerActiveTimes[name] = now
	now += 1
	boost()
	now += 5
end
S.boosters_allowed = { ["Field Dice"] = true, Glitter = true }
now += 910
S.boosters_required = false
boost()
assert(#actions == 5)
S.boosters_dice_limit = 6
boost()
assert(#actions == 6)
now += 13
boost()
now += 30
boost()
assert(#actions == 6)
print(
	"PASS field selection, expiry, blocked fields, star and return, required machine, all dice, glitter, limits, timeout"
)
