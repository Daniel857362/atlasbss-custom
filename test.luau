local fs = require("@lune/fs")
local luau = require("@lune/luau")
local timer = fs.readFile("src/startup/3.combat.luau")
local labels = require("./src/features/mob_timer_labels")
local parseCountdown = require("./src/features/mob_timer_core").ParseCountdown
local status = luau.load(
	"local MobLabels, parseCountdown = ...\n"
		.. timer:sub(timer:find("const function status"), timer:find("Tasks.Add", 1, true) - 1)
		.. "return status"
)(labels, parseCountdown)
local node = {
	Visible = false,
	Text = "Crab: 01:23",
	FindFirstChild = function(self)
		return self
	end,
	IsA = function()
		return true
	end,
}
assert(status(nil, "a") == "Unavailable")
assert(status(node, "a") == "Ready ✅")
node.Visible = true
assert(status(node, "a") == "01:23")
local url = luau.load(fs.readFile("src/integrations/discord_url.luau"))()
assert(url(" <https://discordapp.com/api/v10/webhooks/123/fake.X-_/?> ") == nil)
assert(
	url(" https://discordapp.com/api/v10/webhooks/123/fake.X-_/?wait=true ")
		== "https://discord.com/api/webhooks/123/fake.X-_?wait=true"
)
assert(url("<https://canary.discord.com/api/webhooks/123/abc>"))
assert(not url("https://discord.com.example.org/api/webhooks/123/abc"))
assert(not url("https://discord.com/api/webhooks/123/abc/../../x"))
print("URL tests passed")

local report = luau.load(fs.readFile("src/integrations/discord_report.luau"))()
local d = {
	Eggs = { Ticket = 44, Gold = 3, RoyalJelly = 2, RedDrive = 5 },
	HiveBalloon = { Pollen = 321 },
	Quests = { Completed = { "x" } },
	Stickers = { Book = { 1 } },
	Beequips = { Case = { 1 } },
}
local newSession = luau.load(fs.readFile("src/integrations/session_counts.luau"))()
local session = newSession({ Q = { NPC = "Brown Bear" }, P = { NPC = "Polar Bear" } })
local data = { Stickers = { Book = { { 123, 456 } }, Inbox = {} } }
local old = { IDs = { 1, 2, 3, 4 } }
session.sample(data, { old })
assert(
	session.snapshot().quests == "Total: 0"
		and session.snapshot().stickers == "0"
		and session.snapshot().beequips == "0"
)
data.Stickers = { Book = {}, Inbox = { { 123, 456 }, { 123, 457 } } }
session.sample(data, { old, { IDs = { 1, 2, 8, 1 } } })
session.sample({ Stickers = { Book = {}, Inbox = {} } }, {})
session.sample(data, { { IDs = { 1, 2, 3, 4 } }, { IDs = { 1, 2, 8, 1 } } })
session.finish({ "Q", "P" })
session.finish({ "Q" })
local counts = session.snapshot()
assert(counts.quests == "Total: 3\nBrown Bear: 2\nPolar Bear: 1")
assert(counts.stickers == "1" and counts.beequips == "1")
print("PASS session counts, repeated quests, transfers and removals")
local api = {
	counts = counts,
	gain = 120,
	elapsed = 3661,
	number = tostring,
	types = { Gold = { DisplayName = "Gold Egg" } },
	nectar = function(k)
		return if k == "Refreshing" then 1.5 else 0
	end,
	planters = function()
		return { { GrowthPercent = 0.27 } }
	end,
	describe = function()
		return "Clay", "Rose", "Invigorating"
	end,
	blessing = function()
		return 50
	end,
	status = "Gathering",
	offer = function(name)
		if name == "Dapper Bundle 1" then
			return { Packs = { { File = { T = "Paperclip", Q = 0.18 } } }, NextUpdate = 123 }
		end
	end,
	trend = function()
		return "graph"
	end,
}
local base = { Ticket = 44, Gold = 2, RoyalJelly = 10 }
assert(report({}, d, base, api) == nil)
local all = {}
for key, expected in
	{
		hour = "Honey Per Hour:",
		session = "Session Honey:",
		uptime = "Uptime:",
		nectars = "Nectars:",
		planters = "Planters:",
		balloon = "Balloon:",
		dappershop = "Dapper Shop:",
		items = "Items:",
		console = "Console:",
		quest_done = "Quests completed:",
		stickers = "Stickers:",
		beequips = "Beequips:",
		drives = "Digital Bee Drives:",
	}
