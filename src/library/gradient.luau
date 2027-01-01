const function phase(t, a, b)
	t = t % (a + b)
	local ratio = if t < b then t / b else 1 - (t - b) / a
	return (1 - math.cos(math.pi * ratio)) / 2
end

const function bind(screen, config, utils)
	local frames = {}
	local subscriptions = {}
	local connection
	local elapsed = 0
	local a, b = 2000, 2000
	local sequence
	local midpoint
	local function decorate(obj)
		if not obj:IsA("Frame") then
			obj.BackgroundColor3 = midpoint
			return
		end
		local gradient = frames[obj]
		if not gradient then
			gradient = Instance.new("UIGradient")
			gradient.Name = "AtlasGradient"
			frames[obj] = gradient
			gradient.Destroying:Once(function()
				if frames[obj] == gradient then
					frames[obj] = nil
				end
			end)
			gradient.Parent = obj
		end
		gradient.Color = sequence
		obj.BackgroundColor3 = Color3.new(1, 1, 1)
	end

	local function stop()
		if connection then
			connection:Disconnect()
			connection = nil
		end
		for _, gradient in frames do
			gradient:Destroy()
		end
		table.clear(frames)
		utils.SetDecorator(nil)
		elapsed = 0
	end
	local function render(dt)
		if not screen.Enabled then
			return
		end
		elapsed = (elapsed + dt * 1000) % (a + b)
		local offset = Vector2.new(0.42 - 0.84 * phase(elapsed, a, b), 0)
		for _, gradient in frames do
			gradient.Offset = offset
		end
	end
	local function sync()
		local s = config.State
		local ok, primary = pcall(Color3.fromHex, s.color)
		if not ok then
			primary = utils.OriginalColor
		end
		utils.SetMainColor(primary)
		if not s.ui_gradient then
			stop()
			return
		end
		local valid, secondary = pcall(Color3.fromHex, s.gradient_secondary)
		if not valid then
			secondary = Color3.fromHex("#A855F7")
		end
		local black = Color3.new()
		primary = black:Lerp(primary, math.clamp(tonumber(s.gradient_strength_a) or 100, 0, 100) / 100)
		secondary = black:Lerp(secondary, math.clamp(tonumber(s.gradient_strength_b) or 100, 0, 100) / 100)
		a = math.clamp(tonumber(s.gradient_time_a) or 2000, 0.5, 5000)
		b = math.clamp(tonumber(s.gradient_time_b) or 2000, 0.5, 5000)
		midpoint = primary:Lerp(secondary, 0.5)
		sequence = ColorSequence.new(primary, secondary)
		utils.SetDecorator(decorate)
		render(0)
		if not connection then
			connection = require("@s/services").RunService.RenderStepped:Connect(render)
		end
	end
	for _, key in
		{
			"color",
			"ui_gradient",
			"gradient_secondary",
			"gradient_strength_a",
			"gradient_strength_b",
			"gradient_time_a",
			"gradient_time_b",
		}
	do
		table.insert(subscriptions, config.Subscribe(key, sync))
	end
	screen.Destroying:Once(function()
		for _, remove in subscriptions do
			remove()
		end
		stop()
	end)
	sync()
end
return { bind = bind, phase = phase }
