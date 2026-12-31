-- Only interrupt replaceable routine farm work for a newly observed, reachable
-- priority token. No extra movement worker; the next scheduler pass reselects.
local replaceable = { token = true, clouds = true, fuzz_bombs = true, leaves = true, flower = true }

return function(state, config, manager, field, pos, duration, name, actualField, manualPaused)
	local context = state.Context
	local task1, task2 = state.Task1, state.Task2
	local root, humanoid = state.Root, state.Humanoid
	if not state.Active or not config.autofarm or config.stop_everything or manualPaused
		or not task1 or task1.Name ~= "set_field" or context.FarmSource ~= "set_field"
		or not task2 or not replaceable[task2.Name]
		or not root or not humanoid or humanoid.Health <= 0 or humanoid.WalkSpeed <= 0
		or field ~= state.FieldName or field ~= actualField or field == "None"
		or context.Cancelled or context.Cancelled2 or context.Avoid or context.BossGuard
		or context.NoField or context.NoFarm or context.XFlame or context.Precise or context.ComboField
		or context.ActiveQuest or context.RbcAdaptive or context.RbcConvert or context.Passive
		or context.LootOnly or context.LootTreats or context.SkipConvert or context.FieldRetry
		or (name == "token_link" and context.IgnoreTokenLink)
		or (name == "prio_token" and context.IgnorePrio)
	then
		return false
	end
	local priority = manager.Priorities[name]
	if not manager.EnabledTasks[name] or not priority or priority >= (context.Priority or task2.Priority) then
		return false
	end
	local from = root.Position
	if not context.IgnoreHeight and math.abs(pos.Y - from.Y) > 6 then return false end
	if context.Origin and context.Range then
		local ox, oz = pos.X - context.Origin.X, pos.Z - context.Origin.Z
		if ox * ox + oz * oz > context.Range * context.Range then return false end
	end
	local dx, dz = pos.X - from.X, pos.Z - from.Z
	return type(duration) == "number" and duration - 0.5 >= math.sqrt(dx * dx + dz * dz) / humanoid.WalkSpeed
end