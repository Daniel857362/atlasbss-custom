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
	chart.sample(State.ReportElapsed or 0, State.ReportGain or 0, stats.Pollen.Value / math.max(1, stats.Capacity.Value), mode, R.GetBuffInfo)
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
	}, false)
end
local function send(graph, test)
	local url = require("@s/integrations/discord_url")(if graph then S.webhook_graph_url else S.webhook_url)
	local ok, result = pcall(function()
		if not url then
			return if graph then "Check Graph Settings URL" else "Check Webhook URL"
		end
		local body, mime
		if graph then
			if not S.webhook_session then
				return "Enable Send Session Honey"
			end
			capture()
			local image = chart.render(S.webhook_chart_bag, S.webhook_chart_buffs, S.webhook_chart_activity)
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
			local payload = report()
			if not payload then
				return "No selected data to send"
			end
			body = Services.HttpService:JSONEncode(payload)
			mime = "application/json"
		end
		local res = (request or http_request)({
			Url = url,
			Method = "POST",
			Headers = { ["Content-Type"] = mime },
			Body = body,
		})
		if res.StatusCode >= 200 and res.StatusCode < 300 then
			return "Sent"
		end
		return "HTTP " .. tostring(res.StatusCode)
	end)
	if (test or (graph and (not ok or result ~= "Sent"))) and State.Notify then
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
	while true do
		sampleSession()
		local now = os.clock()
		if now - last >= 60 * math.clamp(tonumber(S.webhook_interval) or 3, 1, 60) then
			last = now
			if S.webhook then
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
		if S.webhook and S.webhook_graph and S.webhook_session then
			if os.clock() - last >= 60 * math.clamp(tonumber(S.webhook_chart_interval) or 60, 1, 120) then
				last = os.clock()
				task.spawn(send, true, false)
			end
		else
			last = os.clock()
		end
		task.wait(5)
	end
end)
return nil
