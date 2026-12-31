const Manager = require("@s/core/manager")
const State = require("@s/state")

const Bucket = require("@s/listeners/state").Items.Lob
const Lobs = require("@s/utils/constants/lobs")

const WaitWhile = require("@s/services").WaitWhile
const FarmParticle = require("@s/movement").FarmParticle
const StateConfig = require("@s/core/config").Values

const GetField = require("@s/listeners/get_item_field")
const CheckRange = require("@s/tasks/farm/utils/check_range")
const Hit = require("@s/tasks/farm/utils/hit")

const id_to_name: { [string]: string? } = {}
for _, lob in Lobs do
	local key = lob.Name:gsub(" ", "_"):lower()
	local n = string.match(lob.Icon, "%d+")
	if n and not id_to_name[n] then
		id_to_name[lob.Icon] = key
		id_to_name[n] = key
	end
end

Manager.Add("lobs", function(context)
	if
		not StateConfig.lobs
		or (
			not StateConfig.lob_bounce
			and StateConfig.quest_enabled
			and StateConfig.quest_bounces
			and State.QuestBounce
		)
	then
		table.clear(Bucket)
	end
	if not next(Bucket) then
		Manager.EnabledTasks.lobs = nil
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
	local best_prio = -1

	for i, data in Bucket do
		if os.clock() < data.Ready or os.clock() >= data.Expires then
			continue
		end
		const name = if data.Icon
			then id_to_name[data.Icon] or id_to_name[string.match(data.Icon, "%d+") or ""]
			else nil
		if name and not StateConfig[`lobs_{name}`] then
			Bucket[i] = nil
			continue
		end

		if data.Segments then
			for _, seg in data.Segments do
				if seg.Until > os.clock() then
					if data.Pos ~= seg.Pos then
						data.Pos = seg.Pos
						data.Field = nil
					end
					break
				end
			end
		end
		const pos = data.Pos

		if GetField(pos, data, Bucket, i) ~= field then
			continue
		end

		const raw_prio = if name then StateConfig[`lobs_{name}_prio`] else 0
		const prio = if type(raw_prio) == "number" then raw_prio else 0

		const dx = pos.X - start_pos.X
		const dz = pos.Z - start_pos.Z
		const distance = dx * dx + dz * dz

		if
			prio < best_prio
			or (prio == best_prio and nearestd and distance >= nearestd)
			or not CheckRange(pos, context.Origin, context.Range)
			or context.Avoid and Hit(context.Avoid, start_pos, pos)
		then
			continue
		end

		id = i
		nearest = pos
		best_prio = prio
		nearestd = distance
	end

	if nearest and id then
		local chosen = Bucket[id]
		if not FarmParticle(nearest, 4, Bucket, id) then
			return false
		end

		WaitWhile(function()
			return not context.Cancelled
				and not context.Cancelled2
				and id ~= nil
				and Bucket[id] == chosen
				and os.clock() < chosen.Expires
		end, 4)
	end

	return not context.Cancelled and not context.Cancelled2
end, { "NoFarm" })
return nil
