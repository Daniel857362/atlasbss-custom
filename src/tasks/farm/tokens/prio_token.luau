const Manager = require("@s/core/manager")
const State = require("@s/state")
const StateConfig = require("@s/core/config").State
const Levels = require("@s/utils/token_levels")

const FarmParticle = require("@s/movement").FarmParticle
const CheckRange = require("@s/tasks/farm/utils/check_range")
const Hit = require("@s/tasks/farm/utils/hit")
const GetBuffTile = require("@s/remotes").GetBuffTile

const Items = require("@s/listeners/state").Items
const Bucket = Items.Field
const TokensIdMap = Items.TokensIdMap

Manager.Add("prio_token", function(context)
	const field_name = State.FieldName
	const field = if field_name then Bucket[field_name] else nil

	if not field then
		return false
	end

	const root = State.Root
	const start_pos = root.Position

	const speed = State.Humanoid.WalkSpeed
	const now = os.clock()

	local id_bucket
	local id, nearest, nearestd

	const bucket_sticker = field.Sticker
	for i, pos in bucket_sticker do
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

		id_bucket = bucket_sticker
		id = i
		nearest = pos
		nearestd = distance
	end

	-- Preserve the special RBC / boss-loot behavior. Ordinary farming compares
	-- Sticker's configurable (default 10) level against other reachable loot.
	if nearest and id and (context.RbcAdaptive or context.LootOnly) then
		return FarmParticle(nearest, 4, id_bucket, id, true)
	end
	local bestLevel = if nearest then Levels.get(StateConfig, "Sticker") else 0
	local adaptive = context.RbcAdaptive
	local bestScore = math.huge
	const loot_only = context.LootOnly
	const bucket_prio = field.PriorityToken
	const bucket_items = field.ItemToken

	for i, pos in bucket_prio do
		if bucket_sticker[i] then continue end
		local record = TokensIdMap[i]
		local rank = Levels.rank(StateConfig, record and record.Name, Items.TaskPrioTokens)
		if loot_only and not bucket_items[i] then
			continue
		end

		if not context.IgnoreHeight and math.abs(pos.Y - start_pos.Y) > 6 then
			continue
		end

		const dx = pos.X - start_pos.X
		const dz = pos.Z - start_pos.Z
		const distance = dx * dx + dz * dz

		if
			not adaptive and (rank < bestLevel or (rank == bestLevel and nearestd and (id_bucket == bucket_sticker or distance >= nearestd)))
			or context.XFlame and not CheckRange(pos, context.Origin, context.Range)
			or context.Avoid and Hit(context.Avoid, start_pos, pos)
		then
			continue
		end

		const token = TokensIdMap[i]
		if token and token.End - now - 0.5 < math.sqrt(distance) / speed then
			continue
		end

		if adaptive then
			local count = 0
			for _, other in bucket_prio do
				if (other - pos).Magnitude <= 9 then
					count += 1
				end
				if count >= 6 then
					break
				end
			end
			local score = require("@s/features/rbc_score").token(
				distance,
				speed,
				if token then token.End - now else math.huge,
				0,
				count - 1
			)
			if score >= bestScore then
				continue
			end
			bestScore = score
		end
		bestLevel = rank
		id_bucket = bucket_prio
		id = i
		nearest = pos
		nearestd = distance
	end

	if (not nearest or adaptive) and not context.IgnorePrioBuff and not loot_only then
		const bucket_buff = field.BuffToken
		local nearest_time, buff_dist

		const server_time = workspace:GetServerTimeNow()
		const prio_dist = nearestd

		for i, data in bucket_buff do
			const pos = data.Pos
			if not context.IgnoreHeight and math.abs(pos.Y - start_pos.Y) > 6 then
				continue
			end

			const dx = pos.X - start_pos.X
			const dz = pos.Z - start_pos.Z
			const distance = dx * dx + dz * dz

			if not adaptive and prio_dist and distance >= prio_dist then
				continue
			end

			const tile = GetBuffTile(data.Name)
			const time_left = if tile then (tile.TimerDur - (server_time - tile.TimerStart)) else 0
			const time_left_p = if tile then (time_left / tile.TimerDur) else 0

			if
				time_left > 4
				or nearest_time and time_left_p > nearest_time
				or nearest_time and time_left_p == nearest_time and buff_dist and distance >= buff_dist
				or not CheckRange(pos, context.Origin, context.Range)
				or context.Avoid and Hit(context.Avoid, start_pos, pos)
			then
				continue
			end

			const token = TokensIdMap[i]
			if token and token.End - now - 0.5 < math.sqrt(distance) / speed then
				continue
			end

			if adaptive then
				local score = require("@s/features/rbc_score").token(
					distance,
					speed,
					if token then token.End - now else math.huge,
					1 - time_left_p,
					0
				)
				if score >= bestScore then
					continue
				end
				bestScore = score
			end
			nearest_time = time_left_p
			buff_dist = distance

			id_bucket = bucket_buff
			id = i
			nearest = pos
			nearestd = distance
		end
	end

	return if nearest and id then FarmParticle(nearest, 4, id_bucket, id, true) else true
end, { "IgnorePrio" })

Manager.EnabledTasks.prio_token = true
return nil
