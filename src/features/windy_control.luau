-- Shared between the fight and higher-priority loot scheduler. No worker or remote listener.
local C = {}
local LOOT_WINDOW = 3
local LOOT_ADMISSION_CAP = 6
local LOOT_DEADLINE = 45

function C.Reset()
	C.last, C.loot = nil, nil
end

function C.Body(id)
	if not id or not id.Parent then
		return nil
	end
	local part = if id:IsA("BasePart")
		then id
		else id:FindFirstChild("HumanoidRootPart") or id.PrimaryPart or id:FindFirstChild("Head")
	return if part and part:IsA("BasePart") then part else nil
end

function C.Alive(id)
	local part = C.Body(id)
	local humanoid = part and id:FindFirstChildOfClass("Humanoid")
	return if part and (not humanoid or humanoid.Health > 0) then part else nil
end

function C.ObserveFight(id, field, now)
	C.last = { id = id, field = field, at = now }
end

function C.NewLoot(field, now, label, origin, radius)
	return {
		field = field,
		start = now,
		admitUntil = now + LOOT_WINDOW,
		deadline = now + LOOT_DEADLINE,
		records = {},
		nextTravel = 0,
		label = label,
		origin = origin,
		radius = radius,
	}
end

function C.OpenLoot(now)
	local last = C.last
	if not last then
		return false
	end
	C.last = nil
	if C.loot and C.loot.field == last.field then
		return false
	end
	C.loot = C.NewLoot(last.field, now, "Windy Bee")
	return true
end

function C.Transition(bucket, find, now)
	local last = C.last
	if not last then
		return false
	end
	local body = C.Alive(last.id)
	if not bucket[last.id] or not body then
		return C.OpenLoot(now)
	end
	local field = find(body.Position)
	-- Airborne / temporarily outside a zone is not a confirmed field switch.
	if field and field ~= last.field then
		return C.OpenLoot(now)
	end
	return false
end

-- The game token event has no owner/source field. Collect bounded observed loot
-- from the previous combat field, not arbitrary future ability tokens.
local normalBuckets = { "Sticker", "ItemToken", "TreatToken", "PriorityToken", "Token", "TokenLink" }
local mondoBuckets = { "Sticker", "ItemToken", "TreatToken", "PriorityToken", "Token", "TokenLink", "BuffToken" }
local function tokenPosition(entry)
	return if type(entry) == "table" and entry.Pos then entry.Pos else entry
end
function C.Capture(session, fields, tokenMap, now)
	local field = fields[session.field]
	if not field then
		return
	end
	if now <= session.admitUntil then
		local buckets = if session.mondo then mondoBuckets else normalBuckets
		for index, name in buckets do
			local bucket = field[name] or {}
			for id, entry in bucket do
				local pos = tokenPosition(entry)
				local record = tokenMap[id]
				if record and type(record.End) == "number" and record.End > now and typeof(pos) == "Vector3" then
					local priority = if index >= 4 then 2 else index
					if index >= 4 and not (session.namedLoot and record.Name and session.namedLoot[record.Name]) then
						if name == "TokenLink" then
							priority = 1
						elseif session.mondo then
							priority = if name == "Token" then 4 else 5
						elseif
							name == "Token"
							and not record.Name
							and record.Spawned
							and record.Spawned >= session.start - 1.5
						then
							-- A fresh unlabelled collectible may be loot missing from EggTypes.
							priority = 4
						else
							continue
						end
					end
					if session.origin and session.radius then
						local dx, dz = pos.X - session.origin.X, pos.Z - session.origin.Z
						if dx * dx + dz * dz > session.radius * session.radius then
							continue
						end
					end
					local old = session.records[id]
					if not old or old.record ~= record then
						session.records[id] = { record = record, bucket = bucket, pos = pos, priority = priority }
						session.admitUntil =
							math.min(session.start + LOOT_ADMISSION_CAP, math.max(session.admitUntil, now + 1.5))
					elseif priority < old.priority then
						old.bucket, old.priority, old.pos = bucket, priority, pos
					end
				end
			end
		end
	end
	for id, item in session.records do
		if tokenMap[id] ~= item.record or item.record.End <= now or not item.bucket[id] then
			session.records[id] = nil
		else
			item.pos = tokenPosition(item.bucket[id])
		end
	end
end

function C.LootTarget(session, position, now, speed)
	local best, bestId, distance
	local pending = false
	for id, item in session.records do
		local delta = item.pos - position
		local d = Vector3.new(delta.X, 0, delta.Z).Magnitude
		-- Let server-confirmed expiration/collection drain the queue, not local removal.
		if item.record.End > now then
			pending = true
		end
		if item.abandoned or item.retryAt and now < item.retryAt or item.record.End - now < d / math.max(speed, 1) then
			continue
		end
		if not best or item.priority < best.priority or item.priority == best.priority and d < distance then
			best, bestId, distance = item, id, d
		end
	end
	return best, bestId, distance, pending
end

local function flat(p)
	return Vector3.new(p.X, 0, p.Z)
end

local function hazardPosition(h)
	if typeof(h) == "Vector3" then
		return h
	end
	if typeof(h) == "Instance" and h:IsA("BasePart") and h.Parent then
		return h.Position
	end
end

local function clearance(p, hazards)
	local result = math.huge
	for key, radius in hazards do
		local center = hazardPosition(key)
		if center and type(radius) == "number" and radius > 0 then
			result = math.min(result, (flat(p) - flat(center)).Magnitude - radius)
		end
	end
	return result
end

local function crossesSafeStart(from, to, hazards)
	local a, b = flat(from), flat(to)
	local v = b - a
	local length = v:Dot(v)
	for key, radius in hazards do
		local p = hazardPosition(key)
		if not p or type(radius) ~= "number" or radius <= 0 then
			continue
		end
		local center = flat(p)
		if (a - center).Magnitude > radius then
			local t = if length > 0 then math.clamp((center - a):Dot(v) / length, 0, 1) else 0
			if (a + v * t - center).Magnitude < radius then
				return true
			end
		end
	end
	return false
end

function C.SafeRoute(from, to, hazards)
	return not crossesSafeStart(from, to, hazards)
end

function C.Escape(position, hazards, field, find)
	local current = clearance(position, hazards)
	if current > 3 then
		return nil, false
	end
	local best, score
	for _, range in { 8, 14, 20 } do
		for i = 0, 15 do
			local angle = math.pi * 2 * i / 16
			local p = position + Vector3.new(math.cos(angle) * range, 0, math.sin(angle) * range)
			if find(p) ~= field or crossesSafeStart(position, p, hazards) then
				continue
			end
			local safe = clearance(p, hazards)
			if safe > current + 0.5 then
				local rank = math.min(safe, 5) * 10 - range
				if not score or rank > score then
					best, score = p, rank
				end
			end
		end
	end
	return best, true
end

function C.Knockback(velocity, walkSpeed, grounded, position, origin)
	if not velocity then
		return false
	end
	local horizontal = flat(velocity)
	if horizontal.Magnitude <= math.max(20, walkSpeed * 1.6) then
		return false
	end
	-- Observable abnormal motion, not a Windy-specific pre-attack signal.
	return not grounded or (origin ~= nil and horizontal:Dot(flat(position - origin)) > 0)
end

function C.Step(humanoid, position, goal)
	local delta = flat(goal - position)
	humanoid:Move(if delta.Magnitude > 0.25 then delta.Unit else Vector3.zero, false)
end

return C
