local function num(x)
	return if x then string.format("%.1f", x) else "-"
end
local function delta(a, b)
	return if a and b then b - a else nil
end
local function clock(t)
	return if t then os.date("%H:%M:%S", t) else "-"
end
local function top(tags)
	local order = {}
	for k in tags do
		table.insert(order, k)
	end
	table.sort(order, function(a, b)
		return tags[a] > tags[b]
	end)
	return order
end
local function code(lines)
	return "```\n" .. table.concat(lines, "\n") .. "\n```"
end
return function(rows, base, prev, growth, cleanup, alert, partial)
	local cur = rows[#rows]
	if not cur then
		return nil
	end
	base = base or cur
	prev = rows[#rows - 1] or prev
	local fields = {}
	local fence = string.rep(string.char(96), 3)
	local function add(name, value)
		if utf8.len(value) > 1000 then
			local stop = utf8.offset(value, 991)
			value = value:sub(1, stop - 1) .. "…" .. (if value:sub(1, 3) == fence then "\n" .. fence else "")
		end
		table.insert(fields, { name = name, value = value, inline = false })
	end
	local lines = { "Metric        Base     Prev      Now    Delta" }
	local function metric(name, read)
		local x, y, z = if partial and base == cur then nil else read(base), prev and read(prev), read(cur)
		table.insert(lines, string.format("%-10s%8s%9s%9s%9s", name, num(x), num(y), num(z), num(delta(y, z))))
	end
	for _, pair in
		{
			{ "FPS avg", "fps" },
			{ "FPS min", "min" },
			{ "FPS max", "max" },
			{ "1% low", "low" },
			{ "Frame ms", "avg" },
			{ "p95 ms", "p95" },
			{ "Max ms", "worst" },
			{ "Stutters", "stutters" },
			{ "Freezes", "freezes" },
			{ "Sample ms", "cycle" },
			{ "Sample max", "cycleMax" },
		}
	do
		metric(pair[1], function(r)
			return r[pair[2]]
		end)
	end
	for _, k in { "lua", "total", "instances", "workspace", "effects", "debris", "gui" } do
		metric(k, function(r)
			return r.last[k]
		end)
	end
	add(
		"Samples • "
			.. (if partial and base == cur then "-" else clock(base.stamp))
			.. " / "
			.. clock(prev and prev.stamp)
			.. " / "
			.. clock(cur.stamp)
			.. (partial and " *" or ""),
		code(lines)
	)
	local timeline = { "Time     FPS  Low  p95  St Fr  Lua MB   diff" }
	local peaks = {}
	local st, fr, stMax, frMax, stAt, frAt = 0, 0, 0, 0
	local step = math.max(1, math.ceil(#rows / 12))
	local spikes = {}
	for i, r in rows do
		st += r.stutters
		fr += r.freezes
		if r.stMax > stMax then
			stMax, stAt = r.stMax, r.stAt
		end
		if r.frMax > frMax then
			frMax, frAt = r.frMax, r.frAt
		end
		for _, p in r.peaks do
			table.insert(peaks, p)
		end
		if r.frAt then
			table.insert(spikes, r.frAt)
		end
		if i == #rows or (i - 1) % step == 0 then
			table.insert(
				timeline,
				string.format(
					"%s %4.0f %4.0f %4.0f %3d %2d %7s %6s",
					clock(r.stamp),
					r.fps,
					r.low,
					r.p95,
					r.stutters,
					r.freezes,
					num(r.last.lua),
					num(delta(r.first.lua, r.last.lua))
				)
			)
		end
	end
	add(
		"Trend • "
			.. #rows
			.. " samples • step "
			.. step
			.. " • latest "
			.. math.floor(cur.seconds)
			.. " s",
		code(timeline)
	)
	table.sort(peaks, function(a, b)
		return a.ms > b.ms
	end)
	local p = {}
	for i = 1, math.min(3, #peaks) do
		table.insert(p, clock(peaks[i].at) .. " " .. num(peaks[i].ms) .. " ms")
	end
	add(
		"Frame time spikes",
		string.format(
			"Stutters %d • %s ms %s\nFreezes %d • %s ms %s\n%s",
			st,
			num(stMax),
			clock(stAt),
			fr,
			num(frMax),
			clock(frAt),
			table.concat(p, " · ")
		)
	)
	local m = cur.last
	local tags, why = {}, {}
	local jump, tag = 0, nil
	for i, k in top(m.tags) do
		local d = delta(prev and prev.last.tags[k], m.tags[k])
		if d and d > jump then
			jump, tag = d, k
		end
		if i <= 4 then
			table.insert(tags, k .. " " .. num(m.tags[k]) .. " (" .. num(d) .. ")")
		end
	end
	local sizes = {}
	for k, v in m.sizes do
		table.insert(sizes, k .. " " .. v)
	end
	table.sort(sizes)
	add(
		"Memory • MB (change since previous sample)",
		"Lua "
			.. num(cur.first.lua)
			.. " → "
			.. num(m.lua)
			.. " • Δ "
			.. num(delta(cur.first.lua, m.lua))
			.. "\n"
			.. (#tags > 0 and table.concat(tags, " · ") or "Memory tags unavailable")
			.. "\nAtlas • "
			.. table.concat(sizes, " · ")
	)
	if growth >= 3 then
		table.insert(
			why,
			"Lua heap grew for "
				.. growth
				.. " consecutive samples. Change from baseline: "
				.. num(delta(base.last.lua, m.lua))
				.. " MB."
		)
	end
	if jump >= 16 then
		table.insert(why, tag .. " grew by " .. num(jump) .. " MB since the previous sample.")
	end
	for _, k in { "workspace", "debris", "effects", "gui", "instances" } do
		local d = delta(prev and prev.last[k], m[k])
		if d and d >= 20 then
			table.insert(why, k .. " +" .. d .. " since the previous sample.")
		end
	end
	if cur.period then
		table.insert(why, "Frame time spikes occurred roughly every " .. num(cur.period) .. " s.")
	end
	local n = #spikes
	if n >= 4 then
		local gap = (spikes[n] - spikes[n - 3]) / 3
		if
			gap > 0
			and math.abs(spikes[n - 1] - spikes[n - 2] - gap) < gap * 0.1
			and math.abs(spikes[n] - spikes[n - 1] - gap) < gap * 0.1
			and math.abs(spikes[n - 2] - spikes[n - 3] - gap) < gap * 0.1
		then
			table.insert(
				why,
				"Peak freezes across four samples occurred roughly every "
					.. num(gap)
					.. " s."
			)
		end
	end
	if cur.fps < base.fps * 0.8 then
		table.insert(why, "FPS fell below baseline by " .. num(base.fps - cur.fps) .. ".")
	end
	if m.sizes.tokens and prev and prev.last.sizes.tokens and m.sizes.tokens - prev.last.sizes.tokens > 100 then
		table.insert(
			why,
			"Token records increased by "
				.. (m.sizes.tokens - prev.last.sizes.tokens)
				.. "."
		)
	end
	add(
		"Possible causes",
		#why > 0 and table.concat(why, "\n")
			or "No sustained growth detected in available metrics."
	)
	add("Anti Lag", cleanup)
	return {
		allowed_mentions = { parse = {} },
		embeds = {
			{
				author = { name = alert and "Atlas • Low FPS" or "Atlas • Lag Analytics" },
				color = alert and 15105570 or 0x383B46,
				fields = fields,
				footer = {
					text = "Delta vs previous sample • * partial sample • client time • Sample = Atlas stats collection",
				},
			},
		},
	}
end
