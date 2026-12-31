const Types = require("@s/types")
const State = require("@s/state")
const StateConfig = require("@s/core/config").State
const Tasks = require("@s/core/tasks")

const Services = require("@s/services")
const RunService = Services.RunService
const UserInputService = Services.UserInputService

const ShiftLock = require("@s/movement/face").ShiftLock
const GetBuffInfo = require("@s/remotes").GetBuffInfo
const GetField = require("@s/listeners/get_item_field")

const Items = require("@s/listeners/state").Items
const Bubbles = Items.Bubble
const Balloons = Items.Balloon
const Blooms = Items.Bloom
const Flames = Items.Flame

const DIRECTIONS: { [string]: Vector3? } = {
	North = Vector3.new(0, 0, -1),
	West = Vector3.new(-1, 0, 0),
	South = Vector3.new(0, 0, 1),
	East = Vector3.new(1, 0, 0),
}

const function remove_gyro()
	const gyro = State.Gyro
	if gyro then
		State.Humanoid.AutoRotate = true
		gyro:Destroy()
		State.Gyro = nil
	end
end

local step = require("@s/features/face_step")
local Pace = require("@s/core/action_pace")
local paused = require("@s/features/manual_pause")
const function face()
	local was_locked = false
	local shiftlock_cooldown = 0

	local mouseUntil = 0
	while true do
		local dt = math.min(RunService.Heartbeat:Wait(), 0.05)
		if StateConfig.face_method == "Shift Lock" and (paused() or UserInputService:GetMouseDelta().Magnitude > 1) then
			mouseUntil = os.clock() + 0.55
		end
		if State.Status == "farm" and not paused() then
			State.StopDig = nil
			const smooth = Pace.ordinary(State, StateConfig, State.Context)

			const locked = UserInputService.MouseBehavior == Enum.MouseBehavior.LockCenter
			if was_locked and not locked then
				shiftlock_cooldown = os.clock() + 2
			end
			was_locked = locked

			const field = State.FieldName
			const field_pos = State.FieldPosition

			if not field or not field_pos then
				continue
			end

			const root = State.Root
			const start_pos = root.Position
			local nearest, nearestd

			const bubbles = StateConfig.face_bubbles
			const gbubbles = StateConfig.face_gbubbles

			if bubbles or gbubbles then
				for i, data in Bubbles do
					if not bubbles and not data.Gold then
						continue
					end

					const pos = data.Position

					if GetField(pos, data, Bubbles, i) ~= field then
						continue
					end

					const dx = pos.X - start_pos.X
					const dz = pos.Z - start_pos.Z
					const distance = dx * dx + dz * dz

					if distance > 36 and (not nearestd or distance > nearestd) then
						nearest = pos
						nearestd = distance
					end
				end
			end

			const balloons = StateConfig.face_balloons
			const gballoons = StateConfig.face_gballoons

			if (balloons or gballoons) and GetBuffInfo("Tidal Surge") then
				for i, data in Balloons do
					if not balloons and data.Body.BrickColor.Name ~= "Gold" then
						continue
					end

					const pos = data.Body.Position

					if GetField(pos, data, Balloons, i) ~= field then
						continue
					end

					const dx = pos.X - start_pos.X
					const dz = pos.Z - start_pos.Z
					const distance = dx * dx + dz * dz

					if distance > 25 and (not nearestd or distance > nearestd) then
						nearest = pos
						nearestd = distance
					end
				end
			end

			if StateConfig.face_blooms then
				for i, data in Blooms do
					const pos = data.Position

					if GetField(pos, data, Blooms, i) ~= field then
						continue
					end

					const dx = pos.X - start_pos.X
					const dz = pos.Z - start_pos.Z
					const distance = dx * dx + dz * dz

					if distance > 36 and (not nearestd or distance > nearestd) then
						nearest = pos
						nearestd = distance
					end
				end
			end

			if StateConfig.face_fires then
				if StateConfig.face_refresh then
					local dont_refresh = false
					local flame

					for pos, data in Flames do
						if not data.Active or data.Dark or GetField(pos, data, Flames, pos) ~= field then
							continue
						end

						const timeleft = data.End - os.clock()
						const dx = pos.X - start_pos.X
						const dz = pos.Z - start_pos.Z
						const distance = dx * dx + dz * dz

						if timeleft > 3 and distance < 30 * 30 then
							dont_refresh = true
						end

						if distance > 25 then
							if
								timeleft < 3
								and distance < 30 * 30
								and (not nearestd or not flame or distance < nearestd)
							then
								flame = true
								nearest = pos
								nearestd = distance
							elseif not nearestd or not flame and distance < nearestd then
								flame = nil
								nearest = pos
								nearestd = distance
							end
						end
					end

					if nearest and flame then
						State.StopDig = nil
					else
						State.StopDig = dont_refresh
					end
				else
					for pos, data in Flames do
						if not data.Active or data.Dark or GetField(pos, data, Flames, pos) ~= field then
							continue
						end

						const dx = pos.X - start_pos.X
						const dz = pos.Z - start_pos.Z
						const distance = dx * dx + dz * dz

						if distance > 25 and (not nearestd or distance > nearestd) then
							nearest = pos
							nearestd = distance
						end
					end
				end
			end

			if not nearest and StateConfig.face_center then
				const dx = field_pos.X - start_pos.X
				const dz = field_pos.Z - start_pos.Z
				const distance = dx * dx + dz * dz

				if distance > 36 then
					nearest = field_pos
				end
			end

			if StateConfig.face_method ~= "BodyGyro" then
				remove_gyro()
			end

			if StateConfig.face_method == "BodyGyro" then
				local gyro = State.Gyro
				if not gyro or not gyro.Parent then
					ShiftLock(false)
					gyro = Instance.new("BodyGyro")
					State.Gyro = gyro

					gyro.CFrame = root.CFrame
					gyro.D = 240
					gyro.P = 3200
					gyro.Parent = root
				end
				assert(gyro)

				if nearest or StateConfig.face_direction then
					const target = if nearest
						then nearest
						else start_pos + (DIRECTIONS[StateConfig.face_direction_dir] or assert(DIRECTIONS.North))

					State.Humanoid.AutoRotate = false
					gyro.MaxTorque = Vector3.new(0, math.huge, 0)
					local heading = gyro.CFrame.LookVector
					local dx = target.X - start_pos.X
					local dz = target.Z - start_pos.Z
					if dx * dx + dz * dz > 0.01 then
						local angle = math.atan2(heading.Z * dx - heading.X * dz, heading.X * dx + heading.Z * dz)
						gyro.CFrame = CFrame.Angles(0, step(angle, dt, smooth), 0) * gyro.CFrame.Rotation
					end
				else
					State.Humanoid.AutoRotate = true
					gyro.MaxTorque = Vector3.new(0, 0, 0)
					gyro.CFrame = root.CFrame
				end
			elseif (nearest or StateConfig.face_direction) and os.clock() >= shiftlock_cooldown then
				const direction = if nearest
					then Vector3.new(nearest.X - start_pos.X, 0, nearest.Z - start_pos.Z).Unit
					else DIRECTIONS[StateConfig.face_direction_dir] or assert(DIRECTIONS.North)

				if os.clock() < mouseUntil then
					continue
				end
				if not locked then
					ShiftLock(true)
					if smooth then continue end
				end
				local camera = workspace.CurrentCamera
				if not camera then
					continue
				end
				local cf = camera.CFrame
				local heading = Vector3.new(cf.LookVector.X, 0, cf.LookVector.Z)
				if heading.Magnitude < 0.01 or not (direction.Magnitude > 0) then
					continue
				end
				local angle = math.atan2(heading:Cross(direction).Y, heading:Dot(direction))
				local yaw = step(angle, dt, smooth)
				if math.abs(yaw) > 0.0001 then
					local pivot = camera.Focus.Position
					camera.CFrame = CFrame.new(pivot) * CFrame.Angles(0, yaw, 0) * (cf - pivot)
				end
			end
		else
			if was_locked and (StateConfig.stop_everything or not paused()) then
				ShiftLock(false)
			end
			was_locked = false
			State.StopDig = nil
			remove_gyro()
		end
	end
end

return function(enabled: Types.ConfigValue?)
	if enabled and not Tasks.Get("face") then
		Tasks.Add("face", face)
	elseif
		not enabled
		and not StateConfig.face_balloons
		and not StateConfig.face_gballoons
		and not StateConfig.face_bubbles
		and not StateConfig.face_gbubbles
		and not StateConfig.face_blooms
		and not StateConfig.face_center
		and not StateConfig.face_direction
		and not StateConfig.face_fires
	then
		Tasks.Cancel("face")
		State.StopDig = false
		remove_gyro()
		ShiftLock(false)
	end
end
