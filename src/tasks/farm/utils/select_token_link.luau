const State = require("@s/state")

const StateConfig = require("@s/core/config").State
const Levels = require("@s/utils/token_levels")
const CheckRange = require("@s/tasks/farm/utils/check_range")
const Hit = require("@s/tasks/farm/utils/hit")

const Items = require("@s/listeners/state").Items
const Bucket = Items.Field
const TokensIdMap = Items.TokensIdMap

return function(context)
	const field_name = State.FieldName
	const field = if field_name then Bucket[field_name] else nil
	const bucket = if field then field.TokenLink else nil

	if not bucket or Levels.score(StateConfig, "Token Link")==0 then
		return nil
	end

	const root = State.Root
	const start_pos = root.Position

	const speed = State.Humanoid.WalkSpeed
	const now = os.clock()

	local id, nearest
	local nearestd

	for i, pos in bucket do
		if not context.IgnoreHeight and math.abs(pos.Y - start_pos.Y) > 6 then
			continue
		end

		const dx = pos.X - start_pos.X
		const dz = pos.Z - start_pos.Z
		const distance = dx * dx + dz * dz

		if
			nearestd and distance >= nearestd
			or context.XFlame and not CheckRange(pos, context.Origin, context.Range)
			or context.Avoid and Hit(context.Avoid, start_pos, pos)
		then
			continue
		end

		const token = TokensIdMap[i]
		if token and token.End - now - 0.5 < math.sqrt(distance) / speed then
			continue
		end

		id = i
		nearest = pos
		nearestd = distance
	end

	return if nearest and id then { pos = nearest, id = id, bucket = bucket, level = Levels.score(StateConfig, "Token Link") } else nil
end
