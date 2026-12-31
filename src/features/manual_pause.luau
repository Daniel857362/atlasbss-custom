local input = require("@s/services").UserInputService
local state = require("@s/state")
local config = require("@s/core/config").State
local listeners = require("@s/core/listeners")
local movement = {
	[Enum.KeyCode.W] = true,
	[Enum.KeyCode.A] = true,
	[Enum.KeyCode.S] = true,
	[Enum.KeyCode.D] = true,
	[Enum.KeyCode.Space] = true,
}
local held = {}
local deadline = 0
local function pause()
	deadline = os.clock() + 2.5
	state.Context.Cancelled = true
	state.Context.Cancelled2 = true
end
listeners.Add(
	"manualStart",
	input.InputBegan:Connect(function(key, processed)
		if
			key.UserInputType ~= Enum.UserInputType.Keyboard
			or not movement[key.KeyCode]
			or input:GetFocusedTextBox()
			or not config.autofarm
			or not config.manual_pause
		then
			return
		end
		if processed and key.KeyCode ~= Enum.KeyCode.Space then
			return
		end
		held[key.KeyCode] = true
		pause()
	end)
)
listeners.Add(
	"manualStop",
	input.InputEnded:Connect(function(key)
		if held[key.KeyCode] then
			held[key.KeyCode] = nil
			pause()
		end
	end)
)
listeners.Add(
	"manualBlur",
	input.WindowFocusReleased:Connect(function()
		if next(held) then
			table.clear(held)
			pause()
		end
	end)
)
return function()
	return config.stop_everything or (config.manual_pause and (next(held) ~= nil or os.clock() < deadline))
end
