local function step(error, dt, smooth)
	local gap = math.rad(5)
	local size = math.max(0, math.abs(error) - gap)
	local rate = if smooth then 3.2 else 4
	local cap = if smooth then 90 else 115
	local delta = math.min(size * (1 - math.exp(-rate * dt)), math.rad(cap) * dt)
	return math.sign(error) * delta
end
return step
