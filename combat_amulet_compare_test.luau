-- Pure numeric manual fixtures only; no game, network, remotes or inventory.
local M = require("./src/features/combat_amulet_compare")

local total = 0
local function check(name, run)
	run()
	total += 1
	print("PASS " .. name)
end

local function row(name, current, candidate, prefer, unit)
	return {
		name = name,
		current = current,
		candidate = candidate,
		prefer = prefer or "higher",
		unit = if unit == nil then "%" else unit,
	}
end

local function invalid(rows)
	local r = M.Compare(rows)
	assert(r.outcome == "incomplete" and #r.stats == 0)
end

check("one improving value", function()
	local r = M.Compare({ row("Test", 4, 5) })
	assert(r.outcome == "candidate" and r.stats[1].verdict == "improved" and r.stats[1].delta == 1)
end)

check("one worse value", function()
	local r = M.Compare({ row("Test", 4, 2) })
	assert(r.outcome == "current" and r.stats[1].verdict == "worse" and r.stats[1].delta == -2)
end)

check("all equal including explicit zero", function()
	local r = M.Compare({ row("A", 0, 0), row("B", 2, 2) })
	assert(r.outcome == "equal" and r.stats[1].verdict == "equal" and r.stats[1].delta == 0)
end)

check("improved plus same is candidate dominance only over supplied values", function()
	assert(M.Compare({ row("A", 1, 2), row("B", 4, 4) }).outcome == "candidate")
end)

check("worse plus same is current dominance only over supplied values", function()
	assert(M.Compare({ row("A", 2, 1), row("B", 4, 4) }).outcome == "current")
end)

check("mixed values are a tradeoff", function()
	local r = M.Compare({ row("A", 3, 5), row("B", 3, 2) })
	assert(r.outcome == "tradeoff" and #r.stats == 2)
end)

check("explicit lower preference", function()
	local r = M.Compare({ row("A", 7, 4, "lower") })
	assert(r.outcome == "candidate" and r.stats[1].verdict == "improved" and r.stats[1].delta == -3)
	assert(M.Compare({ row("A", 4, 7, "lower") }).outcome == "current")
end)

check("negative and fractional values are not guessed or rounded", function()
	local r = M.Compare({ row("A", -1.5, -0.75) })
	assert(r.outcome == "candidate" and r.stats[1].delta == 0.75)
end)

check("trimmed labels, units and preserved order", function()
	local r = M.Compare({ row("  Second  ", 2, 3, "higher", " % "), row("First", 1, 1, "higher", "") })
	assert(r.stats[1].name == "Second" and r.stats[1].unit == "%" and r.stats[2].name == "First" and r.stats[2].unit == "")
	assert(r.stats[1].current == 2 and r.stats[1].candidate == 3)
end)

check("Russian labels supported", function()
	local r = M.Compare({ row("Мёд", 2, 3), row("Пыльца", 4, 5) })
	assert(r.outcome == "candidate" and r.stats[1].name == "Мёд")
end)

check("case-insensitive duplicate Russian labels rejected", function()
	invalid({ row("МЁД", 2, 3), row("  мёд  ", 4, 5) })
end)

check("duplicate English labels rejected even with other units", function()
	invalid({ row("  Attack", 1, 2, "higher", ""), row("attack ", 5, 6, "higher", "%") })
end)

check("empty input or wrong shape", function()
	invalid(nil)
	invalid({})
	invalid("bad")
	invalid({ named = row("A", 1, 1) })
end)

check("arrays with holes or extra non-array keys rejected", function()
	invalid({ [1] = row("A", 1, 2), [3] = row("B", 1, 2) })
	invalid({ row("A", 1, 2), extra = true })
	invalid({ [0] = row("A", 1, 2) })
	invalid({ [1.5] = row("A", 1, 2) })
end)

check("maximum rows enforced", function()
	local rows = {}
	for i = 1, 25 do
		rows[i] = row("Stat" .. i, i, i + 1)
	end
	assert(M.Compare(rows).outcome == "candidate")
	rows[26] = row("Extra", 1, 2)
	invalid(rows)
end)

check("metatable data rejected", function()
	invalid(setmetatable({ row("A", 1, 2) }, {}))
	invalid({ setmetatable(row("A", 1, 2), {}) })
end)

check("missing fields don't become zeros", function()
	for _, key in { "name", "unit", "current", "candidate", "prefer" } do
		local r = row("One", 1, 2)
		r[key] = nil
		invalid({ row("Good", 2, 3), r })
	end
end)

check("wrong record type", function()
	invalid({ false })
end)

check("numeric strings, booleans and tables rejected", function()
	for _, value in { "5", true, {} } do
		invalid({ row("A", value, 2) })
		invalid({ row("A", 1, value) })
	end
end)

check("NaN and infinities excluded", function()
	for _, value in { 0/0, math.huge, -math.huge } do
		invalid({ row("A", value, 2) })
		invalid({ row("A", 1, value) })
	end
end)

check("large number validation protects delta", function()
	invalid({ row("A", 1e13, 1) })
	local r = M.Compare({ row("A", -1e12, 1e12) })
	assert(r.stats[1].delta == 2e12)
end)

check("invalid preferences rejected", function()
	invalid({ row("A", 1, 2, "guess") })
	invalid({ row("A", 1, 2, "") })
end)

check("blank names, invalid units and overlong labels rejected", function()
	invalid({ row("  ", 1, 2) })
	invalid({ row(string.rep("x", 65), 1, 2) })
	invalid({ row("A", 1, 2, "higher", string.rep("x", 17)) })
	invalid({ row("A", 1, 2, "higher", true) })
	invalid({ row("A\nB", 1, 2) })
end)

check("invalid UTF8 rejected", function()
	invalid({ row(string.char(255), 1, 2) })
end)

check("no partial comparison", function()
	invalid({ row("Valid", 1, 2), row("Invalid", 3, "5") })
end)

check("source rows and subsequent calculations independent", function()
	local a = row("  A  ", 1, 2)
	local input = { a }
	local first = M.Compare(input)
	assert(a.name == "  A  " and a.current == 1)
	first.stats[1].candidate = 99
	local second = M.Compare(input)
	assert(second.stats[1].candidate == 2 and input[1] == a)
end)

check("no persistent state", function()
	assert(M.Compare({ row("A", 2, 3) }).outcome == "candidate")
	invalid({ row("A", "bad", 3) })
	assert(M.Compare({ row("A", 3, 2) }).outcome == "current")
end)

print(("PASS %d pure manual amulet comparison cases."):format(total))
