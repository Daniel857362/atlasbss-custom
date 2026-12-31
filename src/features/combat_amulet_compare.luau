-- Pure numerical comparison of manually entered, comparable amulet statistics.
-- The caller must establish the same amulet type and completeness of the data.
-- This module cannot read game state, choose, purchase, or replace an amulet.
local M = {}

local MAX_ROWS = 25
local MAX_ABS_VALUE = 1e12

export type Preference = "higher" | "lower"
export type Verdict = "improved" | "worse" | "equal"
export type Outcome = "incomplete" | "tradeoff" | "candidate" | "current" | "equal"
export type Row = {
	name: string,
	unit: string,
	current: number,
	candidate: number,
	prefer: Preference,
}
export type Stat = {
	name: string,
	unit: string,
	current: number,
	candidate: number,
	delta: number,
	verdict: Verdict,
}
export type Result = { outcome: Outcome, stats: { Stat } }

local function incomplete(): Result
	return { outcome = "incomplete", stats = {} }
end

local function checkedText(value: any, maxLength: number): string?
	if type(value) ~= "string" or string.find(value, "%c") then
		return nil
	end
	-- UTF-8 length is intentional: ordinary Cyrillic labels remain usable.
	local length = utf8.len(value)
	if not length or length > maxLength then
		return nil
	end
	return (string.match(value, "^%s*(.-)%s*$") :: string)
end

local function nameKey(value: string): string
	-- The standard labels are English; accept case-insensitive Russian labels too.
	-- Do not infer semantic equivalence between different stat names.
	local lower = string.lower(value)
	local parts = {}
	for _, code in utf8.codes(lower) do
		if code >= 0x410 and code <= 0x42F then
			code += 0x20
		elseif code == 0x401 then
			code = 0x451
		end
		table.insert(parts, utf8.char(code))
	end
	return table.concat(parts)
end

local function finiteNumber(value: any): boolean
	return type(value) == "number" and value == value and math.abs(value) <= MAX_ABS_VALUE
end

function M.Compare(rows: any): Result
	if type(rows) ~= "table" or getmetatable(rows) ~= nil then
		return incomplete()
	end
	-- Reject sparse arrays, extra dictionary keys and oversized inputs rather than
	-- silently skipping a missing or unrecognized statistic.
	local size, maxIndex = 0, 0
	for key in rows do
		if type(key) ~= "number" or key % 1 ~= 0 or key < 1 or key > MAX_ROWS then
			return incomplete()
		end
		size += 1
		maxIndex = math.max(maxIndex, key)
	end
	if size == 0 or size ~= maxIndex then
		return incomplete()
	end

	local names: { [string]: boolean } = {}
	local stats: { Stat } = {}
	local better, worse = false, false
	for i = 1, size do
		local row = rows[i]
		if type(row) ~= "table" or getmetatable(row) ~= nil then
			return incomplete()
		end
		local name = checkedText(row.name, 64)
		local unit = checkedText(row.unit, 16)
		local prefer = row.prefer
		local current, candidate = row.current, row.candidate
		if not name or name == "" or unit == nil or not finiteNumber(current) or not finiteNumber(candidate)
			or (prefer ~= "higher" and prefer ~= "lower") then
			return incomplete()
		end

		local key = nameKey(name)
		if names[key] then
			return incomplete()
		end
		names[key] = true

		local verdict: Verdict = "equal"
		if candidate ~= current then
			local improves = if prefer == "higher" then candidate > current else candidate < current
			verdict = if improves then "improved" else "worse"
			better = better or improves
			worse = worse or not improves
		end
		table.insert(stats, {
			name = name,
			unit = unit,
			current = current,
			candidate = candidate,
			delta = candidate - current,
			verdict = verdict,
		})
	end

	local outcome: Outcome = if better and worse then "tradeoff" elseif better then "candidate" elseif worse then "current" else "equal"
	return { outcome = outcome, stats = stats }
end

return M
