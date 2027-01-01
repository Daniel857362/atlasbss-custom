local luau = require("@lune/luau")
local fs = require("@lune/fs")
local phase = luau.load(fs.readFile("src/library/gradient.luau"))().phase
for _, pair in { { 0.5, 5000 }, { 2000, 2000 }, { 5000, 0.5 } } do
	local a, b = pair[1], pair[2]
	assert(phase(0, a, b) == 0)
	assert(math.abs(phase(b / 2, a, b) - 0.5) < 1e-6)
	assert(phase(b, a, b) == 1)
	assert(math.abs(phase(b + a / 2, a, b) - 0.5) < 1e-6)
	assert(phase(a + b, a, b) == 0)
end
print("Gradient timing OK")
