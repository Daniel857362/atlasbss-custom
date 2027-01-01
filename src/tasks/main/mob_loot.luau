local Manager = require("@s/core/manager")
local S = require("@s/core/config").State
local State = require("@s/state")
local Field = require("@s/movement/field")
local Items = require("@s/listeners/state").Items
local Control = require("@s/features/windy_control")
local MobLoot = require("@s/features/mob_loot")
local Guard = require("@s/features/boss_guard")
local Movement = require("@s/movement")
local RunService = require("@s/services").RunService
local paused = require("@s/features/manual_pause")

local function running(context)
	return State.Root
		and State.Humanoid
		and State.Humanoid.Health > 0
		and not context.Cancelled
		and not paused()
		and not S.stop_everything
end
local function pending(now)
	return Control.loot or MobLoot.Current(now)
end
local function release(loot, now)
	if Items.AwaitDrop == loot then
		Items.AwaitDrop = nil
	end
	if Control.loot == loot then
		Control.loot = nil
	else
		MobLoot.Remove(loot)
	end
	return pending(now) == nil
end
local function distance2(a, b)
	local x, z = a.X - b.X, a.Z - b.Z
	return x * x + z * z
end

Manager.Add("mob_loot", function(context)
	if not running(context) then
		return true
	end
	local now = os.clock()
	if S.windy then
		Control.Transition(Items.WindyMob, Field.Find, now)
	elseif Control.loot then
		Control.Reset()
	end
	local loot = pending(now)
	if not loot then
		Items.AwaitDrop = nil
		return true
	end
	-- Apply walking after the standard player controls, before simulation.
	RunService.PreRender:Wait()
	if not running(context) then
		return true
	end
	now = os.clock()
	if pending(now) ~= loot then
		return false
	end
	if loot.mondo and not (S.mondo and S.mondo_loot) then
		return release(loot, now)
	end
	local outside = loot.field == "None"
	if now >= loot.deadline or (not outside and not Field.FieldNames[loot.field]) then
		return release(loot, now)
	end
	loot.namedLoot = MobLoot.namedLoot
	Control.Capture(loot, Items.Field, Items.TokensIdMap, now)
	local root, humanoid = State.Root, State.Humanoid
	local grounded = humanoid.FloorMaterial ~= Enum.Material.Air
	if not next(loot.records) then
		if now > loot.admitUntil then
			return release(loot, now)
		end
		if loot.kill and now - loot.start > 0.45 then
			-- Keep listening without blocking ordinary movement.
			Items.AwaitDrop = loot
			return true
		end
		-- Give delayed drop events a short admission window before moving on.
		if grounded then
			Control.Step(humanoid, root.Position, root.Position)
		end
		return false
	end
	Items.AwaitDrop = nil
	local here = Field.Find(root.Position) or "None"
	if outside then
		-- No reliable return route outside fields. Only local observations near
		-- the confirmed kill are eligible; never travel to an arbitrary None bucket.
		if here ~= "None" or not loot.origin or distance2(root.Position, loot.origin) > (loot.radius or 35) ^ 2 then
			return release(loot, now)
		end
	else
		Field.Set(loot.field)
	end
	if State.Console then
		State.Console.Status(
			true,
			"Collecting " .. (loot.label or "mob") .. " loot in",
			if outside then "local area" else loot.field
		)
	end
	if not grounded then
		return false
	end
	if here ~= loot.field then
		if now >= loot.nextTravel and State.FieldPosition then
			loot.nextTravel = now + 2
			Movement.Move(State.FieldPosition, loot.field)
		end
		return false
	end
	local function findLoot(pos)
		if outside and loot.origin and distance2(pos, loot.origin) > (loot.radius or 35) ^ 2 then
			return nil
		end
		return Field.Find(pos) or "None"
	end
	local goal, threatened = Control.Escape(root.Position, Items.Avoid, loot.field, findLoot)
	if threatened then
		Control.Step(humanoid, root.Position, goal or root.Position)
		return false
	end
	local guard = if outside then nil else Guard.current(State, Items, S)
	if guard then
		local destination = Guard.destination(guard, root.Position)
		if destination then
			Control.Step(
				humanoid,
				root.Position,
				if Control.SafeRoute(root.Position, destination, Items.Avoid) then destination else root.Position
			)
			return false
		end
	end
	-- Skip blocked or unacknowledged targets in this frame, without deleting game records.
	for attempt = 1, 8 do
		local item, id, distance = Control.LootTarget(loot, root.Position, now, humanoid.WalkSpeed)
		if not item then
			if now > loot.admitUntil and now - (loot.lastTargetAt or loot.start) > 1 then
				return release(loot, now)
			end
			break
		end
		if
			findLoot(item.pos) ~= loot.field
			or not Control.SafeRoute(root.Position, item.pos, Items.Avoid)
			or (guard and Guard.blocked(guard, root.Position, item.pos))
		then
			item.retryAt = now + 0.5
			continue
		end
		if loot.target ~= id or loot.targetRecord ~= item.record then
			loot.target, loot.targetRecord, loot.started, loot.best = id, item.record, now, distance
		elseif distance < loot.best - 1 then
			loot.started, loot.best = now, distance
		end
		loot.lastTargetAt = now
		if distance > 2 and now - loot.started < 1.1 then
			Control.Step(humanoid, root.Position, item.pos)
			return false
		end
		item.attempts = (item.attempts or 0) + 1
		item.abandoned = item.attempts >= 3
		item.retryAt = now + 0.5
		loot.target = nil
	end
	Control.Step(humanoid, root.Position, root.Position)
	-- No automatic local collection acknowledgement and no fallback farming.
	-- Slot #4 is below RBC but above quest/reward/mob/field tasks.
	return false
end)
Manager.EnabledTasks.mob_loot = true
return nil
