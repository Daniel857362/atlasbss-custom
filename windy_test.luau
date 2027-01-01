-- Isolated scheduler fixtures; no Roblox account or network.
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local Vector3 = require("@lune/roblox").Vector3
local Enum = { Material = { Air = "Air" } }
local function pos(x, z)
	return Vector3.new(x, 10, z or 0)
end
local now, day, saved = 0, 5, nil
local mobs, npcs = {}, {}
local function fieldBucket()
	return { Sticker = {}, ItemToken = {}, TreatToken = {}, Token = {} }
end
local items =
	{ WindyMob = mobs, Field = { Rose = fieldBucket(), Clover = fieldBucket() }, TokensIdMap = {}, Avoid = {} }
local S = { windy = true, windy_min = 5, windy_max = 12, windy_max_kills = 2, windy_degrade = true }
local direction, jumps, moved, cancels, listeners = nil, 0, 0, 0, 0
local h = {
	Health = 100,
	WalkSpeed = 16,
	FloorMaterial = "Ground",
	Move = function(_, v)
		direction = v
	end,
}
local state = { Root = { Position = pos(0), AssemblyLinearVelocity = Vector3.zero }, Humanoid = h, Context = {} }
local function find(p)
	if p.X < 0 or math.abs(p.Z) > 40 then
		return nil
	end
	return if p.X < 100 then "Rose" elseif p.X < 200 then "Clover" else nil
