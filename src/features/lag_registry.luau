-- Only Atlas-owned resources are registered. Capacity never overrides a live reference.
local M = { entries = {}, runs = 0, removed = 0 }
function M.register(key, category, ttl, limit, size, prune)
	M.entries[key] = { category = category, ttl = ttl, limit = limit, size = size, prune = prune }
end
function M.count(t)
	local n = 0
	for _ in t do
		n += 1
	end
	return n
end
function M.sizes()
	local sizes = {}
	for k, v in M.entries do
		local ok, n = pcall(v.size)
		if ok then
			sizes[k] = n
		end
	end
	return sizes
end
function M.clean(s, now)
	local total, errors = 0, 0
	for _, v in M.entries do
		if s["lag_" .. v.category] then
			local ok, n = pcall(v.prune, now, v.ttl, v.limit)
			if ok then
				total += n
			else
				errors += 1
			end
		end
	end
	M.runs += 1
	M.removed += total
	return total, errors
end
function M.expire(tokens, now, grace, limit)
	local n = 0
	for id, t in tokens do
		if t.End + grace <= now then
			t.Bucket1[id] = nil
			if t.Bucket2 then
				t.Bucket2[id] = nil
			end
			tokens[id] = nil
			n += 1
			if n >= limit then
				break
			end
		end
	end
	return n
end
function M.pruneVisuals(owned, world, now, ttl, limit)
	local n = 0
	for obj, entry in owned do
		if not obj.Parent then
			owned[obj] = nil
		elseif
			now - entry.time >= ttl
			and obj.Parent == entry.route
			and entry.route.Parent == world
			and obj:IsA("Part")
			and obj.Anchored
			and not obj.CanCollide
			and not obj.CanTouch
			and not obj.CanQuery
			and #obj:GetChildren() == 0
		then
			owned[obj] = nil
			obj:Destroy()
			n += 1
			if n >= limit then
				break
			end
		end
	end
	return n
end
return M
