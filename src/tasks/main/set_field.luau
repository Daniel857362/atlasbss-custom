local Watch = require("@s/features/field_check")
const Manager = require("@s/core/manager")
const StateConfig = require("@s/core/config").State
const Field = require("@s/movement/field")
const State = require("@s/state")

Manager.Add("set_field", function(context)
	const field = StateConfig.field

	local retry = StateConfig.field_check and Watch.consume(StateConfig, Field.Find(State.Root.Position))
	if retry then
		context.FieldRetry = true
	end
	if retry or field ~= State.FieldName or (StateConfig.field_check and State.FarmingFieldName ~= field) then
		Field.Set(field, true, true)
	end

	const console = assert(State.Console)
	console.Status(true, `Farming {field}`)
	return "farm"
end)

Manager.EnabledTasks.set_field = true
return nil
