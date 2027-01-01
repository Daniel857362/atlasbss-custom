local Config = require("@s/core/config")
local S = Config.State
local Tasks = require("@s/core/tasks")
local Connections = require("@s/core/listeners")
local Services = require("@s/services")
local State = require("@s/state")
local metrics = require("@s/features/lag_metrics")
local registry = require("@s/features/lag_registry")
local report = require("@s/integrations/lag_report")
local function safe(fn, ...)
	local ok, n = pcall(fn, ...)
	if ok and type(n) == "number" and n >= 0 and n < math.huge then
		return n
	end
	return nil
end
local _, stats = pcall(function()
	return game:GetService("Stats")
end)
local function memory()
	local kb = safe(gcinfo)
	return { lua = kb and kb / 1024, total = safe(function()
		return stats:GetTotalMemoryUsageMb()
	end) }
end
local function count(container)
	if container then
		return #container:GetChildren()
	end
	return nil
end
local function sample()
	local m = memory()
	m.tags = {}
	m.sizes = registry.sizes()
	m.instances = safe(function()
		return stats.InstanceCount
	end)
	m.workspace = safe(count, workspace)
	m.gui = safe(count, Services.LocalPlayer:FindFirstChildOfClass("PlayerGui"))
	m.effects = safe(count, workspace:FindFirstChild("Effects") or workspace:FindFirstChild("Particles"))
	m.debris = safe(count, workspace:FindFirstChild("Debris"))
	pcall(function()
		if stats.MemoryTrackingEnabled == false then
			return
		end
		for _, tag in Enum.DeveloperMemoryTag:GetEnumItems() do
			m.tags[tag.Name] = safe(function()
				return stats:GetMemoryUsageMbForTag(tag)
			end)
		end
	end)
	return m
end
local function ui(id, text)
	local update = Config.GetUpdateEvent("lag_" .. id)
	if update then
		update(text)
	end
end
local function pair(a, b)
	if a and b then
		return string.format("%.1f → %.1f", a, b)
	end
	return "—"
