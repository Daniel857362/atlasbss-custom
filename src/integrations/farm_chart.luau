local canvas = require("@s/integrations/chart_png")
local names = {
	"Blue Boost",
	"Red Boost",
	"White Boost",
	"Haste",
	"Focus",
	"Bomb Combo",
	"Balloon Aura",
	"Inspire",
	"Reindeer Guidance",
	"Honey Mark",
	"Pollen Mark",
	"Festive Mark",
	"Pop Star Aura",
	"Melody",
	"Bear Morph",
	"Baby Love",
	"Jelly Bean Sharing Bonus",
	"Guiding Star Aura",
	"Scorching Star Aura",
	"Precision",
	"Wealth Clock",
	"Balloon Blessing",
	"Bubble Bloat",
	"Tide Blessing",
	"Puppy Love",
	"Mondo Chick Blessing",
}
local colors = { 8, 9, 3, 3, 15, 16, 17, 18, 19, 20, 18, 19, 21, 3, 22, 23, 24, 6, 9, 9 }
local labels = {
	"BOOST",
	"",
	"",
	"HASTE",
	"FOCUS",
	"BOMB",
	"AURA",
	"INSPIRE",
	"REINDEER",
	"HONEY",
	"POLLEN",
	"FESTIVE",
	"POP STAR",
	"MELODY",
	"BEAR",
	"BABY",
	"JELLY",
	"GUIDING",
}
local function liveValue(row, i)
	local v = row.values[i]
	if not v or v <= 0 then
		return "0"
	end
	if i == 23 or i == 24 then
		local remaining = (row.expiry[i] or row.t) - row.t
		if remaining <= 0 then
			return "0"
		end
		local duration = row.durations[i] or (if i == 24 then 14400 else 9000)
		local f = math.clamp(remaining / duration, 0, 1)
		local multiplier = if i == 24 then 1.01 + 0.19 * f else 1 + 5 * f
		return string.format("X%.2f", math.floor(multiplier * 100 + 0.5) / 100)
	end
	return "X" .. v
