local aliases = {
	basic = "basicegg",
	silver = "silveregg",
	gold = "goldegg",
	diamond = "diamondegg",
	mythic = "mythicegg",
	star = "staregg",
	planterofplenty = "theplanterofplenty",
	giftedbuckobee = "buckobee",
	giftedrileybee = "rileybee",
}
local function key(name)
	local k = string.lower(name):gsub("[^a-z0-9]", "")
	return aliases[k] or k
end
local function parse(raw)
	local ids = {}
	if type(raw) == "string" and #raw <= 65536 then
		for name, id in raw:gmatch("<:(bss_[%w_]+):(%d+)>") do
			if #name <= 32 and #id >= 17 and #id <= 20 then
				ids[key(name:sub(5))] = "<:" .. name .. ":" .. id .. ">"
			end
		end
	end
	return ids
end
local function apply(payload, garden, original, ids)
	if not next(ids) then
		return
	end
	local fields = {}
	for i, f in payload.embeds[1].fields do
		local old = original[i]
		local label = old.name
		local lines = string.split(f.value, "\n")
		local changed = false
		local function prefix(name)
			local tag = name and ids[key(name)]
			if tag then
				changed = true
				return tag .. " "
			end
			return ""
		end
		if label == "Honey Per Hour:" or label == "Session Honey:" then
			lines[1] = prefix("Honey") .. lines[1]
		elseif label == "Beequips:" then
			lines[1] = prefix("Beequip Case") .. lines[1]
		elseif label == "Digital Bee Drives:" then
			local drives = string.split(f.value, " · ")
			for j, line in string.split(old.value, " · ") do
				drives[j] = prefix(line:match("^%a+") .. " Drive") .. drives[j]
			end
			lines = { table.concat(drives, " · ") }
		else
			for j, line in string.split(old.value, "\n") do
				if label == "Nectars:" then
					local tag = prefix(garden.nectars[j].name .. " Nectar")
					if tag ~= "" then
						lines[j] = tag .. lines[j]:gsub("^%S+ ", "")
					end
				elseif label == "Planters:" then
					local plant = garden.planters[j]
					local tag = prefix(plant.name)
					lines[j] = (if tag == "" then "?? " else tag) .. prefix(plant.field) .. plant.time
				elseif label == "Items:" or label == "Quests completed:" then
					lines[j] = prefix(line:match("^([^:]+): %-?%d")) .. lines[j]
				elseif label == "Dapper Shop:" and not line:match("^Resets ") then
					lines[j] = prefix(line:match("^(.-) %- ") or line) .. lines[j]
				elseif label == "Console:" then
					lines[j] = prefix(line:match("^Farming (.+)$")) .. lines[j]
				end
			end
		end
		if changed then
			local part = ""
			for _, line in lines do
				if line ~= "```" then
					if #part + #line + 1 > 1000 then
						table.insert(fields, { name = f.name, value = part, inline = false })
						part = ""
					end
					part ..= (if part == "" then "" else "\n") .. line
				end
			end
			table.insert(fields, { name = f.name, value = part, inline = f.inline })
			if label == "Nectars:" then
				garden.nectars = {}
			end
			if label == "Planters:" then
				garden.planters = {}
			end
		else
			table.insert(fields, f)
		end
	end
	local size = 64
	for _, f in fields do
		size += utf8.len(f.value) + utf8.len(f.name)
	end
	if size <= 6000 and #fields <= 25 then
		payload.embeds[1].fields = fields
	end
end
return { key = key, parse = parse, apply = apply }
