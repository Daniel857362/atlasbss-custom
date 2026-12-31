local function step(error, dt)
	local gap = math.rad(5)
	local size = math.max(0, math.abs(error) - gap)
	local delta = math.min(size * (1 - math.exp(-4 * dt)), math.rad(115) * dt)
	return math.sign(error) * delta
end
return step
