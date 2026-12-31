const Manager = require("@s/core/manager")
const collect = require("@s/tasks/farm/utils/collect_priority_tokens")
Manager.Add("token_link", function(context)
	return collect(context, "token_link")
end, { "IgnoreTokenLink" })
Manager.EnabledTasks.token_link = true
return nil