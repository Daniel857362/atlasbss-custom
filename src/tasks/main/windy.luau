local Manager = require("@s/core/manager")
local Config = require("@s/core/config")
local S = Config.State
local State = require("@s/state")
local Field = require("@s/movement/field")
local Items = require("@s/listeners/state").Items
local bucket = Items.WindyMob
local Movement = require("@s/movement")
local Walk = require("@s/movement/walk")
local Control = require("@s/features/windy_control")
local paused = require("@s/features/manual_pause")
local Events = require("@s/remotes").Events
local Listeners = require("@s/core/listeners")
local path = "atlas/_windy_" .. require("@s/services").LocalPlayer.UserId .. ".txt"

local function today()
	return math.floor(workspace:GetServerTimeNow() / 86400)
end
local day, kills = today(), 0
local seen = {}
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
		table.clear(seen)
	end
end
local last, travel, recovery
local retry = setmetatable({}, { __mode = "k" })
local lastUntimed
local warned = false
local function kill(data)
	if
		type(data) ~= "table"
		or data.Action ~= "Kill"
		or (data.MonsterType ~= "Windy Bee" and data.MonsterType ~= "Wild Windy Bee")
	then
		return
	end
	resetDay()
	local now = os.clock()
	local time = data.KillTime
	local amount = tonumber(data.Amount) or 1
	if amount ~= amount or amount < 1 or amount > 100 then
		return
	end
	-- Stable server timestamps when supplied; suppress near-identical unstamped duplicates.
	if type(time) == "number" then
		local key = tostring(day)
			.. ":"
			.. tostring(time)
			.. ":"
			.. tostring(data.Spawner or "Windy")
			.. ":"
			.. tostring(amount)
		if seen[key] then
			return
		end
		seen[key] = true
	elseif lastUntimed and now - lastUntimed.at < 0.5 and lastUntimed.amount == amount and lastUntimed.day == day then
		return
	else
		lastUntimed = { at = now, amount = amount, day = day }
	end
	kills += amount
	if S.windy and Control.last and now - Control.last.at < 15 then
		retry[Control.last.id] = now + 7
		Control.OpenLoot(now)
		last, travel = nil, nil
		Manager.CancelTask1("windy_loot")
	end
	if not pcall(writefile, path, tostring(day) .. " " .. tostring(kills)) and not warned then
		warned = true
		warn("Atlas: Windy count is session-only")
	end
end
Listeners.Add("windyKills", Events.ServerMonsterEvent.OnClientEvent:Connect(kill))

local function target(id, sleeping, now)
	local part = if sleeping then Control.Body(id) else Control.Alive(id)
	if not part or (retry[id] or 0) > now then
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
	local pos = part.Position
	local field = Field.Find(pos)
	if not field or not Field.FieldNames[field] then
		return
	end
	return { id = id, field = field, pos = pos, sleeping = sleeping, at = now, level = level }
end
local function choose(now)
	local best, dist, live
	local player = State.Root.Position
	for id in bucket do
		live = live or Control.Alive(id) ~= nil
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
	if best or live then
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
	if
		not S.windy
		or not State.Root
		or not State.Humanoid
		or State.Humanoid.Health <= 0
		or ctx.Cancelled
		or paused()
	then
		return true
	end
	local now = os.clock()
	Control.Transition(bucket, Field.Find, now)
	if Control.loot then
		return false
	end
	resetDay()
	if S.windy_min > S.windy_max or (S.windy_degrade and kills >= S.windy_max_kills) then
		last, travel, recovery = nil, nil, nil
		return true
	end
	local v = choose(now)
	if not v then
		travel, recovery = nil, nil
		if last and now - last.at > 8 then
			last = nil
		end
		return true
	end
	local root, h = State.Root, State.Humanoid
	local here = Field.Find(root.Position)
	local grounded = h.FloorMaterial ~= Enum.Material.Air

	if here ~= v.field or v.sleeping then
		if not travel or travel.id ~= v.id or travel.field ~= v.field or travel.root ~= root then
			travel = { id = v.id, field = v.field, root = root, start = now, nextJump = 0, jumps = 0 }
		elseif now - travel.start > 30 or (v.sleeping and travel.jumps >= 12) then
			retry[v.id] = now + 45
			last, travel, recovery = nil, nil, nil
			return true
		end
	else
		travel = nil
	end
	last = v

	if not v.sleeping and here == v.field then
		Control.ObserveFight(v.id, v.field, now)
	end
	prepare(ctx, v.field)
	if State.Console then
		State.Console.Status(true, if v.sleeping then "Seeking Windy Bee in" else "Fighting Windy Bee in", v.field)
	end
	local goal = Vector3.new(v.pos.X, State.FieldPosition.Y, v.pos.Z)
	ctx.Origin = goal
	ctx.Range = if v.sleeping then 8 else 32

	if recovery and (recovery.root ~= root or recovery.id ~= v.id) then
		recovery = nil
	end
	if
		not v.sleeping
		and Control.Knockback(root.AssemblyLinearVelocity, h.WalkSpeed, grounded, root.Position, v.pos)
		and not recovery
	then
		recovery = { root = root, id = v.id, untilTime = now + 2.5 }
	end
	if recovery then
		local velocity = root.AssemblyLinearVelocity
		local fast = velocity and Vector3.new(velocity.X, 0, velocity.Z).Magnitude > math.max(12, h.WalkSpeed * 1.2)
		if now < recovery.untilTime and (not grounded or fast) then
			return false
		end
		recovery = nil
	end

	if not v.sleeping and not grounded then
		return false
	end
	if here == v.field then
		local escape, threatened = Control.Escape(root.Position, Items.Avoid, v.field, Field.Find)
		if threatened then
			if grounded then
				Control.Step(h, root.Position, escape or root.Position)
			end
			return false
		end
		local distance = (root.Position.X - goal.X) ^ 2 + (root.Position.Z - goal.Z) ^ 2
		if v.sleeping then
			if distance > 16 then
				Control.Step(h, root.Position, goal)
			elseif grounded and now >= travel.nextJump then
				travel.nextJump = now + 0.8
				travel.jumps += 1
				Control.Step(h, root.Position, root.Position)
				Walk.Jump()
			end
			return false
		elseif distance > 32 ^ 2 then
			Control.Step(h, root.Position, goal)
			return false
		end
	elseif not grounded then
		return false
	end
	return "farm"
end)

local function refresh()
	if not S.windy then
		Control.Reset()
		last, travel, recovery = nil, nil, nil
	end
	Manager.Cancel("windy", S.windy, State.Task1, "Cancelled", true)
end
Config.Subscribe("windy", refresh)
refresh()
return nil
