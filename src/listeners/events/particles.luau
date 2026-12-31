const StateConfig = require("@s/core/config").State
const Items = require("@s/listeners/state").Items
const Listeners = require("@s/core/listeners")

const State = require("@s/state")
const Context = State.Context

const Manager = require("@s/core/manager")
const Motion = require("@s/core/farm_motion")
const FindFieldForWake = require("@s/movement/field").Find
const EnabledTasks = Manager.EnabledTasks
const Cancel = Manager.Cancel
const CancelTask2 = Manager.CancelTask2

const avoid = Items.Avoid
const guiding = Items.Guiding
const fuzz_bombs = Items.Fuzzbomb

const clock = os.clock
const task_delay = task.delay
const disks: { [BasePart]: Vector3? } = {}
const pending: { [Vector3]: number? } = {}
local last_cancel = clock() - 10

const function added(instance: Instance)
	if instance.Name ~= "Guiding Star" and not instance:IsA("BasePart") and not instance:IsA("Folder") then
		return
	end

	const name = instance.Name
	if name == "WarningDisk" then
		if instance:IsA("BasePart") and not disks[instance] then
			const pos = instance.Position
			disks[instance] = pos
			pending[pos] = (pending[pos] or 0) + 1
			const radius = math.max(instance.Size.X, instance.Size.Z) * 0.5 + 4
			avoid[pos] = math.max(avoid[pos] or 0, radius)

			const vicious = Items.Vicious
			local t1 = State.Task1
			if
				t1
				and (t1.Name == "windy" or t1.Name == "windy_loot")
				and State.Root
				and (State.Root.Position - instance.Position).Magnitude < radius + 12
			then
				Context.Cancelled2 = true
			elseif
				vicious
				and State.Task2
				and State.Root
				and (State.Root.Position - instance.Position).Magnitude < radius + 12
			then
				Context.Cancelled2 = true
			elseif instance.Size.X == 10 and State.Status == "farm" then
				const now = clock()
				if now - last_cancel > 1 then
					last_cancel = now
					Context.Cancelled2 = true
				end
			end
		end
	elseif name == "Guiding Star" then
		guiding[instance] = {}
		Cancel("guiding", StateConfig.guiding, State.Task1, "Cancelled", true)
	elseif name == "DustBunnyInstance" and StateConfig.fuzz_bombs and instance:IsA("BasePart") then
		const plane = instance:WaitForChild("Plane", 2)

		if plane and plane:IsA("BasePart") and instance.Parent and Listeners.Get("particles1") then
			fuzz_bombs[instance] = {
				Plane = plane,
			}

			EnabledTasks.fuzz_bombs = true
			if Motion.canWake(State, StateConfig, Manager, Context, "fuzz_bombs", FindFieldForWake(plane.Position), clock()) then
				CancelTask2("fuzz_bombs")
			end
		end
	end
end

const function removed(instance: Instance)
	if instance.Name ~= "Guiding Star" and not instance:IsA("BasePart") and not instance:IsA("Folder") then
		return
	end

	const name = instance.Name
	if name == "WarningDisk" then
		if instance:IsA("BasePart") then
			const pos = disks[instance]
			if not pos then
				return
			end
			disks[instance] = nil
			task_delay(2, function()
				const count = (pending[pos] or 1) - 1
				if count == 0 then
					pending[pos], avoid[pos] = nil, nil
				else
					pending[pos] = count
				end
			end)
		end
	elseif name == "Guiding Star" then
		guiding[instance] = nil
	elseif name == "DustBunnyInstance" then
		fuzz_bombs[instance] = nil
	end
end

const particles = workspace.Particles
Listeners.Add("particles1", particles.ChildAdded:Connect(added))
Listeners.Add("particles2", particles.ChildRemoved:Connect(removed))
for _, particle in particles:GetChildren() do
	if particle.Name == "WarningDisk" or particle.Name == "Guiding Star" then
		added(particle)
	end
end
return nil