end
local fields = { Rose = pos(50), Clover = pos(150) }
local enabled, tasks, callbacks, kill = {}, {}, {}, nil
local isPaused = false
local Control = luau.load("local Vector3=...\n" .. fs.readFile("src/features/windy_control.luau"))(Vector3)
local deps = {
	["@s/core/manager"] = {
		EnabledTasks = enabled,
		Add = function(name, f)
			tasks[name] = f
		end,
		Cancel = function(name, on)
			enabled[name] = on
		end,
		CancelTask1 = function(name)
			assert(name == "mob_loot")
			cancels += 1
		end,
	},
	["@s/core/config"] = {
		State = S,
		Subscribe = function(_, f)
			table.insert(callbacks, f)
		end,
	},
	["@s/state"] = state,
	["@s/movement/field"] = {
		Find = find,
		FieldNames = { Rose = true, Clover = true },
		Set = function(name)
			state.FieldPosition = fields[name]
			state.FieldName = name
		end,
	},
	["@s/listeners/state"] = { Items = items },
	["@s/movement"] = {
		Move = function(p, _)
			moved += 1
			state.Root.Position = p
			return true
		end,
	},
	["@s/movement/walk"] = {
		Jump = function()
			jumps += 1
		end,
	},
	["@s/features/windy_control"] = Control,
	["@s/features/mob_loot"] = {Current=function()return nil end, namedLoot={}, Remove=function()end},
	["@s/features/boss_guard"] = {current=function()return nil end},
	["@s/features/manual_pause"] = function()
		return isPaused
	end,
	["@s/remotes"] = {
		Events = {
			ServerMonsterEvent = {
				OnClientEvent = {
					Connect = function(_, f)
						listeners += 1
						kill = f
						return {}
					end,
				},
			},
		},
	},
	["@s/core/listeners"] = { Add = function() end },
	["@s/services"] = { RunService={PreRender={Wait=function() end}}, LocalPlayer = { UserId = 17 } },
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
local function loadTask(path)
	luau.load("local require,workspace,Vector3,os,readfile,writefile,Enum=...\n" .. fs.readFile(path))(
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
		end,
		Enum
	)
end
local function bee(name, x)
	return {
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
end
local n = 0
local function check(ok, label)
	assert(ok, label)
	n += 1
	print("PASS " .. label)
end
local function token(field, kind, id, x, endTime)
	local bucket = items.Field[field][kind]
	bucket[id] = pos(x)
	items.TokensIdMap[id] = { End = endTime, Bucket1 = bucket }
end
local function collect(id)
	local r = items.TokensIdMap[id]
	if r then
		r.Bucket1[id] = nil
		items.TokensIdMap[id] = nil
	end
end
local function switch(value)
	S.windy = value
	for _, fn in callbacks do
		fn()
	end
end
loadTask("src/tasks/main/mob_loot.luau")
loadTask("src/tasks/main/windy.luau")
local run, loot = tasks.windy, tasks.mob_loot
check(enabled.windy and enabled.mob_loot and listeners == 1, "one listener, two ordered tasks")
check(run({}) == true and loot({}) == true, "no target")
local b = bee("Windy Bee (Lvl 4)", 120)
mobs[b] = true
check(run({}) == true, "below minimum")
b.Name = "Windy Bee (Lvl 13)"
check(run({}) == true, "above maximum")
b.Name = "Windy Bee (Lvl 6)"
b.humanoid = { Health = 0 }
check(run({}) == true, "dead model excluded")
b.humanoid.Health = 50
local ctx = {}
check(run(ctx) == "farm" and ctx.SkipConvert and state.FieldName == "Clover", "travel to eligible field")
b.Position = pos(50)
check(run({}) == false and direction.X > 0, "approach using normal movement")
state.Root.Position = pos(43)
check(run({}) == "farm" and Control.last.field == "Rose", "active fight observed")
-- Field migration without kill event drains old field.
token("Rose", "ItemToken", 10, 48, 30)
token("Rose", "Sticker", 11, 58, 30)
token("Rose", "TreatToken", 12, 47, 30)
token("Clover", "ItemToken", 13, 125, 30)
token("Rose", "Token", 14, 46, 30) -- ordinary ability, not loot
b.Position = pos(150)
check(
	loot({}) == false and Control.loot.field == "Rose" and state.FieldName == "Rose",
	"field change starts priority loot"
)
check(Control.loot.target == 11 and items.TokensIdMap[11] ~= nil, "sticker first, no local fake collect")
check(run({}) == false, "fight cannot advance during pending loot")
collect(11)
check(loot({}) == false and Control.loot.target == 10, "item follows confirmed sticker")
collect(10)
check(loot({}) == false and Control.loot.target == 12, "treat follows confirmed item")
collect(12)
now = 1
token("Rose", "ItemToken", 15, 48, 2)
check(loot({}) == false and Control.loot.target == 15, "late drop admitted")
now = 2.5
check(loot({}) == false and not Control.loot.records[15], "expired token removed from pending set")
now = 7
check(
	loot({}) == true and not Control.loot and items.TokensIdMap[13] and items.TokensIdMap[14],
	"drain ends after grace; other field and ability untouched"
)
check(run({}) == "farm" and state.FieldName == "Clover", "resume next field")
-- Active kill and knockback beyond field; pending loot survives.
state.Root.Position = pos(143)
run({})
token("Clover", "ItemToken", 21, 145, 50)
state.Root.Position = pos(205)
h.FloorMaterial = "Air"
now = 8
kill({ Action = "Damage", MonsterType = "Windy Bee" })
check(saved == nil, "damage is not a kill")
kill({ Action = "Kill", MonsterType = "Windy Bee", KillTime = 500 })
kill({ Action = "Kill", MonsterType = "Windy Bee", KillTime = 500 })
check(
	saved == "5 1" and Control.loot.field == "Clover" and cancels == 1,
	"one confirmed kill, loot survives displacement"
)
check(loot({}) == false and moved == 0, "wait while airborne")
h.Health = 0
check(loot({}) == true and Control.loot, "death retains loot state without movement")
h.Health = 100
h.FloorMaterial = "Ground"
state.Root = { Position = pos(20), AssemblyLinearVelocity = Vector3.zero }
now = 9
check(loot({}) == false and moved == 1 and find(state.Root.Position) == "Clover", "respawn returns to old loot field")
now = 10
check(loot({}) == false and Control.loot.target == 21, "old-field nearest observed loot scheduled")
collect(21)
check(loot({}) == false and Control.loot.target == 13, "remaining loot not skipped")
collect(13)
now = 15
check(loot({}) == true and not Control.loot, "resume after confirmed collection")
mobs[b] = nil
b.Parent = false
-- Dormant cloud approach and normal grounded jumps.
npcs = { bee("Windy", 140) }
state.Root.Position = pos(140)
now = 20
check(run({}) == false and jumps == 1, "first grounded cloud jump")
now = 20.1
check(run({}) == false and jumps == 1, "jump rate limited")
h.FloorMaterial = "Air"
now = 21
check(run({}) == false and jumps == 1, "no jump while airborne")
h.FloorMaterial = "Ground"
now = 22
check(run({}) == false and jumps == 2, "repeat on landing")
isPaused = true
check(run({}) == true and jumps == 2, "manual pause stops jump")
isPaused = false
check(run({ Cancelled = true }) == true and jumps == 2, "cancellation stops jump")
now = 51
check(run({}) == true, "unawakened cloud bounded timeout")
-- Stale active bucket must not obstruct future dormant target.
mobs[b] = true
npcs = { bee("Windy", 145) }
state.Root.Position = pos(145)
now = 52
check(run({}) == false and jumps == 3, "stale mob does not suppress valid cloud")
-- Warning disk avoidance and abnormal knockback recovery.
npcs = {}
mobs[b] = nil
local c = bee("Windy Bee (Lvl 7)", 145)
mobs[c] = true
state.Root.Position = pos(145)
items.Avoid[pos(145)] = 6
now = 53
check(run({}) == false and direction.Magnitude > 0, "visible warning disk evasive movement")
local escape, threatened = Control.Escape(pos(145), items.Avoid, "Clover", find)
check(
	threatened and escape and find(escape) == "Clover" and (escape - pos(145)).Magnitude > 6,
	"safe escape stays in field"
)
table.clear(items.Avoid)
h.FloorMaterial = "Air"
state.Root.AssemblyLinearVelocity = Vector3.new(60, 0, 0)
now = 54
check(run({}) == false, "abnormal outward motion waits instead of fighting physics")
h.FloorMaterial = "Ground"
state.Root.AssemblyLinearVelocity = Vector3.zero
now = 55
check(run({}) == "farm", "return to fighting after safe landing")
-- Vanishing active target without explicit kill, bounded admission.
mobs[c] = nil
now = 56
check(loot({}) == false and Control.loot.field == "Clover", "despawn opens previous-field drain")
now = 63
check(loot({}) == true and Control.loot == nil, "empty despawn drain releases scheduler")
kill({ Action = "Kill", MonsterType = "Windy Bee", KillTime = 501 })
check(saved == "5 2" and run({}) == true, "daily count and cap preserved")
day = 6
local d = bee("Windy Bee (Lvl 7)", 150)
mobs[d] = true
check(run({}) == "farm", "daily rollover recovers hunt")
switch(false)
check(
	not enabled.windy and enabled.mob_loot and Control.loot == nil and run({}) == true and loot({}) == true,
	"disable clears Windy while global loot remains available"
)
switch(true)
check(enabled.windy and enabled.mob_loot and listeners == 1, "re-enable without duplicate listener")
local order = luau.load(fs.readFile("src/tasks/order.luau"))()
check(
	table.find(order.main, "mob_loot") == 4 and table.find(order.main, "rbc") == 3
		and table.find(order.main, "mob_loot") < table.find(order.main, "quests_priority")
		and table.find(order.main, "mob_loot") < table.find(order.main, "windy"),
	"loot scheduler follows RBC and outranks quests and next Windy field"
)
print("Windy checks:", n)
