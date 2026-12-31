local M = require("@s/core/manager")
local C = require("@s/core/config")
local S = C.State
local State = require("@s/state")
local Field = require("@s/movement/field")
local stars = require("@s/listeners/state").Items.Guiding
local available = require("@s/features/field_available")
local function locate(star)
	local part = if star:IsA("BasePart") then star else star:FindFirstChildWhichIsA("BasePart", true)
	if not part then
		return nil
	end
	local p = part.Position
	local best, dist = nil, math.huge
	for _, zone in Field.FieldSearch do
		if
			p.X >= zone.min.X
			and p.X <= zone.max.X
			and p.Z >= zone.min.Z
			and p.Z <= zone.max.Z
			and math.abs(p.Y - zone.height) < dist
		then
			best, dist = zone.name, math.abs(p.Y - zone.height)
		end
	end
	return best
end
M.Add("guiding", function()
	if not S.guiding then
		return true
	end
	local target
	for star in stars do
		if not star.Parent then
			continue
		end
		local name = locate(star)
		if name and not S.guidingfieldsbl[name] and available(name) then
			target = name
			if name == State.FieldName then
				break
			end
		end
	end
	if not target then
		return true
	end
	Field.Set(target, true, true)
	State.Console.Status(true, "Guiding Star - " .. target)
	return "farm"
end)
local function refresh()
	M.Cancel("guiding", S.guiding, State.Task1, "Cancelled", true)
end
C.Subscribe("guiding", refresh)
refresh()
return nil
