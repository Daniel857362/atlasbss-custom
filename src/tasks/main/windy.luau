local Manager = require("@s/core/manager")
local Config = require("@s/core/config")
local S = Config.State
local State = require("@s/state")
local Field = require("@s/movement/field")
local bucket = require("@s/listeners/state").Items.WindyMob
local Movement = require("@s/movement")
local Events = require("@s/remotes").Events
local Listeners = require("@s/core/listeners")
local path = "atlas/_windy_" .. require("@s/services").LocalPlayer.UserId .. ".txt"

local function today()
	return math.floor(workspace:GetServerTimeNow() / 86400)
end
local day, kills = today(), 0
local ok, saved = pcall(readfile, path)
if ok and type(saved) == "string" then
	local d, n = saved:match("^(%d+) (%d+)$")
	if tonumber(d) == day then
		kills = tonumber(n) or 0
	end
end
local function resetDay()
	local d = today()
	if d ~= day then
		day, kills = d, 0
	end
end
local last, loot, travel
local retry = setmetatable({}, { __mode = "k" })
local function kill(data)
	if data.Action ~= "Kill" or (data.MonsterType ~= "Windy Bee" and data.MonsterType ~= "Wild Windy Bee") then
		return
	end
	resetDay()
	kills += data.Amount or 1
	local now = os.clock()
	if
		S.windy
		and last
		and not last.sleeping
		and now - last.at < 8
		and State.Root
		and Field.Find(State.Root.Position) == last.field
	then
		loot = { field = last.field, untilTime = now + 6 }
		retry[last.id] = now + 7
		last, travel = nil, nil
		if State.Task1 and State.Task1.Name == "windy" then
			State.Context.Cancelled = true
		end
	end
	if not pcall(writefile, path, tostring(day) .. " " .. tostring(kills)) then
		warn("Atlas: Windy count is session-only")
	end
end
Listeners.Add("windyKills", Events.ServerMonsterEvent.OnClientEvent:Connect(kill))

local function target(id, sleeping, now)
	if not id.Parent or (retry[id] or 0) > now then
		return
	end
	local part = if id:IsA("BasePart")
		then id
		else id:FindFirstChild("HumanoidRootPart") or id.PrimaryPart or id:FindFirstChild("Head")
	if not part or not part:IsA("BasePart") then
		return
	end
	local level = tonumber(id.Name:match("%d+")) or tonumber(id:GetAttribute("Level"))
	if not level then
		local child = id:FindFirstChild("Level")
		if child and child:IsA("ValueBase") then
			level = tonumber(child.Value)
		end
	end
	if level and (level < S.windy_min or level > S.windy_max) then
		return
	end
	if not sleeping and not level and (S.windy_min > 1 or S.windy_max < 25) then
		return
	end
	if not sleeping then
		local health = id:FindFirstChildOfClass("Humanoid")
		if health and health.Health <= 0 then
			return
		end
	end
	local pos = part.Position
	local field = Field.Find(pos)
	if not field or not Field.FieldNames[field] then
		return
	end
	return { id = id, field = field, pos = pos, sleeping = sleeping, at = now, level = level }
end
local function choose(now)
	local best, dist
	local player = State.Root.Position
	for id in bucket do
		local v = target(id, false, now)
		if v then
			if last and last.id == id then
				return v
			end
			local d = (player - v.pos).Magnitude
			if not dist or d < dist then
				best, dist = v, d
			end
		end
	end
	if best or next(bucket) then
		return best
	end
	local npcs = workspace:FindFirstChild("NPCBees")
	if npcs then
		for _, id in npcs:GetChildren() do
			if (id.Name == "Windy" or id.Name == "Windy Bee") and (id:IsA("BasePart") or id:IsA("Model")) then
				local v = target(id, true, now)
				if v then
					return v
				end
			end
		end
	end
end
local function prepare(ctx, field)
	Field.Set(field)
	ctx.SkipConvert, ctx.SkipSprinklers, ctx.SkipMats, ctx.SkipMask = true, true, true, true
end
Manager.Add("windy", function(ctx)
	if not S.windy or not State.Root then
		return true
	end
	local now = os.clock()
	local here = Field.Find(State.Root.Position)
	if loot and now < loot.untilTime and here == loot.field then
		prepare(ctx, loot.field)
		ctx.LootOnly, ctx.SkipFlower = true, true
		return "farm"
	end
	loot = nil
	resetDay()
	if S.windy_min > S.windy_max or (S.windy_degrade and kills >= S.windy_max_kills) then
		last, travel = nil, nil
		return true
	end
	local v = choose(now)
	if not v then
		travel = nil
		if last and now - last.at > 8 then
			last = nil
		end
		return true
	end
	if here ~= v.field or v.sleeping then
		if not travel or travel.id ~= v.id or travel.field ~= v.field then
			travel = { id = v.id, field = v.field, start = now }
		elseif now - travel.start > 30 then
			retry[v.id] = now + 45
			last, travel = nil, nil
			return true
		end
	else
		travel = nil
	end
	last = v
	prepare(ctx, v.field)
	if State.Console then
		State.Console.Status(true, if v.sleeping then "Seeking Windy Bee in" else "Fighting Windy Bee in", v.field)
	end
	local goal = Vector3.new(v.pos.X, State.FieldPosition.Y, v.pos.Z)
	ctx.Origin = goal
	ctx.Range = if v.sleeping then 8 else 32
	if here == v.field then
		local p = State.Root.Position
		local distance = (p.X - goal.X) ^ 2 + (p.Z - goal.Z) ^ 2
		if v.sleeping and distance <= 16 then
			ctx.SkipFlower = true
			ctx.LootOnly = true
		end
		if distance > (if v.sleeping then 16 else 32 ^ 2) then
			Movement.FarmParticle(goal, if v.sleeping then 3 else 20, if v.sleeping then nil else bucket, v.id)
			return false
		end
	end
	return "farm"
end)
local function refresh()
	last, travel, loot = nil, nil, nil
	Manager.Cancel("windy", S.windy, State.Task1, "Cancelled", true)
end
Config.Subscribe("windy", refresh)
refresh()
return nil
