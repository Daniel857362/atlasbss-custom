-- Only the last task in the main queue may consume a recovery request.
-- The timer never moves the character or starts a second navigation thread.
local previous, pending
local function reset()
	previous, pending = nil, nil
end
local function check(s, state, actual, frozen)
	local main = state.Task1 and state.Task1.Name
	local sub = state.Task2 and state.Task2.Name
	local ctx = state.Context
	if
		s.stop_everything
		or not s.autofarm
		or not s.field_check
		or not state.Active
		or frozen
		or not state.Root
		or not state.Humanoid
		or state.Humanoid.Health <= 0
	then
		reset()
		return "Paused"
	end
	if
		(main and main ~= "set_field")
		or (sub and sub ~= "move_to_field" and sub ~= "flower")
		or ctx.LootOnly
		or ctx.NoField
		or ctx.BossGuard
		or ctx.Passive
	then
		reset()
		return "Busy / " .. (sub or main or "priority")
	end
	if actual == s.field then
		reset()
		return "Farming / " .. actual
	end
	local p = state.Root.Position
	local old = previous
	previous = { field = s.field, x = p.X, z = p.Z }
	local stalled = old and old.field == s.field and (old.x - p.X) ^ 2 + (old.z - p.Z) ^ 2 < 9
	if sub == "move_to_field" and state.FieldName == s.field and not stalled then
		return "Travel / " .. s.field
	end
	pending = s.field
	if main == "set_field" then
		ctx.Cancelled = true
		ctx.Cancelled2 = true
	end
	return "Retry / " .. s.field
end
local function consume(s, actual)
	local field = pending
	pending = nil
	return field ~= nil
		and field == s.field
		and actual ~= field
		and s.field_check
		and not s.stop_everything
		and s.autofarm
end
return { check = check, consume = consume, reset = reset }
