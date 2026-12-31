-- Isolated tests: no live Roblox account, no network, no real inventory.
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local Vector3 = require("@lune/roblox").Vector3

local function load(path, deps, ...)
	return luau.load("local require,workspace,os=...\n" .. fs.readFile(path))(function(key)
		return assert(deps[key], key)
	end, ...)
end
local policy = luau.load(fs.readFile("src/features/stickers.luau"))()
local count = 0
local function check(ok, label)
	assert(ok, label)
	count += 1
	print("PASS " .. label)
end
local definitions = {
	A = { CosmeticType = "Sticker", StackBuffDesc = "Buff" },
	B = { CosmeticType = "Sticker", StackBuffDesc = "Buff" },
	C = { CosmeticType = "Sticker" },
	["Star Sign Scorpio"] = { CosmeticType = "Sticker", StackBuffDesc = "Buff" },
	System = { CosmeticType = "Sticker", System = true },
}
local function file(name, placed)
	return {
		GetTypeName = function()
			return name
		end,
		IsPlaced = function()
			return placed == true
		end,
	}
end
local function raw(a, name, placed)
	return { a, a + 1, CreationTime = 1, name = name, placed = placed }
end
local A, B, C = raw(10, "A"), raw(20, "B"), raw(30, "C")
local data = {
	Eggs = { Ticket = 24 },
	Stickers = { Book = { A, B, C }, Inbox = {}, Stack = { LastActivateTime = 1 } },
}
local ready, animating, donatables = true, false, { file("B"), file("A") }
local initCount = 0
local adapter = {
	definitions = definitions,
	file = {
		FromData = function(v)
			return file(v.name, v.placed)
		end,
	},
	stack = {
		IsOffCooldown = function()
			return ready
		end,
		GetDonatableStickerFiles = function()
			return donatables
		end,
	},
	machine = {
		IsAnimating = function()
			return animating
		end,
		InitListeners = function()
			initCount += 1
		end,
	},
}
local S = {
	stacker = true,
	stacker_tickets = false,
	stacker_stickers = { A = true, B = true },
	stacker_discard = false,
	discard_stickers = { A = true, B = true, C = true },
	autofarm = true,
}
local choice, name = policy.StackChoice(data, S, adapter)
check(choice ~= nil and name == "A", "stack picks approved deterministic candidate")
ready = false
check(policy.StackChoice(data, S, adapter) == nil, "cooldown")
ready, animating = true, true
check(policy.StackChoice(data, S, adapter) == nil, "animation in progress")
animating = false
donatables = { file("A", true), file("C"), file("Star Sign Scorpio"), file("System") }
S.stacker_stickers.C = true
check(policy.StackChoice(data, S, adapter) == nil, "placed, non-buff, protected and unselected excluded")
donatables = {}
S.stacker_tickets = true
check(policy.StackChoice(data, S, adapter) == nil, "not enough tickets")
data.Eggs.Ticket = 25
check(policy.StackChoice(data, S, adapter) == "Tickets", "enabled ticket fallback")
S.stacker_tickets = false
check(policy.StackChoice(data, S, adapter) == nil, "no implicit ticket spend")
S.stacker_stickers.C = nil
local discard, dname, dkey = policy.DiscardChoice(data, S, adapter)
check(discard and dname == "C" and dkey == policy.Key(C), "discard only selected unreserved")
C.placed = true
check(policy.DiscardChoice(data, S, adapter) == nil, "placed sticker safe")
C.placed = false
data.Stickers.Book = { A, B, C, raw(40, "System"), raw(50, "Star Sign Scorpio") }
S.discard_stickers.System, S.discard_stickers["Star Sign Scorpio"] = true, true
check(select(2, policy.DiscardChoice(data, S, adapter)) == "C", "protected sticker excluded")
local p = { kind = "stacker_discard", key = dkey, before = 1 }
check(not policy.Confirmed(p, data), "unconfirmed discard")
data.Stickers.Book = { A, B }
check(policy.Confirmed(p, data), "confirmed discard")
check(not policy.Confirmed({ kind = "stacker", before = 1 }, data), "old stack timestamp")
data.Stickers.Stack.LastActivateTime = 2
check(policy.Confirmed({ kind = "stacker", before = 1 }, data), "new stack timestamp")

