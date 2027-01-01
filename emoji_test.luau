local icons = require("./src/integrations/discord_icons")
local make = require("./src/integrations/discord_report")
local ids = {}
local tags = {}
local eggs = {}
for i = 1, 41 do
	eggs["Item" .. i] = i
	table.insert(tags, "<:bss_item" .. i .. ":123456789012345678>")
end
for _, k in
	{ "comforting_nectar", "pine_tree_forest", "tacky_planter", "red_drive", "black_bear", "paperclip", "blueberry" }
do
	table.insert(tags, "<:bss_" .. k .. ":123456789012345678>")
end
ids = icons.parse(table.concat(tags, "\n"))
assert(not next(icons.parse("<:bss_x:123> @everyone")))
local s = {
	webhook_nectars = true,
	webhook_planters = true,
	webhook_drives = true,
	webhook_quest_done = true,
	webhook_dappershop = true,
	webhook_items = true,
}
local p, g = make(s, { Eggs = { RedDrive = 4, Blueberry = 9 } }, {}, {
	nectar = function(k)
		return if k == "Comforting" then 1 else 0
	end,
	planters = function()
		return { { GrowthPercent = 0.5 } }
	end,
	describe = function()
		return "Tacky Planter", "Pine Tree Forest", "Comforting", 10800
	end,
	counts = { quests = "Total: 1\nBlack Bear: 1" },
	types = {},
	offer = function()
		return { DisplayName = "Paperclip" }
	end,
}, false)
icons.apply(p, g, p.embeds[1].fields, ids)
local out = ""
for _, f in p.embeds[1].fields do
	out ..= f.value
end
for i = 42, #tags do
	assert(out:find(tags[i], 1, true), tags[i])
end
assert(p.embeds[1].fields[1].value == tags[42] .. " 01:00:00")
assert(p.embeds[1].fields[2].value == tags[44] .. " " .. tags[43] .. " 50% · 01:30:00")
assert(#g.planters + #g.nectars == 0)
local lines = {}
for i = 1, 41 do
	table.insert(lines, "Item" .. i .. ": 5")
end
local fields = { { name = "Items:", value = table.concat(lines, "\n") } }
p.embeds[1].fields = fields
icons.apply(p, g, fields, ids)
assert(#p.embeds[1].fields > 1)
for _, f in p.embeds[1].fields do
	assert(#f.value <= 1024)
end
print("PASS emoji")
local function checkExtras(map)
	local fields = {
		{ name = "Honey Per Hour:", value = "123B" },
		{ name = "Session Honey:", value = "1T" },
		{ name = "Beequips:", value = "0" },
		{ name = "Dapper Shop:", value = "Thimble - 1.6 potential\nSweatband - 2.7 potential" },
		{ name = "Items:", value = "Treat: 5" },
	}
	local payload = { embeds = { { fields = fields } } }
	icons.apply(payload, {}, fields, map)
	return payload.embeds[1].fields
end
local extra = icons.parse("<:bss_honey:123456789012345678> <:bss_beequip_case:123456789012345679>")
local decorated = checkExtras(extra)
assert(decorated[1].value == extra.honey .. " 123B" and decorated[2].value == extra.honey .. " 1T")
assert(decorated[3].value == extra.beequipcase .. " 0")
assert(checkExtras(ids)[1].value == "123B")
