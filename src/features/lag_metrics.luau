-- Quarter-ms bins to 1 s, 10 ms to 2 s, then one overflow bin. The sums retain long stalls.
local M = {}
local B = 4101
function M.window(start, mem, previous)
	local h = previous and previous.h or table.create(B, 0)
	local sums = previous and previous.sums or table.create(B, 0)
	if previous then
		for i = 1, B do
			h[i] = 0
			sums[i] = 0
		end
	end
	return {
		start = start,
		first = mem,
		n = 0,
		ms = 0,
		min = math.huge,
		max = 0,
		h = h,
		sums = sums,
		stutters = 0,
		freezes = 0,
		peaks = {},
		stMax = 0,
		frMax = 0,
		cycle = 0,
		calls = 0,
		cycleMax = 0,
	}
end
function M.frame(w, dt, st, fr)
	if not (dt > 0 and dt < math.huge) then
		return
	end
	local ms = dt * 1000
	local i = if ms <= 1000 then math.max(1, math.ceil(ms * 4)) else math.min(B, 4000 + math.ceil((ms - 1000) / 10))
	w.n += 1
	w.ms += ms
	w.min = math.min(ms, w.min)
	w.max = math.max(ms, w.max)
	w.h[i] += 1
	w.sums[i] += ms
	if ms <= st then
		return
	end
	local frozen = ms > fr
	if w.lastSpike then
		local gap = (w.ms - w.lastSpike) / 1000
		if gap >= 1 and w.gap and math.abs(gap - w.gap) <= w.gap * 0.1 then
			w.similar += 1
			if w.similar >= 3 then
				w.period = w.gap
			end
		else
			w.similar = 1
			w.gap = gap
		end
	end
	w.lastSpike = w.ms
	if frozen then
		w.freezes += 1
	else
		w.stutters += 1
	end
	local p = w.peaks
	if ms > (frozen and w.frMax or w.stMax) or #p < 3 or ms > p[3].ms then
		local at = os.time()
		if frozen and ms > w.frMax then
			w.frMax = ms
			w.frAt = at
		end
		if not frozen and ms > w.stMax then
			w.stMax = ms
			w.stAt = at
		end
		if #p < 3 or ms > p[3].ms then
			local j = math.min(3, #p + 1)
			while j > 1 and ms > p[j - 1].ms do
				p[j] = p[j - 1]
				j -= 1
			end
			p[j] = { ms = ms, at = at }
		end
	end
end
function M.snapshot(w, now, mem)
	if w.n == 0 then
		return nil
	end
	local tail = math.ceil(w.n * 0.01)
	local seen, sum, p95 = 0, 0, nil
	for i = B, 1, -1 do
		local n = w.h[i]
		if n > 0 then
			if seen < tail then
				sum += w.sums[i] * math.min(tail - seen, n) / n
			end
			seen += n
			if seen > w.n - math.ceil(0.95 * w.n) then
				p95 = w.sums[i] / n
				break
			end
		end
	end
	local r = {
		period = w.period,
		time = now,
		stamp = os.time(),
		first = w.first,
		last = mem,
		seconds = now - w.start,
		fps = w.n * 1000 / w.ms,
		min = 1000 / w.max,
		max = 1000 / w.min,
		low = 1000 * tail / sum,
		avg = w.ms / w.n,
		p95 = p95,
		worst = w.max,
		peaks = table.clone(w.peaks),
		stutters = w.stutters,
		freezes = w.freezes,
		stMax = w.stMax,
		frMax = w.frMax,
		stAt = w.stAt,
		frAt = w.frAt,
		cycle = if w.calls > 0 then w.cycle / w.calls else nil,
		cycleMax = if w.calls > 0 then w.cycleMax else nil,
	}
	return r
end
function M.history()
	return { head = 0, count = 0, rows = {}, growth = 0 }
end
function M.push(h, r)
	local last = h.rows[h.head]
	h.growth = if last and last.last.lua and r.last.lua and r.last.lua > last.last.lua then h.growth + 1 else 0
	h.base = h.base or r
	h.head = h.head % 302 + 1
	h.rows[h.head] = r
	h.count = math.min(302, h.count + 1)
end
function M.list(h, since)
	local rows = {}
	local prev
	for j = h.count - 1, 0, -1 do
		local r = h.rows[(h.head - j - 1) % 302 + 1]
		if r.time > since then
			table.insert(rows, r)
		else
			prev = r
		end
	end
	return rows, prev
end
return M
