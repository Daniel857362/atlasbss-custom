local Config = require("@s/core/config")
local S = Config.State
local Services = require("@s/services")
local R = require("@s/remotes")
local State = require("@s/state")
local Tasks = require("@s/core/tasks")
local number = require("@s/utils/format").FormatNum
local nectar = require("@s/features/planters").GetNectarHours
local Planters = require("@s/features/planters")
local Field = require("@s/movement/field")
local makeReport = require("@s/integrations/discord_report")
local base = table.clone(R.Cache().Eggs or {})
local newChart = require("@s/integrations/farm_chart")
local paused = require("@s/features/manual_pause")
local chart = newChart(number, require("@s/utils/format").FormatTime)
local BuffTile = require(Services.ReplicatedStorage.Gui.TileDisplay.BuffTile)
local function readBuff(name)
	local tile = BuffTile.GetBuffTile(name)
	if not tile and name == "Bear Morph" then
		for _, bear in { "Brown", "Black", "Polar", "Panda", "Gummy", "Mother", "Science" } do
			tile = BuffTile.GetBuffTile(bear .. " Bear Morph")
			if tile then
				break
			end
		end
	elseif not tile and name == "Guiding Star Aura" then
		tile = BuffTile.GetBuffTile("Guiding Star Aura+")
	end
	if not tile then
		return nil
	end
	local remaining
	if tile.TimerStart and tile.TimerDur and tile.TimerDur > 0 then
		remaining = tile.TimerStart + tile.TimerDur - workspace:GetServerTimeNow()
		if remaining <= 0 then
			return nil
		end
	end
	return true, tile.Combo, remaining, tile.TimerDur
end
local function details()
	local info = { balloon = S.webhook_balloon }
	if S.webhook_chart_buffs and S.webhook_nectars then
		local values = {}
		for i, key in { "Comforting", "Motivating", "Satisfying", "Refreshing", "Invigorating" } do
			values[i] = nectar(key)
		end
		info.nectars = values
	end
	if S.webhook_chart_buffs and S.webhook_planters then
		local list = {}
		for _, p in R.GetPlanters() do
			local typ = R.PlanterTypes[p.Type]
			table.insert(list, {
				name = typ and typ.DisplayName or p.Type,
				field = Field.Find(p.Pos) or "?",
				percent = math.floor(p.GrowthPercent * 100),
			})
			if #list == 3 then
				break
			end
		end
		info.planters = list
	end
	return info
end
local function capture()
	local stats = Services.LocalPlayer.CoreStats
	local mode = 3
	if S.autofarm and not paused() then
		if State.Task2 and State.Task2.Name == "convert" then
			mode = 2
		elseif State.Root and State.FieldName and Field.Find(State.Root.Position) == State.FieldName then
			mode = 1
		end
	end
	chart.sample(
		State.ReportElapsed or 0,
		State.ReportGain or 0,
		stats.Pollen.Value / math.max(1, stats.Capacity.Value),
		mode,
		readBuff
	)
end
local newSession = require("@s/integrations/session_counts")
local session = newSession(R.QuestData)
local event = R.Events:FindFirstChild("ServerQuestEvent")
if event and event:IsA("RemoteEvent") then
	require("@s/core/listeners").Add(
		"discordQuestCounts",
		event.OnClientEvent:Connect(function(action, names)
			if action == "Complete" then
				session.finish(names)
			end
		end)
	)
end
local function sampleSession()
	local data = R.Cache()
	if not data then
		return
	end
	local ok, files = pcall(function()
		local beequips = require(Services.ReplicatedStorage.Beequips)
		return beequips.GetFilesForPlayerStats(data)
	end)
	session.sample(data, if ok then files else nil)
end
sampleSession()
local function report()
	sampleSession()
	return makeReport(S, R.Cache(), base, {
		counts = session.snapshot(),
		gain = State.ReportGain or 0,
		elapsed = State.ReportElapsed or 0,
		number = number,

		nectar = nectar,
		planters = R.GetPlanters,
		types = R.EggTypes,
		status = State.WebhookStatus,
		describe = function(p)
			local field = Field.Find(p.Pos) or "?"
			local typ = R.PlanterTypes[p.Type]
			return typ and typ.DisplayName or p.Type, field, Planters.GetNectar(field), typ and typ.MaxGrowth
		end,
		blessing = function()
			local _, combo = R.GetBuffInfo("Balloon Blessing")
			return combo
		end,
		offer = function(name)
			local tools = require(Services.ReplicatedStorage.ShopTools.CyclingShopTools)
			return tools.GetBundleInfo(name)
		end,
	}, false)
