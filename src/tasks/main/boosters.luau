local M = require("@s/core/manager")
local C = require("@s/core/config")
local S = C.State
local State = require("@s/state")
local Field = require("@s/movement/field")
local R = require("@s/remotes")
local Toys = require("@s/features/toys")
local choose = require("@s/features/boost_field")
local machines = { "Field Booster", "Blue Field Booster", "Red Field Booster" }
local items = { "Glitter", "Field Dice", "Smooth Dice", "Loaded Dice" }
local used = { dice = 0, glitter = 0 }
local retry = {}
local pending
local settle, scan = 0, 0
local function run(ctx)
	if not S.boosters_enabled then
		return true
	end
	local now = workspace:GetServerTimeNow()
	if now < settle then
		return true
	end
	local data = R.Cache()
	local times = data.PlayerActiveTimes or {}
	if pending then
		if (data.Eggs[pending.key] or 0) < pending.count or (times[pending.name] or 0) > pending.last then
			pending = nil
			settle = now + 3
		elseif now >= pending.deadline then
			State.Console.Log("Boost item unconfirmed, paused until toggle", pending.name)
			pending = nil
			retry.items = math.huge
		end
		return true
	end
	local target, n, left = choose(now)
	if not target or (S.lock_farm_field and target ~= S.field) then
		return true
	end
	local allowed = S.boosters_allowed
	local wanted = math.max(S.boosters_min, S.boosters_wanted)
	if n >= wanted then
		return true
	end
	local required = S.boosters_required
	for _, name in machines do
		local last = data.ToyTimes[name]
		if last and now - last >= 0 and now - last < 900 then
			required = false
		end
		if now < scan or not allowed[name] or now < (retry[name] or 0) then
			continue
		end
		local toy = workspace.Toys:FindFirstChild(name)
		local platform = toy and toy:FindFirstChild("Platform")
		if platform and Toys.GetCooldown(name, toy, data) <= 0 then
			retry[name] = now + 90
			Toys.DoToy(name, { Instance = toy, Position = platform.Position })
			settle = workspace:GetServerTimeNow() + 4
			return false
		end
	end
	if now >= scan then
		scan = now + 5
	end
	if required or retry.items then
		return true
	end
	for _, name in items do
		if not allowed[name] then
			continue
		end
		local glitter = name == "Glitter"
		if not glitter and n > 0 and left < S.boosters_dice_time then
			continue
		end
		local kind = if glitter then "glitter" else "dice"
		local limit = if glitter then S.boosters_glitter_limit else S.boosters_dice_limit
		if used[kind] >= (limit or 0) then
			continue
		end
		local key = string.gsub(name, " ", "")
		local count = data.Eggs[key] or 0
		local last = times[name] or 0
		if count <= 0 or (last > 0 and now - last < (if glitter then 905 else 2)) then
			continue
		end
		if glitter or name == "Loaded Dice" then
			if not State.Root or Field.Find(State.Root.Position) ~= target then
				Field.Set(target, true, true)
				State.Console.Status(true, "Moving for " .. name .. " - " .. target)
				return "farm"
			end
		end
		if ctx.Cancelled or not S.boosters_enabled or not allowed[name] then
			return true
		end
		used[kind] += 1
		pending = { name = name, key = key, count = count, last = last, deadline = now + 12 }
		State.Console.Log("Using", name, used[kind], "/", limit)
		R.Event.PlayerActivesCommand({ Name = name })
		return true
	end
	return true
end
M.Add("boosters", run)
local function refresh()
	scan = 0
	retry.items = nil
	M.Cancel("boosters", S.boosters_enabled, State.Task1, "Cancelled", true)
end
C.Subscribe("boosters_enabled", refresh)
refresh()
return nil