local now = 100
local context = {}
local state = {
	Active = true,
	Root = { Position = Vector3.new(0, 0, 0) },
	Console = { Status = function() end },
	Notify = function() end,
	Context = context,
}
local platform = {
	Position = Vector3.new(0, 0, 0),
	IsA = function(_, k)
		return k == "BasePart"
	end,
}
local toy = {
	FindFirstChild = function(_, k)
		if k == "Platform" then
			return platform
		end
	end,
}
local world = {
	FindFirstChild = function(_, k)
		if k == "Toys" then
			return {
				FindFirstChild = function(_, n)
					if n == "Sticker Stack" then
						return toy
					end
				end,
			}
		end
	end,
}
local run, enabled, actions = nil, false, {}
local calls = { stack = 0, discard = 0 }
local settings = {
	State = S,
	OnChange = function(id, fn)
		actions[id] = fn
	end,
	Set = function(id, value, silent)
		local old = S[id]
		S[id] = value
		if not silent and old ~= value and actions[id] then
			actions[id](value, old, false)
		end
	end,
}
local storage = { Stickers = { StickerFile = adapter.file }, StickerStack = {
	StickerStackMachine = adapter.machine,
} }
local deps = {
	["@s/core/manager"] = {
		Add = function(id, fn)
			assert(id == "stacker")
			run = fn
		end,
		Cancel = function(_, on)
			enabled = on
		end,
	},
	["@s/core/config"] = settings,
	["@s/state"] = state,
	["@s/remotes"] = {
		StickerTypes = definitions,
		Cache = function()
			return data
		end,
		Event = {
			StickerStackActivate = function()
				calls.stack += 1
			end,
			StickerDiscard = function()
				calls.discard += 1
			end,
		},
	},
	["@s/services"] = { ReplicatedStorage = storage },
	["@s/features/stickers"] = policy,
	["@s/movement"] = {
		Move = function()
			return true
		end,
	},
	["@s/features/manual_pause"] = function()
		return false
	end,
}
-- The mock require also resolves module instances.
luau.load("local require,workspace,os=...\n" .. fs.readFile("src/tasks/main/stacker.luau"))(
	function(key)
		if key == storage.Stickers.StickerFile then
			return adapter.file
		end
		if key == storage.StickerStack then
			return adapter.stack
		end
		if key == storage.StickerStack.StickerStackMachine then
			return adapter.machine
		end
		return assert(deps[key], tostring(key))
	end,
	world,
	{
		clock = function()
			return now
		end,
	}
)

donatables = { file("A") }
data.Stickers.Book = { A, B, C }
check(enabled, "stacker registered and enabled")
run(context)
check(calls.stack == 1 and initCount == 1, "one stack request")
now += 3
run(context)
check(calls.stack == 1, "no repeat on stale cache")
now += 20
run(context)
check(calls.stack == 1 and not S.stacker, "timeout disables without retry")
data.Stickers.Stack.LastActivateTime += 1
settings.Set("stacker", true)
now += 2
context.Cancelled = true
run(context)
check(calls.stack == 1, "cancelled task cannot send")
context.Cancelled = false
now += 3
run(context)
check(calls.stack == 2 and initCount == 1, "manual re-enable, listener initialized once")
data.Stickers.Stack.LastActivateTime += 1
ready = false
settings.Set("stacker", false)
settings.Set("stacker_discard", true)
now += 3
run(context)
check(calls.discard == 1, "discard explicit enable")
now += 3
run(context)
check(calls.discard == 1, "no second discard until confirmed")
data.Stickers.Book = { A, B }
now += 3
run(context)
check(calls.discard == 1, "no discarded reserved type")
settings.Set("discard_stickers", { A = true })
check(not S.stacker_discard, "editing list disarms discard")
S.stacker_discard = true
actions.stacker_discard(true, false, true)
check(not S.stacker_discard, "loaded profile cannot arm discard")

