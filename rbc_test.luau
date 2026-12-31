local fs = require("@lune/fs")
local luau = require("@lune/luau")
local modules = {}
local now = 100
local function signal()
	local s = {}
	function s:Connect(fn)
		self.fire = fn
		return {}
	end
	return s
end
local keys = {
	InputBegan = signal(),
	InputEnded = signal(),
	WindowFocusReleased = signal(),
	GetFocusedTextBox = function()
		return nil
	end,
}
local s = {
	manual_pause = true,
	autofarm = true,
	rbc_enabled = true,
	rbc_use_pass = true,
	rbc_preset = "Blue",
	rbc_cog_upgrades = true,
	rbc_adaptive = true,
	rbc_best_blue_field = "Pine",
}
local state = { Context = {} }
local prompt = { Visible = false }
local screen = ""
function prompt:FindFirstChild(name)
	return { Visible = name == screen or name == "StartRoundButton", MouseButton1Click = {} }
end
local gui = {
	NPC = { Visible = false },
	FindFirstChild = function()
		return prompt
	end,
}
local buttonPresses = 0
local function loadModule(path)
	local code = fs.readFile("src/" .. path .. ".luau")
	return luau.load("local require,os,Enum,getconnections=...\n" .. code)(function(k)
		return modules[k:sub(4)]
	end, {
		clock = function()
			return now
		end,
	}, { UserInputType = { Keyboard = 1 }, KeyCode = { Space = 32, W = 87, A = 65, S = 83, D = 68 } }, function()
		return { {
			Function = function()
				buttonPresses += 1
			end,
		} }
	end)
end
local noop = function() end
modules.state = state
modules.services = {
	UserInputService = keys,
	LocalPlayer = { PlayerGui = { ScreenGui = gui } },
	ReplicatedStorage = { Gui = {} },
	WaitWhile = noop,
}
modules["core/config"] = { State = s, Subscribe = noop, GetUpdateEvent = noop }
modules["core/listeners"] = { Add = noop }
local pause = loadModule("features/manual_pause")
modules["features/manual_pause"] = pause
for _, code in { 304, 303, 69, 13 } do
	keys.InputBegan.fire({ KeyCode = code, UserInputType = 1 }, false)
	assert(not pause() and not state.Context.Cancelled)
end
for _, code in { 65, 83, 68, 32 } do
	local k = { KeyCode = code, UserInputType = 1 }
	keys.InputBegan.fire(k, code == 32)
	assert(pause())
	keys.InputEnded.fire(k)
	now += 3
	assert(not pause())
end
local key = { KeyCode = 87, UserInputType = 1 }
keys.InputBegan.fire(key, false)
now += 5
assert(pause() and state.Context.Cancelled and state.Context.Cancelled2)
keys.InputEnded.fire(key)
now += 2.49
assert(pause())
now += 0.02
assert(not pause())
keys.InputBegan.fire(key, true)
assert(not pause())
print("PASS pause hold, release, ignored UI input")
modules["features/rbc_bee_priorities"] = loadModule("features/rbc_bee_priorities")
local score = loadModule("features/rbc_score")
modules["features/rbc_score"] = score
assert(score.token(400, 10, 1, 1, 0) == math.huge)
assert(score.token(100, 10, 10, 1, 0) < score.token(100, 10, 10, 0, 0))
local job
modules["core/manager"] = {
	Cancel = noop,
	EnabledTasks = {},
	Add = function(_, fn)
		job = fn
	end,
}
modules["features/field_available"] = function(f)
	return f == "Pine"
end
modules["movement/field"] = {
	FieldNames = { Pine = true },
	Set = function(f)
		state.field = f
	end,
}
modules.movement = {
	Move = function()
		return true
	end,
}
modules["remotes/secure_call"] = function(fn)
	fn()