end
return function(send)
	local w, h, lastSend, alertAt, blocked = nil, nil, 0, 0, 0
	local runs, removed = registry.runs, registry.removed
	registry.register("slices", "logs", 18000, 302, function()
		return if h then h.count else 0
	end, function(now, ttl, limit)
		if not h then
			return 0
		end
		local n = 0
		while h.count > 2 do
			local i = (h.head - h.count) % limit + 1
			if h.rows[i].time > now - ttl then
				break
			end
			h.rows[i] = nil
			h.count -= 1
			n += 1
		end
		return n
	end)
	local nextSlice = 0
	local cleanAt = os.clock()
	local lastClean = "—"
	local function clean()
		if S.stop_everything then
			ui("status", "Status: Paused")
			return
		end
		cleanAt = os.clock()
		local before = memory()
		local n, errors = registry.clean(S, cleanAt)
		local after = memory()
		lastClean = os.date("%H:%M:%S") .. " • Lua " .. pair(before.lua, after.lua) .. " MB"
		ui("when", "Time: " .. os.date("%H:%M:%S"))
		ui("removed", "Removed: " .. n)
		ui("heap", "Lua MB: " .. pair(before.lua, after.lua))
		ui("total", "Total MB: " .. pair(before.total, after.total))
		ui("status", if errors > 0 then "Errors: " .. errors else "Status: Complete")
	end
	Config.OnChange("lag_clean", clean)
	local function transmit(manual, alert)
		if not w then
			ui("info", "Enable FPS Monitoring first")
			return
		end
		local now = os.clock()
		if S.stop_everything or Tasks.Get("lag_upload") or now < blocked then
			if manual then
				ui("info", "Paused or rate limited")
			end
			return
		end
		local custom = if S.lag_url and S.lag_url:match("%S") then S.lag_url else nil
		if not manual and not (S.webhook or custom) then
			ui("info", "Enable Webhook or set a URL")
			return
		end
		local rows, prev = metrics.list(h, math.max(lastSend, now - 18000 - 1))
		local partial = false
		if manual and (now - w.start >= 1 or #rows == 0) then
			local r = metrics.snapshot(w, now, sample())
			if r then
				table.insert(rows, r)
				partial = true
			end
		end
		if #rows == 0 then
			ui("info", "Waiting for frames")
			return
		end

		local runCount, deleted = registry.runs, registry.removed
		local summary = string.format(
			"Cleanups: %d • Removed: %d • Last: %s",
			runCount - runs,
			deleted - removed,
			lastClean
		)
		local payload = report(rows, h.base, prev, h.growth, summary, alert, partial)
		blocked = now + 15
		local session = h
		Tasks.Add("lag_upload", function()
			local ok, status, retry = pcall(send, false, manual, payload, custom)
			if h ~= session then
				return
			end
			if not ok then
				status = "Request failed"
				retry = 60
			end
			if status ~= "Sent" then
				blocked = os.clock() + math.max(60, retry or 0)
			elseif not manual and not alert then
				lastSend = now
				runs = runCount
				removed = deleted
			end
			ui("info", os.date("%H:%M:%S") .. " • " .. status)
		end)
	end
	Config.OnChange("lag_send", function()
		transmit(true, false)
	end)
	local function tick()
		if S.stop_everything then
			return
		end
		local now = os.clock()
		if S.lag_auto and now - cleanAt >= 60 * S.lag_clean_min then
			clean()
		end
		if not w then
			return
		end
		local alert = false
		if now >= nextSlice and w.n > 0 then
			local period = 60 * S.lag_slice
			nextSlice += period
			if nextSlice <= now then
				nextSlice = now + period
			end
			local m = sample()
			local r = metrics.snapshot(w, now, m)
			metrics.push(h, r)
			w = metrics.window(now, m, w)
			ui("info", string.format("%.1f FPS • p95 %.1f ms", r.fps, r.p95))
			alert = S.lag_floor > 0 and r.fps < S.lag_floor and now >= alertAt
		end
		if
			now - lastSend >= 60 * S.lag_period
			and h.count > 0
			and (S.webhook or (S.lag_url and S.lag_url:match("%S")))
		then
			transmit(false, false)
		elseif alert then
			alertAt = now + 900
			transmit(false, true)
		end
	end
	local function sync()
		if S.lag_enabled and not w then
			lastSend = os.clock()
			nextSlice = lastSend + 60 * S.lag_slice
			runs, removed = registry.runs, registry.removed
			alertAt = 0
			h = metrics.history()
			w = metrics.window(lastSend, sample())
			Connections.Add(
				"lag_frames",
				Services.RunService.RenderStepped:Connect(function(dt)
					if w and State.Active and not S.stop_everything then
						metrics.frame(w, dt, S.lag_stutter, S.lag_freeze)
					end
				end)
			)
			ui("info", "Collecting data")
		elseif not S.lag_enabled and w then
			Connections.Disconnect("lag_frames")
			Tasks.Cancel("lag_upload")
			table.clear(h.rows)
			w, h = nil, nil
			ui("info", "Monitoring disabled")
		end
		if not S.lag_auto and not w then
			Tasks.Cancel("lag_tick")
		elseif not Tasks.Get("lag_tick") then
			Tasks.Add("lag_tick", function()
				while true do
					task.wait(1)
					if not State.Active then
						Connections.Disconnect("lag_frames")
						break
					end
					if not pcall(tick) then
						ui("info", "Sampling failed")
					end
				end
			end)
		end
	end
	Config.Subscribe("lag_slice", function()
		if w then
			nextSlice = w.start + 60 * S.lag_slice
		end
	end)
	Config.Subscribe("lag_enabled", sync)
	Config.Subscribe("lag_auto", function()
		cleanAt = os.clock()
		sync()
	end)
	sync()
	return function(dt)
		if w and not S.stop_everything then
			w.cycle += dt * 1000
			w.calls += 1
			w.cycleMax = math.max(w.cycleMax, dt * 1000)
		end
	end
end
