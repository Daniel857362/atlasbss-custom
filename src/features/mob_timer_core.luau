-- Per-spawner, session-local timer state. Read-only game observations are
-- supplied by the adapter; this module never issues game actions.
local M = {}

-- Exact workspace.MonsterSpawners names/associated fields independently
-- documented in upstream Atlas PR #62. Never key by displayed monster name:
-- several distinct spawners have the same monster type and even the same field.
M.Spawners = {
	MushroomBush = { mob = "Ladybug", field = "Mushroom Field" },
	["Ladybug Bush"] = { mob = "Ladybug", field = "Clover Field" },
	["Ladybug Bush 2"] = { mob = "Ladybug", field = "Strawberry Field" },
	["Ladybug Bush 3"] = { mob = "Ladybug", field = "Strawberry Field" },
	["Rhino Bush"] = { mob = "Rhino Beetle", field = "Clover Field" },
	["Rhino Cave 1"] = { mob = "Rhino Beetle", field = "Blue Flower Field" },
	["Rhino Cave 2"] = { mob = "Rhino Beetle", field = "Bamboo Field" },
	["Rhino Cave 3"] = { mob = "Rhino Beetle", field = "Bamboo Field" },
	PineappleBeetle = { mob = "Rhino Beetle", field = "Pineapple Patch" },
	PineappleMantis1 = { mob = "Mantis", field = "Pineapple Patch" },
	ForestMantis1 = { mob = "Mantis", field = "Pine Tree Forest" },
	ForestMantis2 = { mob = "Mantis", field = "Pine Tree Forest" },
	["Spider Cave"] = { mob = "Spider", field = "Spider Field" },
	RoseBush = { mob = "Scorpion", field = "Rose Field" },
	RoseBush2 = { mob = "Scorpion", field = "Rose Field" },
	WerewolfCave = { mob = "Werewolf", field = "Cactus Field" },
}

M.Settings = {
	Ladybug = "ladybug",
	["Rhino Beetle"] = "beetle",
	Spider = "spider",
	Mantis = "mantis",
	Scorpion = "scorpion",
	Werewolf = "werewolf",
}

local function finite(value)
	return type(value) == "number" and value == value and math.abs(value) < math.huge
end

function M.ValidKill(value, now)
	return finite(value) and value > 0 and finite(now) and value <= now
end

-- Parse the same timer label used by the existing Boss Timers display.
-- A visible
-- zero/unparseable timer never means Ready.
function M.ParseCountdown(text)
	if type(text) ~= "string" then
		return nil
	end
	-- TimeString adds a day component at 24h and switches to Ns below 60s.
	local startDay, _, days, hours, mins, secs = text:find("(%d+):(%d%d):(%d%d):(%d%d)%s*$")
	if startDay then
		if startDay > 1 and text:sub(startDay - 1, startDay - 1):match("[:-]") then
			return nil
		end
		local d, h, m, s = tonumber(days), tonumber(hours), tonumber(mins), tonumber(secs)
		local remaining = d * 86400 + h * 3600 + m * 60 + s
		if h >= 24 or m >= 60 or s >= 60 or not finite(remaining) then
			return nil
		end
		return remaining
	end
	local startSec, _, short = text:find("(%d+)s%s*$")
	if startSec then
		if startSec > 1 and text:sub(startSec - 1, startSec - 1):match("[:%.-]") then
			return nil
		end
		local seconds = tonumber(short)
		return if seconds < 60 then seconds else nil
	end
	local longStart, _, h, m, s = text:find("(%d+):(%d%d):(%d%d)%s*$")
	if longStart then
		if longStart > 1 and text:sub(longStart - 1, longStart - 1):match("[:-]") then
			return nil
		end
		h, m, s = tonumber(h), tonumber(m), tonumber(s)
		local result = h * 3600 + m * 60 + s
		if m >= 60 or s >= 60 or not finite(result) then
			return nil
		end
		return result
	end
	-- Do not reinterpret a malformed hh:mm:ss suffix as mm:ss.
	local start, _, minutes, seconds = text:find("(%d+):(%d%d)%s*$")
	if not start or (start > 1 and text:sub(start - 1, start - 1):match("[:-]")) then
		return nil
	end
	minutes, seconds = tonumber(minutes), tonumber(seconds)
	local result = minutes * 60 + seconds
	if seconds >= 60 or not finite(result) then
		return nil
	end
	return result
end

