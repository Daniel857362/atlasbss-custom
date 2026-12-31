const Manager = require("@s/core/manager")
const State = require("@s/state")

const Bucket = require("@s/listeners/state").Items.Flame
const StateConfig = require("@s/core/config").State

const GetField = require("@s/listeners/get_item_field")
const CheckRange = require("@s/tasks/farm/utils/check_range")
const Hit = require("@s/tasks/farm/utils/hit")

const GetBuffInfo = require("@s/remotes").GetBuffInfo
const FarmParticle = require("@s/movement").FarmParticle

const Motion = require("@s/core/farm_motion")
const FlameTarget = require("@s/tasks/farm/utils/flame_target")

Manager.Add("flames", function(context)
	if not next(Bucket) then
		Manager.EnabledTasks.flames = nil
		return true
	end

	const field = State.FieldName
	const field_pos = State.FieldPosition
	const field_size = State.FieldSize

	if not field or not field_pos or not field_size then
		return false
	end

	const flame = if StateConfig.flames then GetBuffInfo("Flame Heat") else nil
	local _, scorching

	if StateConfig.scorching then
		_, scorching = GetBuffInfo("Scorching Star Aura")
	end

	if
		(not flame or workspace:GetServerTimeNow() - flame <= 4)
		and (not scorching or StateConfig.scorching_score ~= 0 and scorching >= StateConfig.scorching_score)
	then
		return true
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
