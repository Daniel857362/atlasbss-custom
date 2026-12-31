local Config = require("@s/core/config")
local S = Config.State
local Services = require("@s/services")
local R = require("@s/remotes")
local State = require("@s/state")
local Tasks = require("@s/core/tasks")
local number = require("@s/utils/format").FormatNum
local nectar = require("@s/features/planters").GetNectarHours
local planter = require("@s/features/planters/timer")
local items = require("@s/listeners/state").Items
local honey = Services.LocalPlayer.CoreStats.Honey
local start = honey.Value
local history = { start }
local function count(t)
	if type(t) ~= "table" then
		return "n/a"
	end
	local n = 0
	for _ in t do
		n += 1
	end
	return tostring(n)
end
local function report(graph)
	local d = R.Cache()
	local lines = { "Honey  " .. number(honey.Value) .. "   /   Δ " .. number(honey.Value - start) }
	if graph then
		local lo, hi = math.min(unpack(history)), math.max(unpack(history))
		local bars = { "▁", "▂", "▃", "▄", "▅", "▆", "▇", "█" }
		local row = ""
		for _, v in history do
			row ..= bars[1 + math.floor(7 * (v - lo) / math.max(1, hi - lo))]
		end
		return lines[1] .. "\n" .. row .. "  (1 min/sample)"
	end
	local function add(key, title, fn)
		if S["webhook_" .. key] then
			local ok, v = pcall(fn)
			table.insert(lines, title .. "  " .. (ok and v or "n/a"))
		end
	end
	add("balloon", "Balloon", function()
		return number(d.HiveBalloon and d.HiveBalloon.Pollen or 0)
	end)
	add("nectars", "Nectar", function()
		local a = {}
		for _, n in { "Comforting", "Invigorating", "Motivating", "Refreshing", "Satisfying" } do
			table.insert(a, string.format("%s %.1fh", n, nectar(n)))
		end
		return table.concat(a, ", ")
	end)
	add("planters", "Planters", function()
		local a = {}
		for _, p in R.GetPlanters() do
			table.insert(a, planter(p))
		end
		return #a > 0 and table.concat(a, ", ") or "0"
	end)
	add("items", "Items", function()
		local a = {}
		for _, k in { "Ticket", "MicroConverter", "MagicBean", "Stinger", "Gumdrops", "Glitter", "Glue", "RoyalJelly" } do
			table.insert(a, k .. " " .. number(d.Eggs[k] or 0))
		end
		return table.concat(a, ", ")
	end)
	add("console", "Atlas", function()
		return State.WebhookStatus or State.Status or "Idle"
	end)
	add("quest_done", "Quests completed", function()
		return count(d.Quests.Completed)
	end)
	add("stickers", "Stickers", function()
		return count(d.Stickers.Book) .. " / inbox " .. count(d.Stickers.Inbox)
	end)
	add("beequips", "Beequip case", function()
		return count(d.Beequips.Case)
	end)
	add("drives", "Drives", function()
		local a = {}
		for _, k in { "Red", "Blue", "White", "Glitched" } do
			table.insert(a, k .. " " .. tostring(d.Eggs[k .. "Drive"] or 0))
		end
		return table.concat(a, ", ")
	end)
	add("dappershop", "Dapper shop", function()
		return count(d.DapperShop and d.DapperShop.Offers)
	end)
	table.insert(
		lines,
		"Vicious  "
			.. (items.Vicious and items.Vicious.Field or "—")
			.. "   /   Mondo  "
			.. (items.Mondo and "active" or "—")
	)
	return table.concat(lines, "\n")
end
local function send(graph, test)
	local url = require("@s/integrations/discord_url")(if graph then S.webhook_graph_url else S.webhook_url)
	local ok, result = pcall(function()
		if not url then
			return if graph then "Check Graph Settings URL" else "Check Webhook URL"
		end
		local body = Services.HttpService:JSONEncode({ content = report(graph), allowed_mentions = { parse = {} } })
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
		local now = os.clock()
		if now - sample >= 60 then
			sample = now
			table.insert(history, honey.Value)
			if #history > 30 then
				table.remove(history, 1)
			end
		end
		if now - last >= 60 * math.clamp(tonumber(S.webhook_interval) or 3, 1, 60) then
			last = now
			if S.webhook then
				send(false, false)
			end
			if S.webhook_graph then
				send(true, false)
			end
		end
		task.wait(2)
	end
end)
return nil
