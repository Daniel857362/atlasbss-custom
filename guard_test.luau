local fs = require("@lune/fs")
local luau = require("@lune/luau")
local V = require("@lune/roblox").Vector3
local G = luau.load("local Vector3=...\n" .. fs.readFile("src/features/boss_guard.luau"))(V)
local zero = V.new(0, 0, 0)
local body = { Parent = true, Position = V.new(0, 70, 0) }
local model = {
	Parent = true,
	FindFirstChild = function()
		return body
	end,
}
local s =
	{ FieldName = "Mountain Top Field", FieldPosition = zero, FieldSize = V.new(140, 0, 140), Humanoid = {
		Health = 30,
		MaxHealth = 100,
	} }
local items = { Mondo = model, StumpSnail = model }
local config = { mondo_guard = true, mondo_meters = 10, snail_guard = true, snail_meters = 10 }
local function current()
	return G.current(s, items, config)
end
assert(not current())
s.Humanoid.Health = 29.99
local g = current()
assert(math.abs(g.r - 10 / 0.28) < 0.001)
local a = V.new(38, 1, 0)
assert(not G.destination(g, a))
assert(G.blocked(g, a, V.new(3, 0, 0)))
assert(G.blocked(g, a, V.new(-38, 1, 0)))
assert(not G.blocked(g, a, V.new(38, 1, 6)))
body.Position = V.new(18, 70, 0)
assert(G.blocked(g, a, a))
local goal = G.destination(g, a)
assert(goal and goal.X > a.X)
body.Position = zero
assert(G.destination(g, V.new(60, 0, 0)).X < 60)
assert(G.destination(g, zero).Magnitude >= g.r)
config.mondo_guard = false
assert(not current())
s.FieldName = "Stump Field"
body.Position = V.new(50, 5, 0)
g = current()
assert(G.destination(g, V.new(-27, 0, 0)) == zero)
assert(not G.destination(g, zero))
assert(not G.blocked(g, zero, V.new(4, 0, 0)))
assert(G.blocked(g, zero, V.new(20, 0, 0)))
body.Position = zero
assert(G.destination(g, zero).Magnitude >= g.r)
s.FieldSize = V.new(60, 0, 60)
config.snail_meters = 20
goal = G.destination(current(), zero)
assert(goal and math.abs(goal.X) <= 27 and math.abs(goal.Z) <= 27)
config.snail_meters = 1
assert(math.abs(current().r - 1 / 0.28) < 0.001)
model.Parent = false
assert(not current())
print("PASS threshold, per-boss options, moving boss, safe paths, center, bounds and despawn")
