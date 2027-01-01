local fs = require("@lune/fs")
local luau = require("@lune/luau")
local M = require("./src/features/lag_metrics")
local report = require("./src/integrations/lag_report")
local reg = require("./src/features/lag_registry")
local function mem(i)
	return { lua = i, total = i + 512, instances = i * 100, tags = { GraphicsTexture = i * 18 }, sizes = { tokens = i } }
end
local w = M.window(0, mem(0))
for i = 1, 98 do
	M.frame(w, 0.01, 50, 250)
end
M.frame(w, 0.06, 50, 250)
M.frame(w, 0.5, 50, 250)
local r = M.snapshot(w, 60, mem(1))
assert(
	r.low == 2 and r.worst == 500 and r.p95 == 10 and r.stutters == 1 and r.freezes == 1 and r.min == 2 and r.max == 100
)
assert(math.abs(r.fps - 100000 / 1540) < 0.00001)
local h = M.history()
for i = 1, 720 do
	w = M.window((i - 1) * 60, mem(i - 1), w)
	for j = 1, 3600 do
		M.frame(w, 1 / 60, 50, 250)
	end
	M.frame(w, 0.28, 50, 250)
	local item = M.snapshot(w, i * 60, mem(i))
	item.frAt = i * 60
	M.push(h, item)