end
local events = {}
local calls = {}
local data = { Eggs = { Cog = 10, RoboPass = 0 }, RoboChallenges = {} }
local progress = { { 0 } }
local R = {
	Events = {
		FindFirstChild = function(_, name)
			local sig = signal()
			events[name] = sig
			return {
				IsA = function()
					return true
				end,
				OnClientEvent = sig,
			}
		end,
	},
	Event = setmetatable({}, {
		__index = function(_, k)
			return function(i)
				calls[k] = i
			end
		end,
	}),
	Cache = function()
		return data
	end,
	StatTools = {
		CheckIfRoboBearChallengeRoundIsRunning = function()
			return true
		end,
		GetBeeFile = function(_, x)
			return { Type = if x == 1 then "Basic" else "Digital" }
		end,
	},
	IsPlayerFrozen = function()
		return false
	end,
	QuestProgress = function()
		return progress
	end,
	NPCData = { ["Robo Bear"] = { Model = {
		FindFirstChild = function()
			return {}
		end,
	} } },
	Button = function()
		calls.visit = true
	end,
}
modules.remotes = R
loadModule("tasks/main/rbc")
assert(job({}) == true and not calls.visit)
data.Eggs.RoboPass = 1
job({})
assert(calls.visit)
local q = { Tasks = { { Type = "Collect Pollen", Color = "Blue" } }, Reward = 10 }
data.RoboChallenges.ActiveChallenge = { Round = 1, ActiveQuest = q }
prompt.Visible = true
local function selectScreen(name, opts)
	screen = name .. "SelectScreen"
	events["RoboBear" .. name .. "Select"].fire(opts)
	now += 1
	job({})
end
selectScreen("Quest", { { Tasks = { { Type = "Collect Pollen", Color = "Red" } }, Reward = 10 }, q })
assert(calls.RoboBearQuestSelect == 2)
selectScreen("Bee", { { 1, 1 }, { 2, 2 } })
assert(calls.RoboBearBeeSelect == 2)
-- A submitted choice is not sent again; the next prompt uses edited preset data.
s.rbc_bee_blue_basic = 20
s.rbc_bee_blue_digital = 0
now += 2
job({})
assert(calls.RoboBearBeeSelect == 2)
selectScreen("Bee", { { 1, 1 }, { 2, 2 } })
assert(calls.RoboBearBeeSelect == 1)
selectScreen("Bee", { false, { "not a coordinate", 1 }, { 2, 2 } })
assert(calls.RoboBearBeeSelect == 3)
s.rbc_preset = "Red"
selectScreen("Bee", { { 1, 1 }, { 2, 2 } })
assert(calls.RoboBearBeeSelect == 2)
s.rbc_preset = "Blue"
selectScreen("Upgrade", { { "Blue", 20 }, { "Pollen", 5 } })
assert(calls.RoboBearUpgradeSelect == 2)
now += 2
job({})
assert(buttonPresses == 1)
prompt.Visible = false
events.RoboBearRoundStart.fire({})
local c = {}
assert(job(c) == "farm" and state.field == "Pine" and c.RbcAdaptive)
progress = { { 1 } }
now += 2
job({})
assert(calls.RoboBearRoundEnd == false)
events.RoboBearChallengeEnd.fire({})
prompt.Visible = true
screen = "EndScreen"
now += 2
job({})
assert(buttonPresses == 2)
print("PASS pass check, visit, quest, bee, upgrade budget, round start, field, completion and rewards")
local picked
local function opt(t)
	return {
		Text = t,
		Visible = true,
		IsA = function()
			return true
		end,
		MouseButton1Click = t,
	}
end
local options = {
	Visible = true,
	Option1 = opt("Explain the rules."),
	Option2 = opt("Spend 1 Robo Pass to start Robo Bear's Challenge."),
	Option3 = opt("Cancel"),
}
function options:GetChildren()
	return { self.Option1, self.Option2, self.Option3 }
end
gui.NPC.OptionFrame = options
gui.NPC.TextBox = { Text = "Welcome User" }
modules.services.LocalPlayer.PlayerGui.Camera = { Controllers = {} }
modules.services.RunService = { Heartbeat = {
	Wait = function()
		return true
	end,
} }
local dialog = luau.load("local require,os,getconnections=...\n" .. fs.readFile("src/features/dialog.luau"))(function(k)
	return modules[k:sub(4)]
end, {
	clock = function()
		return now
	end,
}, function(t)
	return { {
		Function = function()
			picked = t
			gui.NPC.Visible = false
		end,
	} }
end)
local function checkDialog(text, allow, want)
	state.Context.Cancelled = false
	gui.NPC.Visible = true
	options.Option2 = opt(text)
	s.rbc_use_pass = allow
	state.RoboDialogUntil = now + 10
	picked = nil
	assert(dialog.Run() and picked == want)
end
checkDialog(options.Option2.Text, false, "Cancel")
checkDialog(options.Option2.Text, true, options.Option2.Text)
checkDialog("Start Round 2 of Robo Bear's Challenge.", false, "Start Round 2 of Robo Bear's Challenge.")
checkDialog("Buy a Robo Pass", true, "Cancel")
print("PASS Robo Bear dialog, owned passes only")
