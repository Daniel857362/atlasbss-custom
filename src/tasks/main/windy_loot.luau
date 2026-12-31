local Manager = require("@s/core/manager")
local Config = require("@s/core/config")
local S = Config.State
local State = require("@s/state")
local Field = require("@s/movement/field")
local Items = require("@s/listeners/state").Items
local Control = require("@s/features/windy_control")
local Movement = require("@s/movement")
local paused = require("@s/features/manual_pause")

local function running(context)
	return S.windy
		and State.Root
		and State.Humanoid
		and State.Humanoid.Health > 0
		and not context.Cancelled
		and not paused()
end

Manager.Add("windy_loot", function(context)
	if not running(context) then
		return true
	end
	local now = os.clock()
	Control.Transition(Items.WindyMob, Field.Find, now)
	local loot = Control.loot
	if not loot then
		return true
	end
	if now >= loot.deadline or not Field.FieldNames[loot.field] then
		Control.loot = nil
		return true
	end
	Control.Capture(loot, Items.Field, Items.TokensIdMap, now)
	if not next(loot.records) then
		if now > loot.admitUntil then
			Control.loot = nil
			return true
		end
		-- Wait briefly for late drop events without a pointless return trip.
		if State.Humanoid.FloorMaterial ~= Enum.Material.Air then
			Control.Step(State.Humanoid, State.Root.Position, State.Root.Position)
		end
		return false
	end
	local root, humanoid = State.Root, State.Humanoid
	local here = Field.Find(root.Position)
	Field.Set(loot.field)
	if State.Console then
		State.Console.Status(true, "Collecting Windy Bee loot in", loot.field)
	end

	local grounded = humanoid.FloorMaterial ~= Enum.Material.Air
	if not grounded then
		-- Allow genuine knockback / jumping physics to finish.
		return false
	end
	if here ~= loot.field then
		-- Return even after a knockback or respawn. Route retries are bounded by the loot deadline.
		if now >= loot.nextTravel and State.FieldPosition then
			loot.nextTravel = now + 2
			Movement.Move(State.FieldPosition, loot.field)
		end
		return false
	end
	local goal, threatened = Control.Escape(root.Position, Items.Avoid, loot.field, Field.Find)
	if threatened then
		Control.Step(humanoid, root.Position, goal or root.Position)
		return false
	end
	local item, id, distance = Control.LootTarget(loot, root.Position, now, humanoid.WalkSpeed)
	if item then
		if loot.target ~= id or loot.targetRecord ~= item.record then
			loot.target, loot.targetRecord, loot.started, loot.best = id, item.record, now, distance
		elseif distance < loot.best - 1 then
			loot.started, loot.best = now, distance
		end
		-- A missing collect acknowledgement or blocked path must not loop on a single ID.
		if now - loot.started >= 4 then
			item.retryAt = now + 1.5
			loot.target = nil
			-- If the token never acknowledges a touch, briefly step off and re-approach.
			local offset = if distance <= 2 then Vector3.new(4, 0, 0) else Vector3.zero
			local step = root.Position + offset
			Control.Step(humanoid, root.Position, if Field.Find(step) == loot.field then step else root.Position)
			return false
		end
		if distance <= 2 then
			Control.Step(humanoid, root.Position, root.Position)
		else
			Control.Step(humanoid, root.Position, item.pos)
		end
	else
		Control.Step(humanoid, root.Position, root.Position)
	end
	-- No fallback farm pass: loot stays ahead of every non-menu task until drained.
	return false
end)

local function refresh()
	if not S.windy then
		Control.Reset()
	end
	Manager.Cancel("windy_loot", S.windy, State.Task1, "Cancelled", true)
end
Config.Subscribe("windy", refresh)
refresh()
return nil
