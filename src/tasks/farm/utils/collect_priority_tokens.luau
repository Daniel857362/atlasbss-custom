-- Use the existing two task slots but share the selection during ordinary field
-- farming. The first eligible task slot can collect either ranked candidate.
-- All special modes retain the previous independent task ordering and filters.
const Manager = require("@s/core/manager")
const State = require("@s/state")
const Items = require("@s/listeners/state").Items
const FarmParticle = require("@s/movement").FarmParticle
const selectLink = require("@s/tasks/farm/utils/select_token_link")
const selectPriority = require("@s/tasks/farm/utils/select_priority_token")

local routine = { set_field = true, follow = true, field_boost = true, field_winds = true, guiding = true, planter_field = true }
return function(context, taskName)
	local field = State.FieldName and Items.Field[State.FieldName]
	if not field then return false end
	local ownLink = taskName == "token_link"
	local main = State.Task1 and State.Task1.Name
	local special = not (main and routine[main]) or (context.FarmSource and context.FarmSource ~= main)
		or context.FieldRetry or context.Gumdrops or context.RbcAdaptive or context.RbcConvert or context.LootOnly or context.LootTreats
		or context.BossGuard or context.Avoid or context.XFlame or context.Precise or context.ComboField
		or context.NoField or context.NoFarm or context.Passive or context.ActiveQuest or context.SkipConvert
	local link, priority
	if not context.IgnoreTokenLink and (ownLink or (not special and Manager.EnabledTasks.token_link)) then
		link = selectLink(context)
	end
	if not context.IgnorePrio and (not ownLink or (not special and Manager.EnabledTasks.prio_token)) then
		priority = selectPriority(context)
	end
	-- Link at equal level retains its old precedence. A higher reachable loot
	-- level wins regardless of distance; the individual selectors check expiry.
	local candidate = if link and (not priority or link.level >= priority.level) then link else priority
	return if candidate then FarmParticle(candidate.pos, 4, candidate.bucket, candidate.id, true) else true
end