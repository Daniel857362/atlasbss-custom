local Manager = require("@s/core/manager")
local Config = require("@s/core/config")
local S = Config.State
local State = require("@s/state")
local Services = require("@s/services")
local R = require("@s/remotes")
local L = require("@s/core/listeners")
local Score = require("@s/features/rbc_score")
local Field = require("@s/movement/field")
local available = require("@s/features/field_available")
local move = require("@s/movement").Move
local player = Services.LocalPlayer
local gui = player.PlayerGui.ScreenGui
local paused = require("@s/features/manual_pause")
local secureCall = require("@s/remotes/secure_call")
local pending = nil
local nextAction, nextVisit = 0, 0
local boughtRound = nil
local lastStatus = ""
local function status(text)
	if text == lastStatus then
		return
	end
	lastStatus = text
	local update = Config.GetUpdateEvent("rbc_status")
	if update then
		update("RBC: " .. text)
	end
end
local missingEvent = nil
local function listen(name)
	local event = R.Events:FindFirstChild(name)
	if not event or not event:IsA("RemoteEvent") then
		missingEvent = name
		return
	end
	L.Add(
		"atlas" .. name,
		event.OnClientEvent:Connect(function(options)
			if not S.rbc_enabled then
				return
			end
			local now = os.clock()
			pending = { kind = name, options = options }
			if name == "RoboBearChallengeEnd" then
				boughtRound = nil
			end
			nextAction = now + 0.75
			nextVisit = now + 3
			State.RoboDialogUntil = nil
			State.Context.Cancelled = true
			State.Context.Cancelled2 = true
		end)
	)
end
for _, name in
	{
		"RoboBearQuestSelect",
		"RoboBearBeeSelect",
		"RoboBearUpgradeSelect",
		"RoboBearRoundStart",
		"RoboBearRoundEnd",
		"RoboBearChallengeEnd",
	}
do
	listen(name)
end
local function visible(prompt, name)
	local frame = prompt:FindFirstChild(name, true)
	return frame and frame.Visible
end
local function startButton(prompt)
	local button = prompt:FindFirstChild("StartRoundButton", true)
	if not button or not button.Visible then
		return
	end
	for _, conn in getconnections(button.MouseButton1Click) do
		if conn.Function then
			secureCall(conn.Function, Services.ReplicatedStorage.Gui.RoboBearGui)
			return
		end
	end
end
local function choose(prompt, data, round)
	local action = pending
	if not action then
		status("waiting for selection")
		return
	end
	local opts = action.options
	local kind = action.kind
	local index
	if kind == "RoboBearChallengeEnd" and visible(prompt, "EndScreen") then
		status("claiming rewards")
		nextVisit = os.clock() + 8
		startButton(prompt)
		return
	elseif kind == "RoboBearBeeSelect" and visible(prompt, "BeeSelectScreen") then
		if type(opts) ~= "table" then
			status("bee options unavailable")
			return
		end
		index = Score.best(opts, function(pos)
			if type(pos) ~= "table" then
				return nil
			end
			if type(pos[1]) ~= "number" or type(pos[2]) ~= "number" then
				return nil
			end
			local ok, bee = pcall(R.StatTools.GetBeeFile, data, pos[1], pos[2])
			return if ok then Score.bee(bee, S.rbc_preset, S) else nil
		end)
	elseif kind == "RoboBearQuestSelect" and visible(prompt, "QuestSelectScreen") then
		index = Score.best(opts, function(q)
			return Score.quest(q, S, round, available)
		end)
	elseif kind == "RoboBearUpgradeSelect" and visible(prompt, "UpgradeSelectScreen") then
		if S.rbc_cog_upgrades and boughtRound ~= round then
			index = Score.best(opts, function(v)
				if type(v) ~= "table" or type(v[2]) ~= "number" or v[2] > (data.Eggs.Cog or 0) then
					return nil
				end
				local name = string.lower(tostring(v[1]))
				if
					not name:find("cog", 1, true)
					and not name:find(string.lower(S.rbc_preset), 1, true)
					and not name:find("pollen", 1, true)
				then
					return nil
				end
				return 100 - v[2]
			end)
		end
		if not index then
			status("starting round")
			startButton(prompt)
			return
		end
		boughtRound = round
	else
		return
	end
	if index and not action.sent then
		action.sent = true
		status(kind .. " #" .. index)
		R.Event[kind](index)
	end
