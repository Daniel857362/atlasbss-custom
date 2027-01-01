local canvas = require("./chart_png")

local function render(data)
	local nectar, plants = data.nectars, data.planters
	if #nectar + #plants == 0 then
		return
	end
	local both = #nectar > 0 and #plants > 0
	local w = if both then 430 elseif #plants > 0 then 252 else 178
	local h = 52 + math.max(#nectar * 36, #plants * 60)
	local box, text, png, _, icon = canvas(w, h)
	box(0, 0, w, h, 1)
	if both then
		box(177, 14, 1, h - 28, 2)
	end
	if #nectar > 0 then
		local edge = if both then 160 else w - 18
		text(16, 15, "Nectars", 3)
		for i, n in nectar do
			local y = 45 + (i - 1) * 36
			local key = string.upper(n.name:sub(1, 3))
			assert(icon(key, 27, y, 22))
			text(edge, y + 4, n.time, 8, 2, "right")
		end
	end
	if #plants > 0 then
		local x = if both then 194 else 16
		text(x, 15, "Planters", 3)
		for i, p in plants do
			local y = 45 + (i - 1) * 60
			assert(icon(p.name:gsub(" of ", " Of "), x + 21, y, 42))
			text(w - 16, y + 13, (p.time:gsub(" · ", "  ")), 5, 2, "right")
		end
	end
	return png()
end

return function(payload, data, http)
	local image = render(data)
	if not image then
		return
	end
	local embed = table.clone(payload.embeds[1])
	local fields = {}
	for _, f in embed.fields do
		if
			f.name ~= "Nectars:"
			and f.name ~= "Planters:"
			and f.name ~= "Нектары:"
			and f.name ~= "Плантеры:"
		then
			table.insert(fields, f)
		end
	end
	embed.fields = if #fields > 0 then fields else nil
	embed.image = { url = "attachment://garden.png" }
	local request = table.clone(payload)
	request.embeds = { embed }
	local boundary = "Atlas" .. http:GenerateGUID(false)
	local body = table.concat({
		"--" .. boundary,
		'Content-Disposition: form-data; name="payload_json"',
		"Content-Type: application/json",
		"",
		http:JSONEncode(request),
		"--" .. boundary,
		'Content-Disposition: form-data; name="files[0]"; filename="garden.png"',
		"Content-Type: image/png",
		"",
		image,
		"--" .. boundary .. "--",
		"",
	}, "\r\n")
	return body, "multipart/form-data; boundary=" .. boundary
end
