const Manager = require("@s/core/manager")
const collect = require("@s/tasks/farm/utils/collect_priority_tokens")
Manager.Add("prio_token", function(context)
	return collect(context, "prio_token")
end, { "IgnorePrio" })
Manager.EnabledTasks.prio_token = true
return nil