end
local function openNPC(context, data, challenge)
	if not challenge and (not S.rbc_use_pass or (data.Eggs.RoboPass or 0) < 1) then
		status("no pass / manual start")
		return true
	end
	local npc = R.NPCData["Robo Bear"]
	local model = npc and npc.Model
	local pad = model and model:FindFirstChild("Platform")
	if not pad then
		status("Robo Bear unavailable")
		return true
	end
	if os.clock() < nextVisit then
		return challenge == nil
	end
	nextVisit = os.clock() + 20
	status("visiting Robo Bear")
	if move(pad.Position, "Robo Bear") and not context.Cancelled and not paused() and S.rbc_enabled and S.autofarm then
		State.RoboDialogUntil = os.clock() + 25
		R.Button("NPCs", nil, player, model)
		Services.WaitWhile(function()
			return not context.Cancelled and not gui.NPC.Visible
		end, 4)
	end
	return false
end
local function farm(context, data, challenge)
	local quest = challenge.ActiveQuest
	if not quest or not quest.Tasks or #quest.Tasks == 0 then
		status("waiting for quest")
		return false
	end
	local progress = R.QuestProgress(quest.Tasks, data, nil, nil)
	local remaining = 0
	local target = nil
	local convert = false
	for i, t in quest.Tasks do
		if progress[i] and progress[i][1] >= 1 then
			continue
		end
		remaining += 1
		if string.find(t.Type or "", "Convert") then
			convert = true
			continue
		end
		if not target or t.Zone or (not target.Zone and t.Color) then
			target = t
		end
	end
	if remaining == 0 then
		status("round complete")
		if os.clock() >= nextAction then
			nextAction = os.clock() + 5
			R.Event.RoboBearRoundEnd(false)
		end
		return false
	end
	local color = target and target.Color
	if color ~= "Red" and color ~= "White" and color ~= "Blue" then
		color = S.rbc_preset
	end
	local f = target and target.Zone
	if not f or not available(f) then
		f = S["rbc_best_" .. string.lower(color) .. "_field"]
	end
	if not f or not available(f) then
		local fields = if color == "Blue"
			then Field.ListBlue()
			elseif color == "Red" then Field.ListRed()
			else Field.ListWhite()
		f = S.field
		for i = #fields, 1, -1 do
			if available(fields[i]) then
				f = fields[i]
				break
			end
		end
	end
	if not Field.FieldNames[f] then
		status("select a field")
		return false
	end
	Field.Set(f, true, true)
	context.RbcAdaptive = S.rbc_adaptive
	context.RbcConvert = convert and not target and require("@s/features/instant_convert").GetBagPercentage() >= 20
	if target and target.Type == "Collect Goo" and S.rbc_goo_method == "Gumdrops" then
		context.Gumdrops = true
		Manager.EnabledTasks.materials = true
	end
	status("round " .. tostring(challenge.Round) .. " / " .. f)
	return "farm"
end
Manager.Add("rbc", function(context)
	if not S.rbc_enabled then
		return true
	end
	if missingEvent then
		status("missing " .. missingEvent)
		return true
	end
	local data = R.Cache()
	local challenge = data.RoboChallenges and data.RoboChallenges.ActiveChallenge
	local round = challenge and challenge.Round or 0
	local prompt = gui:FindFirstChild("RoboBearPrompt")
	if S.rbc_disable_at_round and challenge and round >= S.rbc_disable_at_round_min then
		Config.Set("rbc_enabled", false)
		return false
	end
	if gui.NPC.Visible then
		return false
	end
	if prompt and prompt.Visible then
		if os.clock() >= nextAction then
			nextAction = os.clock() + 1.5
			choose(prompt, data, round)
		end
		return false
	end
	if challenge and R.StatTools.CheckIfRoboBearChallengeRoundIsRunning(data) then
		if R.IsPlayerFrozen() then
			return false
		end
		return farm(context, data, challenge)
	end
	if R.IsPlayerFrozen() then
		return false
	end
	return openNPC(context, data, challenge)
end)
local function refresh()
	pending = nil
	nextVisit = 0
	State.RoboDialogUntil = nil
	Manager.Cancel("rbc", S.rbc_enabled, State.Task1, "Cancelled", true)
	status(if S.rbc_enabled then "ready" else "off")
end
Config.Subscribe("rbc_enabled", refresh)
refresh()
return nil
