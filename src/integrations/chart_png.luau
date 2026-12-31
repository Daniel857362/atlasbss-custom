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
		c = bit32.bxor(bit32.rshift(c, 8), crc[bit32.bxor(c % 256, string.byte(s, i))])
	end
	return be(#data) .. s .. be(bit32.bnot(c))
end
local glyph = {}
local chars = "ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789.:%/-+"
local codes =
	"7e1111117e 7f49494936 3e41414122 7f4141221c 7f49494941 7f09090901 3e4149497a 7f0808087f 00417f4100 2040403f00 7f08142241 7f40404040 7f020c027f 7f0408107f 3e4141413e 7f09090906 3e4151215e 7f09192946 4649494931 01017f0101 3f4040403f 1f2040201f 7f2018207f 6314081463 0304780403 6151494543 3e5149453e 00427f4000 4261514946 2141454b31 1814127f10 2745454539 3c4a494930 0171090503 3649494936 064949291e 0060600000 0036360000 2310080462 2010080402 0808080808 08083e0808"
for i, v in string.split(codes, " ") do
	glyph[chars:sub(i, i)] = v
end
return function(w, h, palette)
	local b = buffer.create((w + 1) * h)
	local function box(x, y, width, height, c)
		x, y, width, height = math.floor(x), math.floor(y), math.floor(width), math.floor(height)
		local left = math.max(0, x)
		local size = math.min(w, x + width) - left
		if size <= 0 then
			return
		end
		for j = math.max(0, y), math.min(h, y + height) - 1 do
			buffer.fill(b, j * (w + 1) + 1 + left, c, size)
		end
	end
	local function label(x, y, s, c, z)
		z = z or 2
		for ch in string.upper(s):gmatch(".") do
			local v = glyph[ch]
			if v then
				for i = 0, 4 do
					local col = tonumber(v:sub(2 * i + 1, 2 * i + 2), 16)
					for j = 0, 6 do
						if bit32.btest(col, 2 ^ j) then
							box(x + i * z, y + j * z, z, z, c)
						end
					end
				end
			end
			x += 6 * z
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
	return box, label, png
end
