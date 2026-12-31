local Pace = require("@s/core/action_pace")
const StateConfig = require("@s/core/config").State
const State = require("@s/state")
const Stopped = require("@s/movement/walk").Stopped

const Services = require("@s/services")
const UserInputService = Services.UserInputService
const Heartbeat = Services.RunService.Heartbeat
const Player = Services.LocalPlayer

const function is_enabled(): boolean
	return UserInputService.MouseBehavior == Enum.MouseBehavior.LockCenter
end

const function lock_button(): GuiButton?
	local holder = Player.PlayerGui:FindFirstChild("ShiftLockButton")
	local mobile = holder and holder:FindFirstChild("MouseLockLabel")

	if mobile and mobile:IsA("GuiButton") and mobile.Visible then
		return mobile
	else
		const container = Player.PlayerGui:FindFirstChild("ControlGui")
		const frame = container and container:FindFirstChild("BottomLeftControl")
		const button = frame and frame:FindFirstChild("MouseLockLabel")

		if button and button:IsA("ImageButton") then
			return button
		end
	end

	return nil
end

local retryLockAt = 0
local retryOwner
const function ShiftLock(enabled: boolean): boolean
	const smooth = enabled and Pace.ordinary(State, StateConfig, State.Context)
	if not smooth or retryOwner ~= State.Humanoid then
		retryLockAt, retryOwner = 0, State.Humanoid
	end
	if enabled == is_enabled() then
		return true
	end

	if smooth and os.clock() < retryLockAt then
		return false
	end
	const humanoid = State.Humanoid
	local button = lock_button()

	if not button then
		UserSettings().GameSettings.ControlMode = Enum.ControlMode.MouseLockSwitch
		const end_time = os.clock() + 1

		while not button and os.clock() < end_time and Heartbeat:Wait() do
			if Stopped(humanoid) then
				return false
			end

			button = lock_button()
		end
	end

	if button then
		if smooth then
			-- The button lookup can yield. Never toggle a lock already
			-- confirmed, or perform a stale action after respawn/cancel.
			if enabled == is_enabled() then return true end
			if State.Humanoid ~= humanoid or Stopped(humanoid) or os.clock() < retryLockAt then return false end
			if not Pace.allow("shift", nil, nil, State, StateConfig, State.Context) then return false end
			retryLockAt = os.clock() + 0.5
		end
		firesignal(button.MouseButton1Click)
		return true
	end

	return false
end

return {
	ShiftLock = ShiftLock,
}
