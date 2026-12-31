local G = {}
local function flat(p)
	return Vector3.new(p.X, 0, p.Z)
end
function G.current(state, items, settings)
	local h = state.Humanoid
	if not h or h.Health <= 0 or h.MaxHealth <= 0 or h.Health >= h.MaxHealth * 0.3 then
		return nil
	end
	local snail = state.FieldName == "Stump Field"
	if not snail and state.FieldName ~= "Mountain Top Field" then
		return nil
	end
	local key = if snail then "snail" else "mondo"
	if not settings[key .. "_guard"] then
		return nil
	end
	local model = if snail then items.StumpSnail else items.Mondo
	if not model or not model.Parent then
		return nil
	end
	local body = model:FindFirstChild("HumanoidRootPart") or model.PrimaryPart
	if not body or not body.Parent or not state.FieldPosition or not state.FieldSize then
		return nil
	end
	local r = math.clamp(settings[key .. "_meters"] or 10, 1, 20) / 0.28
	return { body = body, r = r, snail = snail, center = flat(state.FieldPosition), size = state.FieldSize }
end
local function inside(g, p)
	local d = p - g.center
	return math.abs(d.X) <= math.max(1, g.size.X / 2 - 3) and math.abs(d.Z) <= math.max(1, g.size.Z / 2 - 3)
end
local function crosses(a, b, boss, r)
	local v = b - a
	local len = v:Dot(v)
	local t = if len > 0 then math.clamp((boss - a):Dot(v) / len, 0, 1) else 0
	return (a + v * t - boss).Magnitude < r
end
function G.blocked(g, from, to)
	local a, b, boss = flat(from), flat(to), flat(g.body.Position)
	if not inside(g, b) or crosses(a, b, boss, g.r) then
		return true
	end
	if g.snail then
		return (b - g.center).Magnitude > math.max(9, (a - g.center).Magnitude + 2)
	end
	return (b - boss).Magnitude > g.r + 6
end
function G.destination(g, from)
	local a, boss = flat(from), flat(g.body.Position)
	local dist = (a - boss).Magnitude
	local safe = g.r + 2
	local centerSafe = (g.center - boss).Magnitude >= safe
	if g.snail and centerSafe and (a - g.center).Magnitude <= 5 and dist >= g.r then
		return nil
	end
	if not g.snail and dist >= g.r and dist <= g.r + 6 and inside(g, a) then
		return nil
	end
	if g.snail and centerSafe and not crosses(a, g.center, boss, g.r) then
		return g.center
	end
	local best, cost = nil, math.huge
	local function consider(p)
		if not inside(g, p) then
			return
		end
		local delta = p - a
		local travel = delta.Magnitude
		local clearance = (p - boss).Magnitude
		if dist < g.r then
			if clearance <= dist or delta:Dot(a - boss) < 0 then
				return
			end
		elseif crosses(a, p, boss, g.r) then
			return
		end
		local penalty = math.max(0, safe - clearance) * 100
		local rank = penalty
			+ (if g.snail then (p - g.center).Magnitude + travel * 0.15 else math.abs(clearance - safe) * 3 + travel)
		if rank < cost then
			best, cost = p, rank
		end
	end
	local rx, rz = math.max(1, g.size.X / 2 - 3), math.max(1, g.size.Z / 2 - 3)
	for i = 0, 31 do
		local angle = i * math.pi / 16
		local radial = Vector3.new(math.cos(angle), 0, math.sin(angle))
		consider(boss + radial * safe)
		consider(a + radial * 6)
	end
	for _, x in { -rx, rx } do
		for _, z in { -rz, rz } do
			consider(g.center + Vector3.new(x, 0, z))
		end
	end
	if best and (best - a).Magnitude > 0.6 then
		return best
	end
	return nil
end
return G