end
local emoji = require("@s/integrations/discord_icons")
local function send(graph, test, analytics, customUrl)
	local url =
		require("@s/integrations/discord_url")(customUrl or (if graph then S.webhook_graph_url else S.webhook_url))
	local retry = 0
	local ok, result = pcall(function()
		if not url then
			return if graph then "Check Graph Settings URL" else "Check Webhook URL"
		end
		local body, mime, fallback
		if analytics then
			if S.ui_language == "Русский" then
				require("@s/integrations/discord_ru")(analytics)
			end
			body = Services.HttpService:JSONEncode(analytics)
			mime = "application/json"
		elseif graph then
			if not S.webhook_session then
				return "Enable Send Session Honey"
			end
			capture()
			local okDetails, info = pcall(details)
			local image = chart.render(
				S.webhook_chart_bag,
				S.webhook_chart_buffs,
				S.webhook_chart_activity,
				if okDetails then info else nil
			)
			local boundary = "Atlas" .. Services.HttpService:GenerateGUID(false)
			mime = "multipart/form-data; boundary=" .. boundary
			body = "--"
				.. boundary
				.. '\r\nContent-Disposition: form-data; name="files[0]"; filename="Atlas.png"\r\nContent-Type: image/png\r\n\r\n'
				.. image
				.. "\r\n--"
				.. boundary
				.. "--\r\n"
		else
			local payload, garden = report()
			if not payload then
				return "No selected data to send"
			end
			local original = {}
			for i, f in payload.embeds[1].fields do
				original[i] = table.clone(f)
			end
			if S.ui_language == "Русский" then
				require("@s/integrations/discord_ru")(payload)
			end
			if emoji and readfile then
				local ok, raw = pcall(readfile, "atlas-emoji-ids.txt")
				if ok then
					pcall(emoji.apply, payload, garden, original, emoji.parse(raw))
				end
			end
			local built, upload, contentType =
				pcall(require("@s/integrations/discord_garden"), payload, garden, Services.HttpService)
			if built and upload then
				body, mime, fallback = upload, contentType, payload
			else
				body = Services.HttpService:JSONEncode(payload)
				mime = "application/json"
			end
		end
		if S.stop_everything and not test then
			return "Paused"
		end
		local res = (request or http_request)({
			Url = url,
			Method = "POST",
			Headers = { ["Content-Type"] = mime },
			Body = body,
		})
		if
			fallback
			and (res.StatusCode == 400 or res.StatusCode == 413 or res.StatusCode == 415)
			and (test or not S.stop_everything)
		then
			res = (request or http_request)({
				Url = url,
				Method = "POST",
				Headers = { ["Content-Type"] = "application/json" },
				Body = Services.HttpService:JSONEncode(fallback),
			})
		end
		if res.StatusCode == 429 then
			retry =
				math.max(60, tonumber(res.Headers and (res.Headers["Retry-After"] or res.Headers["retry-after"])) or 0)
			local decoded, data = pcall(function()
				return Services.HttpService:JSONDecode(res.Body)
			end)
			if decoded and type(data) == "table" then
				retry = math.max(retry, tonumber(data.retry_after) or 0)
			end
		end
		if res.StatusCode >= 200 and res.StatusCode < 300 then
			return "Sent"
		end
		return "HTTP " .. tostring(res.StatusCode)
	end)
	if (test or (graph and (not ok or result ~= "Sent"))) and State.Notify then
		State.Notify("Discord", ok and result or "Request failed")
	end
	return if ok then result else "Request failed", retry
end

Config.OnChange("webhook_test", function()
	task.spawn(send, false, true)
end)
Config.OnChange("webhook_graph_test", function()
	task.spawn(send, true, true)
end)
local perf = require("@s/features/lag_monitor")(send)
Tasks.Add("discord_reports", function()
	local last = os.clock()
	while true do
		local started = os.clock()
		sampleSession()
		perf(os.clock() - started)
		local now = os.clock()
		if now - last >= 60 * math.clamp(tonumber(S.webhook_interval) or 3, 1, 60) then
			last = now
			if S.webhook and not S.stop_everything then
				send(false, false)
			end
		end
		task.wait(2)
	end
end)
Tasks.Add("atlas_chart", function()
	local last = os.clock()
	while true do
		pcall(capture)
		if not S.stop_everything and S.webhook and S.webhook_graph and S.webhook_session then
			if os.clock() - last >= 60 * math.clamp(tonumber(S.webhook_chart_interval) or 60, 1, 120) then
				last = os.clock()
				task.spawn(send, true, false)
			end
		else
			last = os.clock()
		end
		task.wait(if S.webhook_chart_buffs then 1 else 5)
	end
end)
return nil
