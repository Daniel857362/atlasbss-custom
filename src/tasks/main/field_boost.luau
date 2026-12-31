local M = require("@s/core/manager")
local C = require("@s/core/config")
local S = C.State
local State = require("@s/state")
local Field = require("@s/movement/field")
local choose = require("@s/features/boost_field")
M.Add("field_boost", function()
	if not S.boosters_enabled then
		return true
	end
	local name, n = choose(workspace:GetServerTimeNow())
	if not name or n < S.boosters_min then
		return true
	end
	Field.Set(name, true, true)
	State.Console.Status(true, "Farming " .. name .. " (boost x" .. n .. ")")
	return "farm"
end)
local function refresh()
	M.Cancel("field_boost", S.boosters_enabled, State.Task1, "Cancelled", true)
end
C.Subscribe("boosters_enabled", refresh)
refresh()
return nil