end
local rows, prev = M.list(h, 420 * 60)
assert(#rows == 300 and h.count == 302 and h.base.time == 60 and rows[1].time == 421 * 60 and prev.time == 420 * 60)
local packet = report(rows, h.base, prev, h.growth, "ok", false, false)
local embed = packet.embeds[1]
local chars = 0
for _, field in embed.fields do
	assert(utf8.len(field.value) <= 1024)
	chars += utf8.len(field.value) + utf8.len(field.name)
end
assert(chars < 5500 and embed.fields[5].value:find("GraphicsTexture") and embed.fields[5].value:find("Lua heap grew"))
assert(embed.fields[3].value:find("300"))
print("PASS 12 hours, 300 slices, FPS lows, p95, thresholds, report limits", chars)
local tokens = { [1] = { End = 20, Bucket1 = { true }, Bucket2 = { true } }, [2] = { End = 40, Bucket1 = { true } } }
local old = tokens[1]
assert(reg.expire(tokens, 30, 1, 512) == 1 and tokens[2] and not old.Bucket1[1] and not old.Bucket2[1])
local function module(path, env)
	return luau.load(fs.readFile("src/" .. path .. ".luau"), { environment = env, injectGlobals = true })()
end
local listeners = module("core/listeners", {
	require = function()
		return reg
	end,
})
local alive = {
	Connected = true,
	Disconnect = function(self)
		self.Connected = false
	end,
}
listeners.Add("alive", alive)
listeners.Add("dead", { Connected = false, Disconnect = function() end })
assert(reg.clean({ lag_connections = true }, 30) == 1 and alive.Connected and listeners.Get("dead") == nil)
local settings = {
	lag_enabled = false,
	lag_floor = 30,
	lag_stutter = 50,
	lag_freeze = 250,
	lag_slice = 1,
	lag_period = 30,
	lag_auto = false,
	lag_clean_min = 1,
	lag_logs = true,
	webhook = true,
	lag_url = "",
}
local callbacks, labels, jobs = {}, {}, {}
local frame, now, requests = nil, 0, 0
local deps = {
	["@s/features/lag_metrics"] = M,
	["@s/features/lag_registry"] = reg,
	["@s/integrations/lag_report"] = report,
	["@s/state"] = { Active = true },
	["@s/core/listeners"] = listeners,
	["@s/core/config"] = {
		State = settings,
		OnChange = function(k, f)
			callbacks[k] = f
		end,
		Subscribe = function(k, f)
			callbacks[k] = f
		end,
		GetUpdateEvent = function(k)
			return function(t)
				labels[k] = t
			end
		end,
	},
	["@s/core/tasks"] = {
		Add = function(k, fn)
			if k == "lag_upload" then
				fn()
			else
				jobs[k] = coroutine.create(fn)
			end
		end,
		Cancel = function(k)
			jobs[k] = nil
		end,
		Get = function(k)
			return jobs[k]
		end,
	},
	["@s/services"] = {
		LocalPlayer = { FindFirstChildOfClass = function() end },
		RunService = {
			RenderStepped = {
				Connect = function(_, f)
					frame = f
					return { Connected = true, Disconnect = alive.Disconnect }
				end,
			},
		},
	},
}
local monitor = module("features/lag_monitor", {
	require = function(k)
		return assert(deps[k], k)
	end,
	os = {
		clock = function()
			return now
		end,
		date = os.date,
	},
	task = { wait = coroutine.yield },
	workspace = { FindFirstChild = function() end },
})
local custom
local observe = monitor(function(_, _, payload, url)
	requests += 1
	custom = url
	assert(payload.embeds[1].fields[1].value:find("FPS"))
	return "Sent", 0
end)
assert(not jobs.lag_tick)
settings.lag_enabled = true
callbacks.lag_enabled()
local function tick()
	local ok, msg = coroutine.resume(jobs.lag_tick)
	assert(ok, msg)
	assert(labels.lag_info ~= "Sampling failed")
end
tick()
for i = 1, 30 do
	now = i * 60
	observe(0.001)
	frame(if i <= 2 then 0.05 else 0.01)
	tick()
end
assert(requests == 2 and custom == nil, "alert, cooldown and hourly schedule " .. requests)
now += 20
settings.lag_url = "custom"
frame(0.02)
callbacks.lag_send()
callbacks.lag_send()
assert(requests == 3 and custom == "custom")
settings.lag_auto = true
callbacks.lag_auto()
settings.lag_enabled = false
callbacks.lag_enabled()
assert(not listeners.Get("lag_frames") and jobs.lag_tick)
now += 61
tick()
assert(labels.lag_removed)
settings.lag_auto = false
callbacks.lag_auto()
assert(not jobs.lag_tick)
print("PASS alert, manual, custom URL, missing Stats, cleanup, lifecycle")

local world = {}
local route = { Parent = world }
local function part(children)
	return {
		Parent = route,
		IsA = function(_, kind)
			return kind == "Part"
		end,
		Anchored = true,
		CanCollide = false,
		CanTouch = false,
		CanQuery = false,
		GetChildren = function()
			return children
		end,
		Destroy = function(self)
			self.removed = true
		end,
	}
end
local marker, ui, live, other = part({}), part({ {} }), part({}), part({})
other.Parent = {}
local owned = {
	[marker] = { time = 0, route = route },
	[ui] = { time = 0, route = route },
	[live] = { time = 399, route = route },
	[other] = { time = 0, route = route },
}
assert(
	reg.pruneVisuals(owned, world, 400, 300, 128) == 1
		and marker.removed
		and not ui.removed
		and not live.removed
		and not other.removed
)
local src = fs.readFile("src/startup/8.webhook.luau")
local partCode = src:sub(src:find("local function send"), src:find('Config.OnChange("webhook_test"', 1, true) - 1)
local called
local main = "https://discord.com/api/webhooks/100/fake"
local alt = "https://discord.com/api/webhooks/200/fake"
local send = luau.load("local S,Services,State,request,require=...\n" .. partCode .. "return send")(
	{ webhook_url = main },
	{ HttpService = {
		JSONEncode = function()
			return "{}"
		end,
		JSONDecode = function()
			return { retry_after = 128 }
		end,
	} },
	{},
	function(req)
		called = req.Url
		if req.Url == main then
			return { StatusCode = 429, Body = "{}" }
		end
		error("offline")
	end,
	function()
		return require("./src/integrations/discord_url")
	end
)
local status, retry = send(false, false, packet, nil)
assert(status == "HTTP 429" and called == main and retry == 128)
assert(send(false, false, packet, alt) == "Request failed" and called == alt)
assert(send(false, false, packet, "bad") == "Check Webhook URL" and called == alt)
print("PASS protected visuals, shared webhook, 429 retry, exception and bad URL")
