-- Pure display aggregation: only confirmed timers, never local visit backoff.
local M = {}
M.Categories = {
	{ "Ladybug", "ladybug" },
	{ "Rhino Beetle", "beetle" },
	{ "Spider", "spider" },
	{ "Mantis", "mantis" },
	{ "Scorpion", "scorpion" },
	{ "Werewolf", "werewolf" },
}
function M.Minimum(records, mob, available)
	local minimum, unknown = nil, false
	for _, record in records do
		if record.mob == mob and available(record.field) then
			if record.status == "ready" then
				return "ready", 0, false
			elseif
				record.status == "cooldown"
				and type(record.remaining) == "number"
				and record.remaining > 0
				and record.remaining < math.huge
			then
				minimum = if minimum then math.min(minimum, record.remaining) else record.remaining
			else
				unknown = true
			end
		end
	end
	if minimum then
		return "cooldown", minimum, unknown
	end
	return "unknown", nil, unknown
end
function M.Text(records, name, available, format)
	local status, remaining, partial = M.Minimum(records, name, available)
	if status == "ready" then
		return "Ready"
	end
	if status == "unknown" then
		return "Unavailable"
	end
	return (if partial then "Known min " else "") .. format(remaining)
end
-- Boss timer display only: retain the game's wording for valid positive
-- countdowns; a visible invalid or zero timer is not a confirmed Ready state.
function M.BossText(visible, text, parseCountdown)
	if visible == false then
		return "Ready ✅"
	end
	if visible ~= true or type(text) ~= "string" then
		return "Unavailable"
	end
	local cleaned = string.gsub(text, "^[^:0-9]+:%s*", "")
	local remaining = parseCountdown(cleaned)
	if type(remaining) ~= "number" or remaining ~= remaining or remaining <= 0 or remaining >= math.huge then
		return "Unavailable"
	end
	return cleaned
end
return M
