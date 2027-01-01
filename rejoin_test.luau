local fs = require("@lune/fs")
local luau = require("@lune/luau")
local watcher = fs.readFile("src/listeners/events/watcher.luau")
local body = fs.readFile("src/listeners/events/disconnect.luau"):gsub('"__WATCHER_SOURCE__"', function()
	return string.format("%q", watcher)
end)
local function simulate(link, fallback, stop)
	local s = { private_server_link = link, auto_rejoin = true, auto_rejoin_public_fallback = fallback }
	local results = { vip = 0, same = 0, public = 0, queued = 0, restarts = 0 }
	local callbacks = {}
	local function event(k)
		return {
			Connect = function(_, fn)
				callbacks[k] = fn
			end,
		}
	end
	local env = {
		queue_on_teleport = function(src)
			results.queued += 1
			results.script = src
		end,
	}
	local game = { PlaceId = 1537690962, JobId = "old" }
	local services = {
		GuiService = { ErrorMessageChanged = event("disconnect") },
		TeleportService = {
			TeleportInitFailed = event("fail"),
			TeleportCancel = function()
				error("not available")
			end,
			Teleport = function()
				results.public += 1
			end,
			TeleportToPlaceInstance = function()
				results.same += 1
			end,
		},
		ExperienceService = {
			LaunchExperience = function(_, args)
				assert(args.linkCode == "12345" and args.placeId == game.PlaceId)
				results.vip += 1
				if stop then
					s.stop_everything = true
				end
				if results.vip == 1 then
					error("temporary failure")
				end
			end,
		},
		WaitWhile = function() end,
	}
	local deps = {
		["@s/core/listeners"] = { Add = function() end },
		["@s/core/tasks"] = {
			Get = function() end,
			Add = function(_, fn)
				fn()
			end,
		},
		["@s/core/config"] = {
			State = s,
			OnChange = function(k, f)
				callbacks[k] = f
			end,
		},
		["@s/state"] = { Context = {} },
		["@s/integrations"] = {
			GetUrl = function()
				return "restart()"
			end,
		},
		["@s/services"] = services,
	}
	local task = { wait = function() end }
	local function genv()
		return env
	end
	luau.load("local require,game,getgenv,task,warn=...\n" .. body)(function(k)
		return assert(deps[k], k)
	end, game, genv, task, function() end)
	callbacks.disconnect("connection lost")
	function results.run(code)
		game.IsLoaded = function()
			return code == nil
		end
		services.GuiService.GetErrorCode = function()
			return { Value = code }
		end
		game.GetService = function(_, k)
			return services[k]
		end
		local function load(src)
			if src == "restart()" then
				return function()
					results.restarts += 1
				end
			end
			return luau.load("local game,getgenv,task,loadstring,warn=...;return function(...) " .. src .. "\nend")(
				game,
				genv,
				task,
				load,
				function() end
			)
		end
		load(results.script)()
	end
	return results
end
local link = " https://www.roblox.com/games/1537690962/Bee-Swarm-Simulator?privateServerLinkCode=12345&foo=1 "
local r = simulate(link, false)
assert(r.vip == 3 and r.public == 0 and r.same == 0 and r.queued == 1)
r.run(523)
r.run(523)
r.run(523)
assert(r.vip == 5 and r.queued == 3)
local ok = simulate("12345", false)
ok.run(nil)
assert(ok.restarts == 1)
local pub = simulate("?linkCode=12345", true)
assert(pub.vip == 3 and pub.same == 0 and pub.public == 5)
assert(simulate(link, false, true).vip == 1)
assert(simulate("", false).same == 3)
for _, bad in
	{ "https://www.roblox.com/share?code=abc&type=Server", "?linkCode=abc!", "/games/12/?privateServerLinkCode=12345" }
do
	local v = simulate(bad, true)
	assert(v.queued == 0 and v.vip + v.same + v.public == 0)
end
print("PASS VIP routing, loader, retries, public fallback, stop and invalid URLs")
