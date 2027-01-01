local canvas = require("./chart_png")

local function render(data)
	local nectar, plants = data.nectars, data.planters
	if #nectar + #plants == 0 then
		return
	end
	local both = #nectar > 0 and #plants > 0
	local w = if both then 572 else 346
	local h = 52 + math.max(#nectar * 36, #plants * 60)
	local box, text, png, _, icon = canvas(w, h)
	box(0, 0, w, h, 1)
	if both then
		box(259, 14, 1, h - 28, 2)
	end
	if #nectar > 0 then
		local edge = if both then 242 else w - 18
		text(16, 15, "Nectars", 3)
		for i, n in nectar do
			local y = 45 + (i - 1) * 36
			local key = string.upper(n.name:sub(1, 3))
			assert(icon(key, 27, y, 22))
			text(48, y + 5, n.name, 3, 1)
			text(edge, y + 4, n.time, 8, 2, "right")
			box(48, y + 23, edge - 48, 2, 2)
			box(48, y + 23, (edge - 48) * math.clamp(n.seconds / 86400, 0, 1), 2, 8)
		end
	end
	if #plants > 0 then
		local x = if both then 276 else 16
		text(x, 15, "Planters", 3)
		for i, p in plants do
			local y = 45 + (i - 1) * 60
			assert(icon(p.name:gsub(" of ", " Of "), x + 21, y, 42))
			text(x + 52, y, p.name:gsub("^The Planter [Oo]f Plenty$", "Planter of Plenty"), 3, 1)
			text(x + 52, y + 17, p.field, 4, 1)
			text(w - 16, y + 7, p.percent .. "%", 5, 2, "right")
			box(x + 52, y + 36, w - x - 68, 4, 2)
			box(x + 52, y + 36, (w - x - 68) * p.percent / 100, 4, 5)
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
