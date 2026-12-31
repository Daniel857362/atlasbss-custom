return function(raw)
	if type(raw) ~= "string" then
		return nil
	end
	local url = raw:match("^%s*(.-)%s*$")
	url = url:match("^<(.-)>$") or url
	url = url:gsub("^https://discordapp%.com/", "https://discord.com/")
		:gsub("^https://canary%.discord%.com/", "https://discord.com/")
		:gsub("^https://ptb%.discord%.com/", "https://discord.com/")
	url = url:gsub("/api/v%d+/webhooks/", "/api/webhooks/")
	local base, tail = url:match("^(https://discord%.com/api/webhooks/%d+/[%w_.%-]+)(.*)$")
	if not base then
		return nil
	end
	tail = tail:gsub("^/", "")
	if tail == "" or tail:match("^%?[%w_%%=&.%-]+$") then
		return base .. tail
	end
	return nil
end
