-- Smooth ordinary farming only. Never gate special jobs, rare/priority
-- tokens, conversion, or movement/safety handlers.
local paused = require("@s/features/manual_pause")
local Pace = {}
local ActionBurstLimit = 2
local MinDelay = 0.3
local MaxDelay = 0.5
local active = {}
local owner, field
local count, readyAt = 0, 0

local function reset(nextOwner, nextField)
	owner, field = nextOwner, nextField
	table.clear(active)
	count, readyAt = 0, 0
end

function Pace.ordinary(state, settings, context)
	context = context or state.Context
	local humanoid = state.Humanoid
	local task1 = state.Task1
	local enabled = state.Active and settings.autofarm and not settings.stop_everything
		and humanoid and humanoid.Health > 0 and not paused()
		and task1 and task1.Name == "set_field" and context.FarmSource == "set_field"
		and not (state.Task2 and state.Task2.Name == "convert")
		and not context.XFlame and not context.Precise and not context.ComboField and not context.Gumdrops
		and not context.Cancelled and not context.Cancelled2
		and not context.ActiveQuest and not context.NoField and not context.NoFarm
		and not context.LootOnly and not context.LootTreats and not context.RbcAdaptive
		and not context.RbcConvert and not context.BossGuard and not context.Avoid
		and not context.Passive and not context.SkipConvert and not context.FieldRetry
		and not context.IgnorePrio and not context.IgnorePrioBuff and not context.IgnoreTokenLink
	if not enabled then
		reset(nil, nil)
		return false
	end
	if owner ~= humanoid or field ~= state.FieldName then
		reset(humanoid, state.FieldName)
	end
	return true
end

function Pace.same(kind, bucket, key, identity)
	local last = active[kind]
	return last ~= nil and last.bucket == bucket and last.key == key
		and bucket[key] ~= nil and last.entry == bucket[key]
		and last.identity == identity
end

-- Returns false after a short yielding slice, so the existing scheduler can
-- re-evaluate all candidates and higher priorities rather than act on an old
-- selection. Call only when ordinary() was true immediately before selection.
function Pace.allow(kind, bucket, key, state, settings, context, identity)
	if not Pace.ordinary(state, settings, context) then return false end
	if bucket then
		if not key or bucket[key] == nil then return false end
		if Pace.same(kind, bucket, key, identity) then return true end
	end
	local remaining = readyAt - os.clock()
	if remaining > 0 then
		task.wait(math.min(0.03, remaining))
		return false
	end
	if bucket then
		active[kind] = { bucket = bucket, key = key, entry = bucket[key], identity = identity }
	end
	count += 1
	if count >= ActionBurstLimit then
		count = 0
		readyAt = os.clock() + math.random(math.round(MinDelay * 1000), math.round(MaxDelay * 1000)) / 1000
	end
	return true
end

return Pace