local V = {}
local planterState = { Cycle = 1, CycleStarted = 1, LastFields = {} }
local planted, harvested = 0, 0
local planter = { Type = "Sticker", GrowthPercent = 0.8 }
V.planters_cycles_cycle1_planter1 = "Sticker Planter"
V.planters_cycles_cycle2_planter1 = "Plastic Planter"
V.planters_cycles_cycle2_field1 = "Clover Field"
local pdeps = {
	["@s/types"] = {},
	["@s/core/config"] = { Values = V },
	["@s/features/planters"] = {
		State = planterState,
		SaveState = function() end,
		FindSpecific = function(name, field)
			return name, field
		end,
	},
	["@s/features/planters/harvest"] = {
		GetConfig = function(prefix)
			return { AtPercentage = true, AfterTime = true, Hours = 1, Percentage = 50 }
		end,
		CanHarvest = function(p)
			return p.Type ~= "Sticker" or p.GrowthPercent >= 1
		end,
		IsGrown = function()
			return true
		end,
		Harvest = function()
			harvested += 1
			return true
		end,
	},
	["@s/features/planters/plant"] = {
		CanPlant = function()
			return true
		end,
		Plant = function()
			planted += 1
			return true
		end,
	},
}
local cycles = load("src/features/planters/cycles.luau", pdeps, {}, {
	time = function()
		return 5000
	end,
})
check(not cycles.Harvest({ planter }), "immature Sticker Planter protected")
cycles.Plant()
check(planted == 0 and planterState.Cycle == 1, "next cycle waits for Sticker Planter")
planter.GrowthPercent = 1
check(cycles.Harvest({ planter }) and harvested == 1, "mature Sticker Planter harvested")
cycles.Harvest({})
cycles.Plant()
check(planted == 1 and planterState.Cycle == 2, "next cycle begins after previous harvest")

local manual = load("src/features/planters/manual.luau", pdeps)
check(manual.Check() ~= nil, "both manual actions off")
V.planters_manual_planter1_plant = true
check(manual.Check() == nil, "plant-only accepted")
V.planters_manual_planter1_plant = false
V.planters_manual_planter1_harvest = true
check(manual.Check() == nil, "harvest-only accepted")
-- Use the real shared harvest guard (not the cycle mock).
local hdeps = {
	["@s/types"] = {},
	["@s/core/config"] = { Values = {} },
	["@s/listeners/state"] = { Items = {} },
	["@s/state"] = { Context = {} },
	["@s/features/planters"] = { State = {}, RetryAt = {} },
	["@s/services"] = { RunService = { Heartbeat = {} }, WaitWhile = function() end },
	["@s/remotes"] = { PlanterTypes = { Sticker = { DisplayName = "Sticker Planter", MaxGrowth = 3600 } } },
	["@s/movement/field"] = {},
	["@s/movement"] = { Move = function() end },
	["@s/tasks"] = { Farm = function() end },
}
local harvest = load("src/features/planters/harvest.luau", hdeps)
local conf = { AtPercentage = true, Percentage = 50, IgnoreSmoking = false }
check(
	not harvest.CanHarvest({ Type = "Sticker", GrowthPercent = 0.99 }, conf),
	"real shared growth guard forbids early Sticker harvest"
)
check(
	harvest.CanHarvest({ Type = "Sticker", GrowthPercent = 1 }, conf),
	"real shared growth guard permits mature Sticker harvest"
)
local tdeps = {
	["@s/types"] = {},
	["@s/utils/format"] = {
		FormatTime = function(s)
			return tostring(s)
		end,
	},
	["@s/core/config"] = { State = { planters_enabled = true, planters_method = "Cycles" }, Values = {} },
	["@s/remotes"] = hdeps["@s/remotes"],
	["@s/movement/field"] = {
		Find = function()
			return "Clover Field"
		end,
	},
	["@s/features/planters"] = { State = { Cycle = 1, CycleStarted = 1 } },
	["@s/features/planters/harvest"] = {
		GetName = harvest.GetName,
		FullyGrownOnly = harvest.FullyGrownOnly,
		GetConfig = function()
			return { AfterTime = true, Hours = 1, IgnoreSmoking = false }
		end,
	},
	["@s/features/quests"] = { State = { Planters = {} } },
	["@s/features/planters/quests"] = {},
}
local timer = load("src/features/planters/timer.luau", tdeps, {}, {
	time = function()
		return 5000
	end,
})
check(
	timer({ Type = "Sticker", GrowthPercent = 0.8, Pos = Vector3.zero }) == "Sticker Planter: 80.0% (Clover Field)",
	"due timer shows honest growth rather than zero"
)
print("Sticker and planter checks:", count)
