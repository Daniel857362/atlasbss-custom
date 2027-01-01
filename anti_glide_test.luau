local luau = require("@lune/luau")
local fs = require("@lune/fs")
local V = require("@lune/roblox").Vector3
local E = require("@lune/roblox").Enum
local brake = luau.load("local Vector3,Enum=...\n" .. fs.readFile("src/movement/anti_glide.luau"))(V, E)
local h = {
	Health = 100,
	WalkSpeed = 50,
	FloorMaterial = E.Material.Grass,
	MoveDirection = V.zero,
	GetState = function()
		return E.HumanoidStateType.Running
	end,
}
local root = { Parent = true }
local function run(x, z)
	root.AssemblyLinearVelocity = V.new(x, 2, z)
	brake(h, root, 1 / 60)
	return root.AssemblyLinearVelocity
end
local v = run(40, 0)
assert(v.X > 0 and v.X < 21 and v.Y == 2)
h.MoveDirection = V.new(1, 0, 0)
v = run(30, 30)
assert(v.X == 30 and v.Z < 15 and v.Y == 2)
assert(run(-30, 0).X > -15)
assert(run(0, 100).Z == 100)
h.Jump = true
assert(run(0, 30).Z == 30)
h.Jump = false
h.FloorMaterial = E.Material.Air
assert(run(0, 30).Z == 30)
h.FloorMaterial = E.Material.Grass
h.WalkSpeed = 16
assert(run(0, 15).Z == 15)
print("PASS anti-glide")