do
	local k = "webhook_" .. key
	all[k] = true
	local fields = report({ [k] = true }, d, base, api).embeds[1].fields
	assert(#fields == 1 and fields[1].name == expected, key)
	local v = fields[1].value
	if key == "nectars" then
		assert(v:find("01:30:00") and not v:find("Comforting"))
	end
	if key == "items" then
		assert(v:find("Gold Egg: 1") and v:find("Royal Jelly: -8", 1, true) and not v:find("Ticket"))
	end
	if key == "dappershop" then
		assert(v:find("Paperclip - 0.9 potential", 1, true))
	end
	if key == "balloon" then
		assert(v:find("321") and v:find("x50"))
	end
end
assert(#report(all, d, base, api).embeds[1].fields == 13)
assert(not report({ webhook_items = true }, d, base, api, true))
assert(not report({ webhook_disconnect = true }, d, base, api))
api.nectar = function()
	return 0
end
assert(not report({ webhook_nectars = true }, d, base, api))
print("PASS 13 independent fields, empty selection, graph gate, active nectars, item deltas, shop and balloon")
local step = luau.load(fs.readFile("src/features/face_step.luau"))()
assert(step(math.rad(4), 1 / 60) == 0)
assert(math.abs(step(math.pi, 1 / 60)) <= math.rad(115) / 60)
local function turn(rate)
	local angle = math.pi / 2
	for i = 1, rate do
		angle -= step(angle, 1 / rate)
	end
	return angle
end
assert(math.abs(turn(30) - turn(144)) < math.rad(1))
assert(turn(60) > math.rad(5) and turn(60) < math.rad(10))
print("PASS camera dead zone, turn limit and frame-rate stability")
local flight = luau.load(fs.readFile("src/features/lob_flight.luau"))()
local path = {
	BALL_DIAMETER = 4,
	Make = function()
		return { TimeFloor = 2, TimeEnd = 2.2, FloorY = 0, Gravity = 10 }
	end,
	NextTurn = function(_, _, _, ground)
		if ground then
			return "Land", 2
		end
	end,
	Rebound = function()
		return 2, 10, 5
	end,
	PositionAt = function(f)
		return f.goal or 10
	end,
	MakeFrom = function(p, v)
		return { TimeFloor = 2, TimeEnd = 2.2, goal = p + v * 2 }
	end,
}
local bucket = {}
local data = { ID = 1, Start = { Y = 3 }, Goal = 10, Icon = "x", GroundBounces = 1 }
local _, lob = flight(bucket, data, true, true, 1, 100, 900, path)
assert(lob.Ready == 103 and lob.Segments[2].Pos == 20)
local _, changed = flight(
	bucket,
	{ Bounce = 1, Pos = 10, Velocity = 4, Gravity = 10, StartTime = 902 },
	true,
	true,
	1,
	102.2,
	902.2,
	path
)
assert(math.abs(changed.Ready - 103) < 0.001 and changed.Pos == 18)
flight(bucket, { Caught = 1 }, true, true, 1, 103, 903, path)
assert(not bucket[1])
data.GroundBounces = 0
local _, plain = flight(bucket, data, true, true, 1, 100, 900, path)
assert(plain.Ready == 100)
print("PASS delayed bounce, corrected landing, removal and plain Lob")
