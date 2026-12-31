local fs = require("@lune/fs")
local luau = require("@lune/luau")
local make = require("./src/integrations/discord_report")
local build = require("./src/integrations/discord_garden")
local icons = require("./src/integrations/chart_icons")
local s = { webhook_nectars = true, webhook_planters = true, webhook_session = true }
local names = { "Tacky Planter", "Pesticide Planter", "Blue Clay Planter" }
local fields = { "Pumpkin Patch", "Stump Field", "Pine Tree Forest" }
local hours = { Comforting = 23.98, Motivating = 11.42, Satisfying = 3.74, Refreshing = 17, Invigorating = 6.01 }
local api = {
	number = tostring,
	gain = 70,
	nectar = function(k)
		return hours[k] or 0
	end,
	planters = function()
		return { { id = 1, GrowthPercent = 0.51 }, { id = 2, GrowthPercent = 0.67 }, { id = 3, GrowthPercent = 0.81 } }
	end,
	describe = function(p)
		return names[p.id], fields[p.id], "Refreshing"
	end,
}
local function report()
	return make(s, {}, {}, api, false)
end
local payload, data = report()
local encoded
local http = {
	GenerateGUID = function()
		return "test"
	end,
	JSONEncode = function(_, p)
		encoded = p
		return "{}"
	end,
}
local body, mime = build(payload, data, http)
assert(mime == "multipart/form-data; boundary=Atlastest" and body:find('name="payload_json"', 1, true))
assert(
	encoded.embeds[1].image.url == "attachment://garden.png"
		and #encoded.embeds[1].fields == 1
		and #payload.embeds[1].fields == 3
)
local image = body:match("(\137PNG.-IEND....)\r\n")
fs.writeFile("dist/garden.png", assert(image))
local total = 0
for id in icons do
	if type(id) == "string" and id:find("Planter") then
		total += 1
		names[1] = id
		local p, d = report()
		assert(build(p, d, http))
	end
end
assert(total == 14)
s.webhook_session = false
s.webhook_planters = false
hours.Refreshing = 0
payload, data = report()
assert(#data.planters == 0 and #data.nectars == 4 and build(payload, data, http) and not encoded.embeds[1].fields)
s.webhook_planters = true
s.webhook_nectars = false
payload, data = report()
assert(#data.planters == 3 and #data.nectars == 0 and build(payload, data, http))
s.webhook_planters = false
assert(not report())
s.webhook_nectars = true
local src = fs.readFile("src/startup/8.webhook.luau")
local part = src:sub(src:find("local function send"), src:find('Config.OnChange("webhook_test"', 1, true) - 1)
local requests = {}
s.webhook_url = "https://discord.com/api/webhooks/123/fake"
local send = luau.load("local S,Services,State,request,report,require=...\n" .. part .. "return send")(
	s,
	{ HttpService = http },
	{},
	function(q)
		table.insert(requests, q)
		return { StatusCode = if #requests == 1 then 415 else 204 }
	end,
	report,
	function(k)
		if k:find("discord_url") then
			return require("./src/integrations/discord_url")
		end
		return build
	end
)
send(false, true)
assert(
	#requests == 2
		and requests[1].Body:find("garden.png", 1, true)
		and requests[2].Headers["Content-Type"] == "application/json"
)
assert(encoded.embeds[1].fields[1].name == "Nectars:")
print("PASS 14 planters, 5 nectars, independent switches, PNG upload, text fallback")
