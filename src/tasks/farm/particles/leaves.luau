local Pace = require("@s/core/action_pace")
const Manager = require("@s/core/manager")
const State = require("@s/state")

const Bucket = require("@s/listeners/state").Items.Leaves
const StateConfig = require("@s/core/config").State

const FarmParticle = require("@s/movement").FarmParticle
const RunService = require("@s/services").RunService

const CheckOverlap = require("@s/tasks/farm/overlap")
const CheckRange = require("@s/tasks/farm/utils/check_range")

const GetField = require("@s/listeners/get_item_field")
const Hit = require("@s/tasks/farm/utils/hit")

Manager.Add("leaves", function(context)
	if not next(Bucket) then
		Manager.EnabledTasks.leaves = nil
		return true
	end

	-- stylua: ignore start
	const field = State.FieldName
	if not field then return false end
	-- stylua: ignore end

	const root = State.Root
	const start_pos = root.Position

	local id
	local nearest, nearestd
	const smooth = Pace.ordinary(State, StateConfig, context)

	-- stylua: ignore
	const skip_overlap = context.NoFarm or context.Avoid
		or not StateConfig.balloons and not StateConfig.marks

	for i, data in Bucket do
		const pos = i.Position

		if GetField(pos, data, Bucket, i) ~= field then
			continue
		end

		const dx = pos.X - start_pos.X
		const dz = pos.Z - start_pos.Z
		const distance = dx * dx + dz * dz

		const keep = smooth and Pace.same("leaf", Bucket, i)
		if
			nearestd and distance >= nearestd and not keep
			or not CheckRange(pos, context.Origin, context.Range)
			or context.Avoid and Hit(context.Avoid, start_pos, pos)
		then
			continue
		end

		if skip_overlap or CheckOverlap(pos) then
			id = i
			nearest = pos
			nearestd = distance
			if keep then break end
		end
	end

	if not nearest then
		return true
	end

	if smooth and not Pace.allow("leaf", Bucket, id, State, StateConfig, context) then
		return false
	end
	const entry = Bucket[id]
	if not FarmParticle(nearest, 4, Bucket, id) then
		return false
	end

	if smooth then
		const deadline = os.clock() + 0.2
		while id and Bucket[id] == entry and os.clock() < deadline and Pace.ordinary(State, StateConfig, context) do
			RunService.Heartbeat:Wait()
		end
		return not (id and Bucket[id])
	end
	while not context.Cancelled and not context.Cancelled2 and id and Bucket[id] do
		RunService.Heartbeat:Wait()
	end
	return true
end, { "NoFarm" })
return nil
