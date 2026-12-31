const Manager = require("@s/core/manager")
const State = require("@s/state")

const Movement = require("@s/movement")
local Settings = require("@s/core/config").State
const Routes = require("@s/movement/pathfinding")
const Pathfind = Routes.Pathfind
const Field = require("@s/movement/field")

local offsets =
	{ Vector3.zero, Vector3.new(10, 0, 0), Vector3.new(-10, 0, 0), Vector3.new(0, 0, 10), Vector3.new(0, 0, -10) }

Manager.Add("move_to_field", function(context)
	const root = State.Root
	const player_pos = root.Position

	const field = State.FieldName
	local pos = State.FieldPosition

	if not field or not pos then
		return false
	end

	if Field.Find(player_pos) == field then
		return true
	end

	if not Movement.GummyLeave() then
		return false
	end

	const origin = context.Origin
	if origin and Field.Find(origin) == field then
		pos = origin
	elseif field == "Coconut Field" then
		pos += Vector3.new(0, 0, -10)
	end

	local route
	if Settings.field_check and State.Task1 and State.Task1.Name == "set_field" and field == Settings.field then
		if not context.FieldRetry then
			route = Routes.GetPath(root.Position, pos, Settings.cannon, Settings.jump_shortcuts)
		end
		if not route then
			-- Rebuild a walking route without a cannon or jump shortcut that failed.
			for _, offset in offsets do
				local goal = pos + offset
				if Field.Find(goal) == field then
					route = Routes.GetPath(root.Position, goal, false, false)
					if route then
						pos = goal
						break
					end
				end
			end
			if not route then
				task.wait(0.25)
				return false
			end
		end
	end
	if not Pathfind(pos, field, route) then
		return false
	end

	return Field.Find(root.Position) == field
end, { "NoField" })

Manager.EnabledTasks.move_to_field = true
return nil