-- records persists across scheduler tasks and player respawns. A kill is
-- accepted only from a valid server cache/event timestamp, never a visit,
-- model disappearance, timer label or local time.
function M.Update(records, observations, now)
	for id, descriptor in M.Spawners do
		local prior = records[id]
		local obs = observations[id]
		local last = prior and prior.lastKill or nil
		local status, remaining, reason = "unknown", nil, "missing_spawner"

		if obs and obs.count == 1 and finite(now) then
			local cacheKill = if M.ValidKill(obs.cacheKill, now) then obs.cacheKill else nil
			local eventKill = if M.ValidKill(obs.eventKill, now) then obs.eventKill else nil
			if cacheKill and (not last or cacheKill > last) then
				last = cacheKill
			end
			if eventKill and (not last or eventKill > last) then
				last = eventKill
			end
			local currentHistory = last ~= nil and (last == cacheKill or last == eventKill)
			local gameRemaining
			local validCooldown = finite(obs.cooldown) and obs.cooldown > 0
			if M.ValidKill(last, now) and validCooldown then
				gameRemaining = math.max(0, last + obs.cooldown - now)
			end
			local labelRemaining = if obs.labelVisible == true then M.ParseCountdown(obs.labelText) else nil
			local pending = math.max(gameRemaining or 0, labelRemaining or 0)
			if pending > 0 then
				-- Disagreeing countdowns are resolved conservatively.
				status, remaining, reason = "cooldown", math.ceil(pending), "confirmed_countdown"
			elseif obs.labelVisible == true then
				reason = "unconfirmed_visible_timer"
			elseif obs.labelVisible == false and validCooldown and (currentHistory or (not last and obs.cacheAvailable == true)) then
				-- The existing game timer hides its label when ready. Require
				-- a valid current cooldown and non-stale history/cache too.
				status, remaining, reason = "ready", 0, "game_timer_hidden"
			elseif gameRemaining == 0 and currentHistory then
				status, remaining, reason = "ready", 0, "confirmed_cooldown_elapsed"
			else
				reason = "unconfirmed_timer"
			end
		elseif obs and obs.count and obs.count > 1 then
			reason = "ambiguous_spawner"
		end

		records[id] = {
			id = id,
			mob = descriptor.mob,
			field = descriptor.field,
			status = status,
			remaining = remaining,
			lastKill = last,
			reason = reason,
		}
	end
	return records
end

-- A visit/backoff is a scheduler concern, never a replacement for a kill timer.
-- Both selected mobs and quests share per-spawner backoff.
function M.NewVisits(visitSeconds, retrySeconds)
	local active, blocked, attempts = {}, {}, {}
	local character
	local C = {}

	function C.Clear(owner)
		active[owner] = nil
	end

	local function block(id, now)
		blocked[id] = math.max(blocked[id] or 0, now + retrySeconds)
		attempts[id] = nil
	end

	function C.Choose(owner, wanted, records, now, preferredField, available, currentCharacter)
		-- An observed cooldown resolves an attempt; it never creates a kill
		-- record here. Attempts that timed out remain separate from timers.
		for id, record in records do
			if record.status == "cooldown" then
				attempts[id], blocked[id] = nil, nil
			elseif attempts[id] and now >= attempts[id] then
				block(id, now)
			end
		end

		if character and currentCharacter and currentCharacter ~= character then
			for id in attempts do block(id, now) end
			table.clear(active)
		end
		character = currentCharacter or character

		local visit = active[owner]
		local candidates = {}
		for id, record in records do
			local preference = wanted[record.mob]
			if preference and record.status == "ready" and (blocked[id] or 0) <= now and available(record.field) then
				table.insert(candidates, record)
			end
		end

		table.sort(candidates, function(a, b)
			local rankA, rankB = wanted[a.mob], wanted[b.mob]
			rankA = if type(rankA) == "number" then rankA else 1
			rankB = if type(rankB) == "number" then rankB else 1
			if rankA ~= rankB then return rankA < rankB end
			if visit and (a.field == visit.field) ~= (b.field == visit.field) then
				return a.field == visit.field
			end
			if (a.field == preferredField) ~= (b.field == preferredField) then
				return a.field == preferredField
			end
			if a.field ~= b.field then return a.field < b.field end
			return a.id < b.id
		end)

		local chosen = candidates[1]
		if not chosen then
			active[owner] = nil
			return nil
		end

		local ids = {}
		for _, candidate in candidates do
			if candidate.field == chosen.field then
				table.insert(ids, candidate.id)
				-- The deadline is per spawner, shared by selected mobs and
				-- quests, and cannot be restarted by switching tasks.
				attempts[candidate.id] = attempts[candidate.id] or (now + visitSeconds)
			end
		end
		active[owner] = { field = chosen.field }
		return { field = chosen.field, mob = chosen.mob, spawners = ids }
	end

	return C
end

return M
