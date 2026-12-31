local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")
local V, C = roblox.Vector3, roblox.CFrame
local pos = V.new(12, 0, 0)
local zero = V.new(0, 0, 0)
local config = {}
local input = {
	MouseBehavior = 1,
	GetMouseDelta = function()
		return zero
	end,
}
local heartbeat = {
	Wait = function()
		return coroutine.yield()
	end,
}
local camera = { Focus = C.new(), CFrame = C.new(0, 0, 12) }
local state =
	{ Root = { Position = zero, CFrame = C.new() }, Status = "farm", FieldName = "test", FieldPosition = pos, Humanoid = {} }
local items = {
	Bubble = { { Position = pos, Gold = true } },
	Balloon = { { Body = { Position = pos, BrickColor = { Name = "Gold" } } } },
	Bloom = { { Position = pos } },
	Flame = { [pos] = { Active = true, End = os.clock() + 2 } },
}
local run
local modules = {
	["@s/state"] = state,
	["@s/core/config"] = { State = config },
	["@s/core/tasks"] = {
		Get = function()
			return nil
		end,
		Add = function(_, fn)
			run = fn
		end,
	},
	["@s/services"] = { RunService = { Heartbeat = heartbeat }, UserInputService = input },
	["@s/movement/face"] = {
		ShiftLock = function()
			return true
		end,
	},
	["@s/remotes"] = {
		GetBuffInfo = function()
			return true
		end,
	},
	["@s/listeners/get_item_field"] = function()
		return "test"
	end,
	["@s/listeners/state"] = { Items = items },
	["@s/features/manual_pause"] = function()
		return false
	end,
	["@s/core/action_pace"] = { ordinary = function() return false end },
	["@s/features/face_step"] = luau.load(fs.readFile("src/features/face_step.luau"))(),
}
local toggle = luau.load(
	"local require,Vector3,CFrame,Instance,Enum,workspace=...\n" .. fs.readFile("src/features/face.luau")
)(
	function(k)
		return modules[k]
	end,
	V,
	C,
	{
		new = function()
			return {}
		end,
	},
	{ MouseBehavior = { LockCenter = 1 } },
	{ CurrentCamera = camera }
)
toggle(true)
for _, method in { "Shift Lock", "BodyGyro" } do
	for _, target in
		{ "bubbles", "gbubbles", "balloons", "gballoons", "blooms", "center", "direction", "fires", "refresh", "all" }
	do
		table.clear(config)
		config.face_method = method
		config.face_direction_dir = "East"
		config["face_" .. target] = true
		if target == "refresh" then
			config.face_fires = true
		end
		if target == "all" then
			for _, key in { "bubbles", "balloons", "blooms", "center", "direction", "fires" } do
				config["face_" .. key] = true
			end
		end
		state.Gyro = nil
		camera.CFrame = C.new(0, 0, 12)
		local step = coroutine.wrap(run)
		step()
		step(1 / 60)
		local cf = if method == "Shift Lock" then camera.CFrame else state.Gyro.CFrame
		assert(cf.LookVector.X > 0 and cf.LookVector.X < 0.035, method .. target .. tostring(cf.LookVector))
		assert(math.abs(camera.CFrame.Position.Magnitude - 12) < 0.001)
	end
	print("PASS " .. method .. " 10 target combinations")
end
