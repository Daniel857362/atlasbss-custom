-- Known bee names are sourced from remotes/types_gen/egg_types.luau (*BeeJelly).
local M = {}
M.Colors = { "Blue", "Red", "White" }
M.Names = {
	"Baby",
	"Basic",
	"Bear",
	"Bomber",
	"Brave",
	"Bubble",
	"Bucko",
	"Bumble",
	"Buoyant",
	"Carpenter",
	"Cobalt",
	"Commander",
	"Cool",
	"Crimson",
	"Demo",
	"Demon",
	"Diamond",
	"Digital",
	"Exhausted",
	"Festive",
	"Fire",
	"Frosty",
	"Fuzzy",
	"Gummy",
	"Hasty",
	"Honey",
	"Lion",
	"Looker",
	"Music",
	"Ninja",
	"Photon",
	"Precise",
	"Puppy",
	"Rad",
	"Rage",
	"Rascal",
	"Riley",
	"Shocked",
	"Shy",
	"Spicy",
	"Stubborn",
	"Tabby",
	"Tadpole",
	"Vector",
	"Vicious",
	"Windy",
}
M.Min, M.Max = 0, 20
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
local bonus = {
	Red = { Precise = 8, Spicy = 8, Riley = 4, Fire = 3 },
	Blue = { Buoyant = 8, Tadpole = 8, Bucko = 4, Bubble = 4 },
	White = { Vector = 8, Gummy = 8, Carpenter = 6, Photon = 5 },
}
function M.color(value)
	return if bonus[value] then value else "Red"
end
function M.key(color, name)
	return "rbc_bee_" .. string.lower(M.color(color)) .. "_" .. string.lower(name)
end
function M.default(color, name)
	return (base[name] or 1) + ((bonus[M.color(color)])[name] or 0)
end
function M.priority(state, color, name)
	local value = state and state[M.key(color, name)]
	if type(value) ~= "number" or value ~= value or value == math.huge or value == -math.huge then
		return M.default(color, name)
	end
	return math.clamp(math.floor(value + 0.5), M.Min, M.Max)
end
-- Strict priority; higher bee level is only a tie-breaker. Zero remains a
-- valid last-resort pick so the round cannot stall just from preferences.
function M.score(state, color, bee)
	if type(bee) ~= "table" or type(bee.Type) ~= "string" or bee.Type == "" then
		return nil
	end
	local name = bee.Type
	local lvl = tonumber(bee.Lvl) or 0
	if lvl ~= lvl then
		lvl = 0
	end
	return M.priority(state, color, name) + math.clamp(lvl, 0, 100) / 1000
end
return M