end
local function analyze(rows, i)
	local active, area, peak, known = 0, 0, 0, 0
	local runs = {}
	local farm, uptime = 0, 0
	for j, r in rows do
		local v = r.values[i]
		if v then
			peak = math.max(v, peak)
		end
		local nextRow = rows[j + 1]
		if not nextRow or not v or nextRow.dt > 2.5 then
			continue
		end
		local dt = nextRow.dt
		known += dt
		if r.m == 1 then
			farm += dt
		end
		if v > 0 then
			local stop = math.min(nextRow.t, r.expiry[i] or nextRow.t)
			local secs = math.max(0, stop - r.t)
			active += secs
			if r.m == 1 then
				uptime += secs
			end
			area += secs * v
			local tail = runs[#runs]
			if tail and tail.to == r.t and tail.v == v then
				tail.to = stop
			elseif secs > 0 then
				table.insert(runs, { from = r.t, to = stop, v = v })
			end
		end
	end
	return {
		perMinute = if farm > 0 then 60 * uptime / farm else nil,
		active = active,
		known = known,
		mean = area / math.max(0.001, known),
		peak = peak,
		runs = runs,
	}
end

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
		local r = { t = t, g = gain, b = bag, m = mode, dt = dt, values = {}, expiry = {}, durations = {} }
		for i, name in names do
			local ok, start, count, remaining, duration = pcall(buff, name)
			if ok then
				r.values[i] = if start then math.max(1, tonumber(count) or 1) else 0
				if remaining then
					r.expiry[i] = t + remaining
					if (i == 23 or i == 24) and duration and duration > 0 then
						r.durations[i] = duration
					end
				end
			end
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
	local function render(bag, buffs, activity, extra)
		extra = extra or {}
		local last = rows[#rows]
		if not last then
			return
		end
		local first = rows[1]
		local span = last.t - first.t
		local gain = last.g - first.g
		local period = math.max(60, span)
		local activeCount = 0
		for i, v in last.values do
			if v > 0 and (i ~= 22 or extra.balloon) then
				activeCount += 1
			end
		end
		local liveHeight = math.max(257, 144 + activeCount * 18)
		local height = if buffs
			then math.max(
				1494,
				714 + liveHeight + 12 + (if extra.nectars then 158 else 0) + (if extra.planters then 172 else 0) + 134
			)
			else 560
		local box, text, png, line, icon = canvas(1120, height, {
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
			0x33ef12,
			0xaaaaaa,
			0x5067ff,
			0xffee14,
			0xee3830,
			0xff9d20,
			0x148bda,
			0xa76541,
			0x83dcf0,
			0xff92cc,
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
					if (key == "rate" or points == rows and key == "g") and activity then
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
		local function radial(cx, cy, r, hole, fractions, inks)
			for j = -r * 2, r * 2 do
				for i = -r * 2, r * 2 do
					local d = i * i + j * j
					if d <= 4 * r * r and d >= 4 * hole * hole then
						local angle = (math.atan2(i, -j) / (2 * math.pi)) % 1
						local col = 2
						for k, f in fractions do
							angle -= f
							if angle < 0 then
								col = inks[k]
								break
							end
						end
						box(cx + i / 2, cy + j / 2, 0.5, 0.5, col)
					end
				end
			end
		end
		local function ticks(x, y, w, duration)
			for k = 0, 6 do
				local offset = duration * (6 - k) / 6
				text(
					x + w * k / 6,
					y,
					if k == 6
						then "NOW"
						elseif duration >= 7200 then string.format("-%.1fH", offset / 3600)
						elseif duration >= 360 then "-" .. math.round(offset / 60) .. "M"
						else "-" .. math.round(offset) .. "S",
					4,
					1,
					true
				)
			end
		end
		if buffs then
			local y = if bag then 423 else 276
			panel(16, y, 762, 1054, "BUFF UPTIME")
			local top = y + 42
			local function pos(t)
				return 105 + 648 * math.clamp(1 - (last.t - t) / period, 0, 1)
			end
			for _, i in { 1, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18 } do
				local stack = i <= 9
				local h = if i == 1 then 100 elseif stack then 78 else 44
				local base = top + h - 2
				box(105, top, 648, h, 0)
				for k = 0, 6 do
					box(105 + 108 * k, top, 0.5, h, 2)
				end
				if stack then
					box(105, top + h / 2, 648, 0.5, 2)
				end
				local scale = if i == 8 then 5 else 10
				local data = {}
				for j = i, if i == 1 then 3 else i do
					local a = analyze(rows, j)
					data[j] = a
					scale = math.max(scale, a.peak)
				end
				for k, row in rows do
					if k > 1 and (row.dt > 2.5 or not rows[k - 1].values[i]) then
						local x = pos(rows[k - 1].t)
						box(x, top, math.max(0.5, pos(row.t) - x), h, 2)
					end
				end
				for j = i, if i == 1 then 3 else i do
					local a = data[j]
					local c = colors[j]
					local prev, oldY
					for _, run in a.runs do
						local x, u = pos(run.from), pos(run.to)
						if stack then
							local v = base - (h - 4) * run.v / scale
							if j == i then
								box(
									x,
									v,
									u - x,
									base - v,
									if c == 8 then 12 elseif c == 15 then 11 elseif c == 18 then 13 else 2
								)
							end
							if prev and prev < x then
								line(prev, oldY, prev, base, c, 0.9)
							end
							if run.from > first.t then
								line(x, if prev == x then oldY else base, x, v, c, 0.9)
							end
							line(x, v, u, v, c, 1)
							prev, oldY = u, v
						else
							box(x, top + 2, math.max(0.5, u - x), h - 4, c)
						end
					end
					if prev and prev < 753 then
						line(prev, oldY, prev, base, c, 0.9)
					end
					if stack then
						text(
							60,
							top + 2 + (j - i) * 12,
							if a.known > 0 then string.format("X%.3f", a.mean) else "--",
							c,
							1,
							true
						)
					else
						text(
							60,
							top + 1,
							if a.perMinute then string.format("%.1fS/M", a.perMinute) else "--",
							c,
							1,
							true
						)
					end
				end
				if stack then
					text(60, base - 12, "X0-" .. scale, 3, 1, true)
				end
				local size = if stack then 36 else 28
				local iy = if stack then base - 16 - size else top + 14
				if not icon(i, 60, iy, size) then
					text(60, iy + 6, labels[i], 3, 1, true)
				end
				top += h + 2
			end
			ticks(105, top + 5, 648, period)
		end
		local function summary(y, title, amount, duration, counts, points)
			panel(792, y, 312, if buffs then 318 else 236, title)
			for i, pair in
				{
					{ "EARNED", number(amount) },
					{ "PER HOUR", number(amount * 3600 / math.max(1, duration)) },
					{ "TIME", time(duration) },
				}
			do
				text(808, y + 18 + i * 24, pair[1], 4)
				text(948, y + 18 + i * 24, pair[2], if i == 1 then 5 else 3)
			end
			if activity then
				local fractions = {}
				for i, name in { "GATHER", "CONVERT", "OTHER" } do
					local f = counts[i] / math.max(1, duration)
					fractions[i] = f
					local yy = y + 129 + 26 * (i - 1)
					text(904, yy, name, 4 + i, 1)
					text(977, yy, time(counts[i]), 3, 1)
					text(1050, yy, math.round(f * 100) .. "%", 4, 1)
				end
				radial(849, y + 161, 39, 0, fractions, { 5, 6, 7 })
			end
			if buffs then
				local sy = if activity then y + 218 else y + 120
				local sh = y + 284 - sy
				box(814, sy, 266, sh, 0)
				local dur = math.max(60, last.t - points[1].t)
				series(points, "g", 814, sy, 266, sh, dur, math.max(1, last.g - points[1].g), 8, points[1].g, 12)
				ticks(814, y + 295, 266, dur)
			end
		end
		local points = table.clone(history)
		table.insert(points, last)
		summary(54, "LAST HOUR", gain, span, times, rows)
		summary(if buffs then 384 else 302, "SESSION", last.g, last.t, totals, points)
		if not buffs then
			panel(16, 423, 762, 115, "SESSION GAIN / 12H")
			text(32, 462, "+" .. number(last.g - points[1].g) .. " / " .. time(last.t - points[1].t), 4, 1)
			series(
				points,
				"g",
				32,
				479,
				730,
				43,
				math.max(120, last.t - points[1].t),
				math.max(1, last.g - points[1].g),
				8,
				points[1].g,
				12
			)
		else
			local y = 714
			panel(792, y, 312, liveHeight, "BUFFS   /   NOW")
			local live = if extra.balloon then { 21, 22, 23, 24, 26 } else { 21, 23, 24, 26 }
			for k, i in live do
				local x = math.round(798 + (k - 0.5) * 300 / #live)
				icon(i, x, y + 40, 52)
				local label = liveValue(last, i)
				for dx = -2, 2 do
					for dy = -2, 2 do
						if dx * dx + dy * dy <= 5 then
							text(x + 25 + dx / 2, y + 79 + dy / 2, label, 3, 1, "right", true)
						end
					end
				end
				text(x + 25, y + 79, label, 3, 1, "right")
			end
			text(810, y + 115, "EFFECT", 4, 1)
			text(960, y + 115, "STACK", 4, 1)
			text(1026, y + 115, "LEFT", 4, 1)
			local n = 0
			for i, name in names do
				if i == 22 and not extra.balloon then
					continue
				end
				local v = last.values[i]
				if v and v > 0 then
					local yy = y + 136 + n * 18
					text(
						810,
						yy,
						if i == 17 then "JELLY BEAN SHARE" elseif i == 26 then "MONDO BLESSING" else name,
						colors[i] or 3,
						1
					)
					text(960, yy, liveValue(last, i), 3, 1)
					text(1026, yy, if last.expiry[i] then time(math.max(0, last.expiry[i] - last.t)) else "--", 4, 1)
					n += 1
				end
			end
			if n == 0 then
				text(810, y + 140, "NO ACTIVE EFFECTS", 4, 1)
			end
			y += liveHeight + 12
			if extra.nectars then
				panel(792, y, 312, 146, "NECTARS   /   24H")
				for i, key in { "COM", "MOT", "SAT", "REF", "INV" } do
					local x = 830 + (i - 1) * 59
					local f = math.clamp(extra.nectars[i] / 24, 0, 1)
					local c = ({ 8, 10, 3, 5, 9 })[i]
					radial(x, y + 64, 24, 19, { f }, { c })
					text(x, y + 59, math.round(f * 100) .. "%", 3, 1, true)
					icon(key, x, y + 94, 18)
					text(x, y + 119, key, c, 1, true)
				end
				y += 158
			end
			if extra.planters then
				panel(792, y, 312, 160, "PLANTERS")
				for i, p in extra.planters do
					local x = 848 + (i - 1) * 100
					local short = p.name:gsub(" Planter$", ""):gsub("The Planter [Oo]f Plenty", "Plenty")
					icon(p.name:gsub(" of ", " Of "), x, y + 34, 48)
					text(x, y + 87, short, 3, 1, true)
					text(x, y + 104, p.field:gsub(" Field$", ""):gsub(" Forest$", ""):gsub(" Patch$", ""), 4, 1, true)
					text(x, y + 120, p.percent .. "%", 5, 1, true)
					box(x - 37, y + 138, 74, 4, 2)
					box(x - 37, y + 138, 0.74 * p.percent, 4, 5)
				end
				y += 172
			end
			panel(792, y, 312, 118, "STATS   /   WINDOW")
			local coverage = analyze(rows, 1).known
			text(808, y + 41, "SAMPLES", 4, 1)
			text(1010, y + 41, tostring(#rows), 3, 1)
			text(808, y + 63, "OBSERVED", 4, 1)
			text(1010, y + 63, time(coverage), 3, 1)
			text(808, y + 85, "NO SAMPLE", 4, 1)
			text(1010, y + 85, time(math.max(0, span - coverage)), 6, 1)
		end
		return png()
	end
	return {
		sample = sample,
		metrics = function(i)
			return analyze(rows, i)
		end,
		render = render,
	}
end
