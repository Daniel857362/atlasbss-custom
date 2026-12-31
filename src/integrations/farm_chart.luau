local canvas = require("@s/integrations/chart_png")
local names = { "Focus", "Haste", "Melody", "Baby Love", "Blue Boost", "Red Boost", "Precision", "Inspire" }
return function(number, time)
	local rows, history = {}, {}
	local totals = { 0, 0, 0 }
	local function sample(t, gain, bag, mode, buff)
		local prev = rows[#rows]
		if prev and t < prev.t then
			rows, history, totals = {}, {}, { 0, 0, 0 }
			prev = nil
		end
		if prev and t <= prev.t then
			return
		end
		local dt = if prev then t - prev.t else 0
		if dt > 15 then
			mode = 3
		end
		totals[mode] += dt
		local r = { t = t, g = gain, b = bag, m = mode, dt = dt, values = {} }
		for i, name in names do
			local ok, start, count = pcall(buff, name)
			r.values[i] = if ok and start then tonumber(count) or 1 else 0
		end
		table.insert(rows, r)
		while #rows > 1 and rows[2].t <= t - 3600 do
			table.remove(rows, 1)
		end
		if #history == 0 or t - history[#history].t >= 120 then
			table.insert(history, r)
		end
		while #history > 1 and history[2].t <= t - 43200 do
			table.remove(history, 1)
		end
	end
	local function render(bag, buffs, activity)
		local last = rows[#rows]
		if not last then
			return
		end
		local first = rows[1]
		local span = last.t - first.t
		local gain = last.g - first.g
		local period = math.max(60, span)
		local height = if buffs then 822 else 560
		local box, text, png, line = canvas(1120, height, {
			0x141418,
			0x242429,
			0x34343c,
			0xf3f4fa,
			0xb0b3c4,
			0x98ed73,
			0xffc448,
			0x8193ae,
			0x65bafa,
			0xf6686a,
			0xc4a2ff,
			0x385c40,
			0x28455d,
			0x86692e,
			0x45505e,
		})
		text(24, 18, "ATLAS / FARM REPORT", 3, 3)
		text(810, 22, "WINDOW " .. time(span), 4)
		local function panel(x, y, w, h, title)
			box(x, y, w, h, 1)
			text(x + w / 2, y + 12, title, 3, 2, true)
		end
		local function axis(y, h)
			for j = 0, 4 do
				box(105, y + h * j / 4, 650, 1, 2)
			end
			for j = 0, 6 do
				local x = 105 + 108 * j
				box(x, y, 1, h, 2)
				text(
					x,
					y + h + 9,
					if j == 6
						then "NOW"
						elseif period >= 360 then "-" .. math.round(period * (6 - j) / 360) .. "M"
						else "-" .. math.round(period * (6 - j) / 6) .. "S",
					4,
					1,
					true
				)
			end
		end
		local function series(points, key, x, y, w, h, limit, scale, color, base, fill)
			local endT = last.t
			local px, py
			local strokes = {}
			for _, r in points do
				local xx = x + w * math.clamp(1 - (endT - r.t) / limit, 0, 1)
				local val = math.clamp((r[key] - base) / scale, 0, 1)
				local yy = y + h - h * val
				local c = if key == "b" and val >= 0.9 then 9 elseif key == "b" and val >= 0.7 then 6 else color
				if px then
					local shade = fill
					if key == "rate" and activity then
						c = 4 + r.m
						shade = ({ 11, 13, 14 })[r.m]
					end
					if shade and xx > px then
						for a = math.ceil(px * 2), math.ceil(xx * 2) - 1 do
							local top = py + (yy - py) * (a / 2 - px) / (xx - px)
							box(a / 2, top, 0.5, y + h - top, shade)
						end
					end
					table.insert(strokes, { px, py, xx, yy, c })
				end
				px, py = xx, yy
			end
			for _, seg in strokes do
				line(seg[1], seg[2], seg[3], seg[4], seg[5], if key == "stack" then 1 else 1.5)
			end
		end
		local peak = 0
		local times = { 0, 0, 0 }
		local index = 1
		for i, r in rows do
			if i > 1 then
				times[r.m] += r.dt
			end
			while index + 1 < i and rows[index + 1].t <= r.t - 60 do
				index += 1
			end
			local ref = rows[index]
			r.rate = (r.g - ref.g) / math.max(1, r.t - ref.t)
			peak = math.max(peak, r.rate)
		end
		panel(16, 54, 762, 210, "HONEY/SEC   /   60S ROLLING AVG")
		axis(100, 132)
		for j = 0, 3 do
			text(29, 95 + j * 33, number(peak * (4 - j) / 4), 4, 1)
		end
		text(29, 226, "0", 4, 1)
		series(rows, "rate", 105, 100, 648, 132, period, math.max(1, peak), 5, 0, 11)
		if span < 5 then
			text(300, 152, "COLLECTING SAMPLES", 4)
		end
		if bag then
			panel(16, 276, 762, 135, "BACKPACK")
			axis(316, 70)
			text(34, 316, "100%", 4)
			text(44, 345, "50%", 4)
			text(55, 374, "0%", 4)
			series(rows, "b", 105, 316, 648, 70, period, 1, 5, 0, 11)
		end
		if buffs then
			local y = if bag then 423 else 276
			panel(16, y, 762, 383, "BUFF UPTIME   /   ACTIVE TIME AND STACKS")
			for i, name in names do
				local on, max = 0, 1
				for j, r in rows do
					r.stack = r.values[i]
					if j > 1 and r.stack > 0 and r.dt <= 15 then
						on += r.dt
					end
					max = math.max(max, r.stack)
				end
				local yy = y + 44 + (i - 1) * 42
				box(205, yy, 548, 35, 0)
				text(32, yy + 1, name, 3)
				text(32, yy + 21, math.round(on * 100 / math.max(1, span)) .. "%   MAX X" .. max, 4, 1)
				series(rows, "stack", 205, yy + 2, 547, 29, period, max, ({ 8, 3, 10, 6, 8, 9, 5, 6 })[i], 0, nil)
			end
		end
		local function summary(y, title, amount, duration, counts)
			panel(792, y, 312, 236, title)
			text(808, y + 46, "EARNED", 4)
			text(928, y + 46, number(amount), 5)
			text(808, y + 70, "PER HOUR", 4)
			text(928, y + 70, number(amount * 3600 / math.max(1, duration)), 3)
			text(808, y + 94, "TIME", 4)
			text(928, y + 94, time(duration), 3)
			if activity then
				local x = 808
				for i, name in { "GATHER", "CONVERT", "OTHER" } do
					local f = counts[i] / math.max(1, duration)
					box(x, y + 126, 280 * f, 9, 4 + i)
					x += 280 * f
					text(808, y + 148 + 25 * (i - 1), name, 4 + i)
					text(912, y + 148 + 25 * (i - 1), time(counts[i]), 3)
					text(1030, y + 148 + 25 * (i - 1), math.round(f * 100) .. "%", 4)
				end
			end
		end
		summary(54, "LAST HOUR", gain, span, times)
		summary(302, "SESSION", last.g, last.t, totals)
		local yy = if buffs then 550 else 423
		local xx = if buffs then 792 else 16
		local w = if buffs then 312 else 762
		local h = if buffs then 256 else 115
		panel(xx, yy, w, h, "SESSION GAIN / 12H")
		local points = table.clone(history)
		table.insert(points, last)
		text(xx + 16, yy + 39, "+" .. number(last.g - points[1].g) .. " / " .. time(last.t - points[1].t), 4, 1)
		series(
			points,
			"g",
			xx + 16,
			yy + 56,
			w - 32,
			h - 72,
			math.max(120, last.t - points[1].t),
			math.max(1, last.g - points[1].g),
			8,
			points[1].g,
			12
		)
		return png()
	end
	return { sample = sample, render = render }
end
