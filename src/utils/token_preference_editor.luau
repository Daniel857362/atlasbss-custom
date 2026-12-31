-- Editor-only preference scale. Legacy gameplay settings remain intact.
-- The v2 key is a durable version marker; 0 in storage means "not entered",
-- not a priority or an enabled/disabled value. No runtime/game consumer.
local Legacy = require("@s/utils/token_levels")
local M = {
	Min = 1,
	Max = 100,
	Unset = 0,
	ReservedCategory = 101,
	Inherit = 0,
	Enabled = 1,
	Disabled = 2,
}

function M.key(name)
	return "priority_token_preference_v2_" .. string.lower(name):gsub("[^%w]+", "_")
end

function M.enabledKey(name)
	return "priority_token_preference_v2_enabled_" .. string.lower(name):gsub("[^%w]+", "_")
end

function M.legacyKey(name)
	return Legacy.key(name)
end

function M.isSpecial(name)
	return name == "Sticker" or name == "Token Link"
end

function M.default(name)
	return if M.isSpecial(name) then 100 else 50
end

function M.isInput(value, special)
	return type(value) == "number"
		and value == value
		and value >= (if special then M.Min else 0)
		and value <= M.Max
		and value % 1 == 0
end

function M.get(config, name)
	local value = config[M.key(name)]
	if M.isInput(value, true) then
		return value
	end
	-- Project the old *displayed* value: a previously unchecked row displayed
	-- zero regardless of its hidden retained number. Unset draft rows begin at 1.
	-- Never scale a stored v2 value, or write back on load/open.
	return math.max(M.Min, Legacy.display(config, name) * 10)
end

function M.enabled(config, name)
	if M.isSpecial(name) then return true end
	local flag = config[M.enabledKey(name)]
	if flag == M.Enabled then return true end
	if flag == M.Disabled then return false end
	-- An unset draft starts enabled, including previously unchecked legacy rows.
	-- Explicit draft Disabled remains off; legacy checkboxes are not changed.
	return true
end

function M.display(config, name)
	if M.enabled(config, name) then
		return M.get(config, name)
	end
	return 0
end

return M