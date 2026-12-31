const Manager = require("@s/core/manager")
const State = require("@s/state")

const Items = require("@s/listeners/state").Items
const Bucket = Items.Flame

const GetField = require("@s/listeners/get_item_field")
const CheckRange = require("@s/tasks/farm/utils/check_range")
const Hit = require("@s/tasks/farm/utils/hit")

const StateConfig = require("@s/core/config").State
const GetBuffInfo = require("@s/remotes").GetBuffInfo
const FarmParticle = require("@s/movement").FarmParticle

const Motion = require("@s/core/farm_motion")
const FlameTarget = require("@s/tasks/farm/utils/flame_target")

Manager.Add("xflame", function(context)
	const field = State.FieldName
	const field_pos = State.FieldPosition
	const field_size = State.FieldSize

	if not field or not field_pos or not field_size then
		return false
	end

	const _, scorching = GetBuffInfo("Scorching Star Aura")
	if not scorching or StateConfig.scorching_score ~= 0 and scorching > StateConfig.scorching_score then
		return true
	end

	-- Maintain precision if <20s left
	const started, combo = GetBuffInfo("Precision")
	const maintain = started and StateConfig.precise and combo == 10 and workspace:GetServerTimeNow() - started > 40

	if maintain then
		-- Farm Precise Targets
		if Manager.EnabledTasks.precise then
			const bucket = Items.Precise
			const collected = Items.PreciseCollected

			if not next(bucket) then
				Manager.EnabledTasks.precise_avoid = nil
				Manager.EnabledTasks.precise_maintain = nil
				Manager.EnabledTasks.precise = nil
			else
				const speed = State.Humanoid.WalkSpeed
				const start_pos = State.Root.Position

				local id
				local nearest, nearestd

				for i, instance in bucket do
					if instance.Touched or instance.Field ~= field or collected[i] then
						continue
					end

					const pos = instance.Position
					const dx = pos.X - start_pos.X
					const dz = pos.Z - start_pos.Z
					const distance = dx * dx + dz * dz

					if instance.End - os.clock() - 0.5 < math.sqrt(distance) / speed then
						continue
					end

					if nearestd and distance >= nearestd or context.Avoid and Hit(context.Avoid, start_pos, pos) then
						continue
					end

					id = i
					nearest = pos
					nearestd = distance
				end

				if nearest then
					FarmParticle(nearest, 6, bucket, id, nil, true)
					return false
				end
			end
		end

		-- Farm Target Practice Tokens
		const bucket = Items.Field[field]
		if not bucket then
			return false
		end

		const bucket_buff = bucket.BuffToken
		const start_pos = State.Root.Position

		local id
		local nearest, nearestd

		for i, data in bucket_buff do
			const pos = data.Pos
			if data.Name ~= "Precision" or not context.IgnoreHeight and math.abs(pos.Y - start_pos.Y) > 6 then
				continue
			end

			const dx = pos.X - start_pos.X
			const dz = pos.Z - start_pos.Z
			const distance = dx * dx + dz * dz

			if nearestd and distance >= nearestd or context.Avoid and Hit(context.Avoid, start_pos, pos) then
				continue
			end

			id = i
			nearest = pos
			nearestd = distance
		end

		if nearest and not FarmParticle(nearest, 4, bucket_buff, id, true) then
			return true
		end
	end

	const allowed = {}
	const now = os.clock()

	for pos, data in Bucket do
		-- stylua: ignore
		if data.End <= now or GetField(pos, data, Bucket, pos) ~= field
			or not CheckRange(pos, context.Origin, context.Range)
		then
			continue
		end

		allowed[pos] = true
	end

	const smooth = Motion.routine(State, StateConfig, context, true)
	const best_pos = FlameTarget.pick(State, context, allowed, smooth, now, CheckRange, Hit)
	if not best_pos then return true end
	const owner = State.Humanoid
	local function valid()
		return State.Humanoid == owner and State.FieldName == field
			and FlameTarget.liveCoverage(Bucket, best_pos, field, os.clock(), GetField, context, CheckRange)
	end
	return FarmParticle(best_pos, 5, nil, nil, nil, nil, nil, nil, if smooth then valid else nil)
end, { "NoFarm" })
return nil
