local fs = require("@lune/fs")
local luau = require("@lune/luau")
local Vector3 = require("@lune/roblox").Vector3
local function pos(x)
	return Vector3.new(x, 10, 0)
end
local now, day, saved = 0, 5, nil
local mobs, npcs = {}, {}
local S = { windy = true, windy_min = 5, windy_max = 12, windy_max_kills = 1, windy_degrade = true }
local state = { Root = { Position = pos(0) }, Context = {} }
local function find(p)
	return if p.X < 100 then "Rose" elseif p.X < 200 then "Clover" else "Locked"
end
local run, kill, refresh, enabled, walk
local deps = {
	["@s/core/manager"] = {
		Add = function(name, f)
			assert(name == "windy")
			run = f
		end,
		Cancel = function(_, on)
			enabled = on
		end,
	},
	["@s/core/config"] = {
		State = S,
		Subscribe = function(_, f)
			refresh = f
		end,
	},
	["@s/state"] = state,
	["@s/movement/field"] = {
		Find = find,
		FieldNames = { Rose = true, Clover = true },
		Set = function(name)
			state.FieldPosition = pos(0)
			state.FieldName = name
		end,
	},
	["@s/listeners/state"] = { Items = { WindyMob = mobs } },
	["@s/movement"] = {
		FarmParticle = function(p)
			walk = p
		end,
	},
	["@s/remotes"] = { Events = { ServerMonsterEvent = { OnClientEvent = {
		Connect = function(_, f)
			kill = f
		end,
	} } } },
	["@s/core/listeners"] = { Add = function() end },
	["@s/services"] = { LocalPlayer = { UserId = 17 } },
}
local world = {
	GetServerTimeNow = function()
		return day * 86400
	end,
	FindFirstChild = function(_, key)
		if key == "NPCBees" then
			return {
				GetChildren = function()
					return npcs
				end,
			}
		end
	end,
}
local function loadTask()
	luau.load("local require,workspace,Vector3,os,readfile,writefile=...\n" .. fs.readFile("src/tasks/main/windy.luau"))(
		function(k)
			return assert(deps[k], k)
		end,
		world,
		Vector3,
		{
			clock = function()
				return now
			end,
		},
		function()
			return saved
		end,
		function(_, v)
			saved = v
		end
	)
end
local function bee(name, x)
	local b = {
		Name = name,
		Parent = true,
		Position = pos(x),
		FindFirstChildOfClass = function(self)
			return self.humanoid
		end,
		IsA = function(_, k)
			return k == "BasePart"
		end,
		GetAttribute = function()
			return nil
		end,
		FindFirstChild = function()
			return nil
		end,
	}
	return b
end
loadTask()
assert(enabled and run({}) == true)
local b = bee("Windy Bee (Lvl 4)", 120)
mobs[b] = true
assert(run({}) == true)
b.Name = "Windy Bee (Lvl 13)"
assert(run({}) == true)
b.Name = "Windy Bee (Lvl 6)"
b.humanoid = { Health = 0 }
assert(run({}) == true)
b.humanoid.Health = 50
local ctx = {}
assert(run(ctx) == "farm" and ctx.SkipConvert and state.FieldName == "Clover")
b.Position = pos(50)
assert(run({}) == false and walk.X == 50)
state.Root.Position = pos(43)
assert(run({}) == "farm" and state.FieldName == "Rose")
kill({ Action = "Damage", MonsterType = "Windy Bee" })
assert(saved == nil)
mobs[b] = nil
kill({ Action = "Kill", MonsterType = "Windy Bee" })
ctx = {}
assert(run(ctx) == "farm" and ctx.LootOnly and saved == "5 1")
now = 9
local nextBee = bee("Wild Windy Bee (Lvl 7)", 120)
mobs[nextBee] = true
assert(run({}) == true)
loadTask()
assert(run({}) == true)
day = 6
assert(run({}) == "farm" and state.FieldName == "Clover")
nextBee.Position = pos(205)
assert(run({}) == true)
mobs[nextBee] = nil
npcs = { bee("Windy", 40) }
assert(run({}) == "farm")
now = 41
assert(run({}) == true)
S.windy = false
refresh()
assert(not enabled and run({}) == true)
print(
	"PASS Windy levels, field changes, approach, kill, loot, persistence, rollover, locked field, dormant timeout and disable"
)
