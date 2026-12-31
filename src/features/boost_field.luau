local Field = require("@s/movement/field")
local S = require("@s/core/config").State
local R = require("@s/remotes")
local available = require("@s/features/field_available")
local function choose(now)
	local best, level, left = nil, 0, 0
	local fallback
	for name in Field.FieldNames do
		if S.boosters_fields_bl[name] then
			continue
		end
		local tile = R.GetBuffTile(name .. " Boost")
		local seconds = if tile and tile.TimerStart and tile.TimerDur then tile.TimerStart + tile.TimerDur - now else 0
		local n = if seconds > 0 then tile.Combo or 1 else 0
		if (n > 0 or not fallback or name == S.field) and available(name) then
			if not fallback or name == S.field then
				fallback = name
			end
			if n > level or (n > 0 and n == level and (seconds > left or (seconds == left and name == S.field))) then
				best, level, left = name, n, seconds
			end
		end
	end
	return best or fallback, level, left
end
return choose
