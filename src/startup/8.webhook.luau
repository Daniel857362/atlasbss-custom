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
local history = { 0 }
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
local function trend()
	local lo, hi = math.min(unpack(history)), math.max(unpack(history))
	local bars = { "▁", "▂", "▃", "▄", "▅", "▆", "▇", "█" }
	local row = ""
	for _, v in history do
		row ..= bars[1 + math.floor(7 * (v - lo) / math.max(1, hi - lo))]
	end
	return row .. " (1 min/sample)"
end
local function report(graph)
	sampleSession()
	return makeReport(S, R.Cache(), base, {
		counts = session.snapshot(),
		gain = State.ReportGain or 0,
		elapsed = State.ReportElapsed or 0,
		number = number,
		trend = trend,
		nectar = nectar,
		planters = R.GetPlanters,
		types = R.EggTypes,
		status = State.WebhookStatus,
		describe = function(p)
			local field = Field.Find(p.Pos) or "?"
			local typ = R.PlanterTypes[p.Type]
			return typ and typ.DisplayName or p.Type, field, Planters.GetNectar(field)
		end,
		blessing = function()
			local _, combo = R.GetBuffInfo("Balloon Blessing")
			return combo
		end,
		offer = function(name)
			local tools = require(Services.ReplicatedStorage.ShopTools.CyclingShopTools)
			return tools.GetBundleInfo(name)
		end,
	}, graph)
end
local function send(graph, test)
	local url = require("@s/integrations/discord_url")(if graph then S.webhook_graph_url else S.webhook_url)
	local ok, result = pcall(function()
		if not url then
			return if graph then "Check Graph Settings URL" else "Check Webhook URL"
		end
		local payload = report(graph)
		if not payload then
			return "No selected data to send"
		end
		local body = Services.HttpService:JSONEncode(payload)
		local res = (request or http_request)({
			Url = url,
			Method = "POST",
			Headers = { ["Content-Type"] = "application/json" },
			Body = body,
		})
		if res.StatusCode >= 200 and res.StatusCode < 300 then
			return "Sent"
		end
		return "HTTP " .. tostring(res.StatusCode)
	end)
	if test and State.Notify then
		State.Notify("Discord", ok and result or "Request failed")
	end
end
Config.OnChange("webhook_test", function()
	task.spawn(send, false, true)
end)
Config.OnChange("webhook_graph_test", function()
	task.spawn(send, true, true)
end)
Tasks.Add("discord_reports", function()
	local last = os.clock()
	local sample = os.clock()
	while true do
		sampleSession()
		local now = os.clock()
		if now - sample >= 60 then
			sample = now
			table.insert(history, State.ReportGain or 0)
			if #history > 30 then
				table.remove(history, 1)
			end
		end
		if now - last >= 60 * math.clamp(tonumber(S.webhook_interval) or 3, 1, 60) then
			last = now
			if S.webhook then
				send(false, false)
			end
			if S.webhook and S.webhook_graph and S.webhook_session then
				send(true, false)
			end
		end
		task.wait(2)
	end
end)
return nil
