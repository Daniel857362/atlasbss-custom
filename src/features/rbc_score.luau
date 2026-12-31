local M = {}
local preference = {
	Red = { Precise = 8, Spicy = 8, Riley = 4, Fire = 3 },
	Blue = { Buoyant = 8, Tadpole = 8, Bucko = 4, Bubble = 4 },
	White = { Vector = 8, Gummy = 8, Carpenter = 6, Photon = 5 },
}
function M.best(options, rank)
	local best, score = nil, -math.huge
	for i, v in ipairs(options) do
		local value = rank(v)
		if value and value > score then
			best, score = i, value
		end
	end
	return best
end
function M.bee(b, color)
	if not b then
		return nil
	end
	local base = {
		Digital = 18,
		Vicious = 14,
		Tabby = 9,
		Music = 8,
		Bear = 8,
		Fuzzy = 8,
		Photon = 7,
		Vector = 6,
		Precise = 6,
		Spicy = 6,
		Tadpole = 6,
		Buoyant = 6,
	}
	return (base[b.Type] or 1) + ((preference[color] or {})[b.Type] or 0) + (b.Lvl or 0) * 0.45
end
function M.quest(q, s, round, available)
	if not q.Tasks or #q.Tasks == 0 then
		return nil
	end
	local score = (q.Reward or 0) * (if s.rbc_highest_cog and round <= s.rbc_cog_max_round then 20 else 0.1)
	for _, t in q.Tasks do
		if t.Zone and not available(t.Zone) then
			score -= 500
		end
		if t.Color and t.Color ~= "Any" then
			score += if t.Color == s.rbc_preset then 12 else -12
		end
		if t.Type == "Collect Pollen" then
			score += 4
		elseif t.Type == "Collect Goo" then
			score -= 3
		elseif string.find(t.Type or "", "Convert") then
			score -= if s.rbc_cog_convert then 6 else 500
		else
			score -= 10
		end
		score -= math.log(1 + (tonumber(t.Amount) or 0)) * 0.15 + 5
	end
	return score
end
function M.token(distance, speed, remaining, buff, cluster)
	local eta = math.sqrt(distance) / math.max(speed, 1)
	if remaining <= eta + 0.5 then
		return math.huge
	end
	return eta - 0.65 * buff - 0.13 * math.min(cluster, 5) - 0.25 / math.max(remaining - eta, 0.5)
end
return M
