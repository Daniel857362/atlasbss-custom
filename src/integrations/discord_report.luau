local icons =
	{ Comforting = "🌙", Invigorating = "⚡", Motivating = "💡", Refreshing = "💧", Satisfying = "🌸" }
local groups = {
	{
		"Eggs",
		"Basic",
		"Silver",
		"Gold",
		"Diamond",
		"Mythic",
		"Star",
		"BasicEgg",
		"SilverEgg",
		"GoldEgg",
		"DiamondEgg",
		"MythicEgg",
		"StarEgg",
		"RoyalJelly",
		"StarJelly",
	},
	{
		"Treats",
		"Bitterberry",
		"BitterBerry",
		"Blueberry",
		"MoonCharm",
		"Neonberry",
		"NeonBerry",
		"Pineapple",
		"Strawberry",
		"SunflowerSeed",
		"Treat",
	},
	{ "Waxes", "HardWax", "SoftWax", "CausticWax", "SwirledWax" },
	{ "Rares", "BlueExtract", "Enzymes", "GingerbreadBear", "Glitter", "Glue", "MagicBean", "Oil", "RedExtract" },
	{
		"Others",
		"CloudVial",
		"Coconut",
		"FieldDice",
		"Gumdrops",
		"Honeysuckle",
		"Micro-Converter",
		"MicroConverter",
		"Slot-Swapper",
		"SlotSwapper",
		"SmoothDice",
		"Snowflake",
		"Stinger",
		"Ticket",
		"Whirligig",
		"JellyBeans",
	},
}
local function duration(n)
	n = math.max(0, math.floor(n))
	return string.format("%02d:%02d:%02d", n // 3600, n // 60 % 60, n % 60)
end
local function inventory(data, base, types)
	local chunks = {}
	for _, group in groups do
		local rows = {}
		for i = 2, #group do
			local k = group[i]
			local delta = (data[k] or 0) - (base[k] or 0)
			if delta ~= 0 then
				local item = types[k]
				local name = if item and type(item.DisplayName) == "string"
					then item.DisplayName
					else k:gsub("(%l)(%u)", "%1 %2")
				table.insert(rows, name .. ": " .. delta)
			end
		end
		if #rows > 0 then
			table.sort(rows)
			table.insert(chunks, group[1] .. ":\n" .. table.concat(rows, "\n"))
		end
	end
	return table.concat(chunks, "\n\n")
end
local function shop(get)
	local rows = {}
	local reset
	for i = 1, 6 do
		local offer = get("Dapper Bundle " .. i)
		if not offer then
			continue
		end
		reset = offer.NextUpdate or reset
		local pack = offer.Packs and offer.Packs[1]
		local file = pack and pack.File
		local name = (file and file.T) or offer.DisplayName
		if type(name) ~= "string" then
			continue
		end
		local quality = file and file.Q or (pack and pack.Quality)
		table.insert(
			rows,
			name .. (if type(quality) == "number" then string.format(" - %.1f potential", quality * 5) else "")
		)
	end
	if type(reset) == "number" then
		table.insert(rows, 1, "Resets <t:" .. math.floor(reset) .. ":R>")
	end
	return table.concat(rows, "\n")
end
return function(s, d, base, api, graph)
	local fields = {}
	local garden = { nectars = {}, planters = {} }
	local function add(key, label, inline, fn)
		if not s["webhook_" .. key] then
			return
		end
		local ok, v = pcall(fn)
		if ok and type(v) == "string" and #v > 0 and #v <= 1024 then
			table.insert(fields, { name = label .. ":", value = v, inline = inline })
		end
	end
	local elapsed = api.elapsed or 0
	if graph then
		add("session", "Session Honey", false, function()
			return api.trend()
		end)
	else
		add("hour", "Honey Per Hour", true, function()
			return api.number(api.gain * 3600 / math.max(1, elapsed))
		end)
		add("session", "Session Honey", true, function()
			return api.number(api.gain)
		end)
		add("uptime", "Uptime", true, function()
			return duration(elapsed)
		end)
		add("nectars", "Nectars", true, function()
			local rows = {}
			for _, key in { "Comforting", "Invigorating", "Motivating", "Refreshing", "Satisfying" } do
				local seconds = math.round(api.nectar(key) * 3600)
				if seconds > 0 then
					table.insert(garden.nectars, { name = key, time = duration(seconds), seconds = seconds })
					table.insert(rows, icons[key] .. " " .. duration(seconds))
				end
			end
			return table.concat(rows, "\n")
		end)
		add("planters", "Planters", true, function()
			local rows = {}
			for _, p in api.planters() do
				local name, field, _, maxGrowth = api.describe(p)
				local time = "--:--:--"
				if p.GrowthPercent >= 1 then
					time = "00:00:00"
				elseif type(maxGrowth) == "number" and maxGrowth > 0 then
					time = duration(math.round((1 - math.max(0, p.GrowthPercent)) * maxGrowth))
				end
				time = math.clamp(math.floor(p.GrowthPercent * 100), 0, 100) .. "% · " .. time
				table.insert(garden.planters, { name = name, field = field, time = time })
				table.insert(rows, "?? " .. time)
			end
			return table.concat(rows, "\n")
		end)
		add("balloon", "Balloon", true, function()
			local blessing = api.blessing()
			return "Pollen: "
				.. api.number(d.HiveBalloon and d.HiveBalloon.Pollen or 0)
				.. (if blessing then "\nBlessing: x" .. blessing else "")
		end)
		add("dappershop", "Dapper Shop", false, function()
			return shop(api.offer)
		end)
		add("items", "Items", false, function()
			local body = inventory(d.Eggs, base, api.types)
			return "```\n" .. (if body == "" then "No changes" else body) .. "\n```"
		end)
		add("console", "Console", false, function()
			return api.status
		end)
		add("quest_done", "Quests completed", true, function()
			return api.counts.quests
		end)
		add("stickers", "Stickers", true, function()
			return api.counts.stickers
		end)
		add("beequips", "Beequips", true, function()
			return api.counts.beequips
		end)
		add("drives", "Digital Bee Drives", false, function()
			local rows = {}
			for _, k in { "Red", "Blue", "White", "Glitched" } do
				local n = d.Eggs[k .. "Drive"]
				if n and n > 0 then
					table.insert(rows, k .. ": " .. n)
				end
			end
			return table.concat(rows, " · ")
		end)
	end
	if #fields == 0 then
		return nil
	end
	return {
		embeds = { { author = { name = "Honey Update - Velocity" }, color = 0x383B46, fields = fields } },
		allowed_mentions = { parse = {} },
	},
		garden
end
