-- Indexed PNG with stored DEFLATE blocks. No HTTP renderer or native drawing API.
local function be(n)
	return string.char(bit32.extract(n, 24, 8), bit32.extract(n, 16, 8), bit32.extract(n, 8, 8), n % 256)
end
local crc = {}
for i = 0, 255 do
	local v = i
	for j = 1, 8 do
		v = bit32.bxor(bit32.rshift(v, 1), if v % 2 == 1 then 0xedb88320 else 0)
	end
	crc[i] = v
end
local function chunk(k, data)
	local s = k .. data
	local c = 0xffffffff
	for i = 1, #s do
		if i % 131072 == 0 and task then
			task.wait()
		end
		c = bit32.bxor(bit32.rshift(c, 8), crc[bit32.bxor(c % 256, string.byte(s, i))])
	end
	return be(#data) .. s .. be(bit32.bnot(c))
end
local icons = require("./chart_icons")
local font = require("./chart_font")
return function(w, h)
	local palette = {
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
	}
	w, h = w * 2, h * 2
	local b = buffer.create((w + 1) * h)
	local function box(x, y, width, height, c)
		x, y, width, height = math.round(x * 2), math.round(y * 2), math.round(width * 2), math.round(height * 2)
		local left = math.max(0, x)
		local size = math.min(w, x + width) - left
		if size <= 0 then
			return
		end
		for j = math.max(0, y), math.min(h, y + height) - 1 do
			buffer.fill(b, j * (w + 1) + 1 + left, c, size)
		end
	end
	-- Coverage ramps for text and strokes on the dark panels.
	local ramps = {}
	for c = 3, 24 do
		if c >= 11 and c <= 14 then
			continue
		end
		local ramp = { [0] = 1, [15] = c }
		ramps[c] = ramp
		for i = 1, 14 do
			if c > 10 and i % 2 == 0 then
				ramp[i] = ramp[i - 1]
				continue
			end
			local rgb = 0
			for _, shift in { 16, 8, 0 } do
				rgb = rgb * 256
					+ math.round(
						(bit32.extract(palette[2], shift, 8) * (15 - i) + bit32.extract(palette[c + 1], shift, 8) * i)
							/ 15
					)
			end
			ramp[i] = #palette
			table.insert(palette, rgb)
		end
	end
	local function label(x, y, s, c, z, center, outline)
		z = z or 2
		local size = ({ 24, 32, 44 })[z]
		local face = font[z]
		x, y = math.round(x * 2), math.round(y * 2) - math.floor(size * 0.1)
		s = string.upper(s)
		if center == "right" then
			for ch in s:gmatch(".") do
				x -= #(face[ch] or face["?"]) / size
			end
		elseif center then
			for ch in s:gmatch(".") do
				x -= #(face[ch] or face["?"]) / size / 2
			end
			x = math.round(x)
		end
		for ch in s:gmatch(".") do
			local mask = face[ch] or face["?"]
			local width = #mask / size
			for i = 0, #mask - 1 do
				local a = string.byte(mask, i + 1)
				if a > (if outline then 53 else 48) then
					local u, v = x + i % width, y + i // width
					if u >= 0 and u < w and v >= 0 and v < h then
						buffer.writeu8(
							b,
							v * (w + 1) + 1 + u,
							if outline then 0 else ramps[c][if a > 57 then a - 87 else a - 48]
						)
					end
				end
			end
			x += width
		end
	end
	local function line(x, y, u, v, c, r)
		x, y, u, v = x * 2, y * 2, u * 2, v * 2
		local dx, dy = u - x, v - y
		local len = math.max(dx * dx + dy * dy, 1e-10)
		for j = math.floor(math.min(y, v)) - 2, math.ceil(math.max(y, v)) + 2 do
			for i = math.floor(math.min(x, u)) - 2, math.ceil(math.max(x, u)) + 2 do
				local t = math.clamp(((i - x) * dx + (j - y) * dy) / len, 0, 1)
				local dist = math.sqrt((i - x - t * dx) ^ 2 + (j - y - t * dy) ^ 2)
				local a = math.round(math.min(1, r + 0.5 - dist) * 15)
				if a > 0 then
					local k = j * (w + 1) + 1 + i
					local old = buffer.readu8(b, k)
					local ramp = ramps[c]
					if old ~= c and (old < ramp[1] or old > ramp[14] or old < ramp[a] or a == 15) then
						buffer.writeu8(b, k, ramp[a])
					end
				end
			end
		end
	end
	local function png()
		local colors = ""
		for _, v in palette do
			colors ..= be(v):sub(2)
		end
		local s = buffer.tostring(b)
		local blocks = { "\120\001" }
		local a, d = 1, 0
		for i = 1, #s, 65535 do
			if i % 131070 == 1 and task then
				task.wait()
			end
			local t = s:sub(i, i + 65534)
			local n = #t
			table.insert(
				blocks,
				string.char(if i + n > #s then 1 else 0, n % 256, n // 256, 255 - n % 256, 255 - n // 256) .. t
			)
			for j = 1, n do
				a = (a + string.byte(t, j)) % 65521
				d = (d + a) % 65521
			end
		end
		return "\137PNG\r\n\26\n"
			.. chunk("IHDR", be(w) .. be(h) .. string.char(8, 3, 0, 0, 0))
			.. chunk("PLTE", colors)
			.. chunk("IDAT", table.concat(blocks) .. be(d * 65536 + a))
			.. chunk("IEND", "")
	end
	local offset = #palette
	for _, color in icons.palette do
		table.insert(palette, color)
	end
	assert(#palette <= 256)
	local function icon(id, x, y, side)
		local pixels = icons[id]
		if not pixels then
			return false
		end
		local size = math.sqrt(#pixels)
		local n = side * 2
		for j = 0, n - 1 do
			local row = math.floor((j + 0.5) * size / n) * size
			local dest = (2 * y + j) * (w + 1) + 1 + 2 * x - side
			for i = 0, n - 1 do
				local index = string.byte(pixels, row + math.floor((i + 0.5) * size / n) + 1) - 35
				buffer.writeu8(b, dest + i, offset + index)
			end
		end
		return true
	end
	return box, label, png, line, icon
end
