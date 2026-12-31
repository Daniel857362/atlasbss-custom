local fs = require("@lune/fs")
local luau = require("@lune/luau")
local format = luau.load(fs.readFile("src/utils/format.luau"))()
local canvas = require("./src/integrations/chart_png")
local source = fs.readFile("src/integrations/farm_chart.luau")
local chart = luau.load("local canvas=...\n" .. source:sub((source:find("local names"))))(canvas)(
	format.FormatNum,
	format.FormatTime
)
local icons = require("./src/integrations/chart_icons")
local count = 0
for id, pixels in icons do
	if id == "palette" then
		continue
	end
	assert(math.sqrt(#pixels) % 1 == 0)
	for j = 1, #pixels do
		local index = string.byte(pixels, j) - 35
		assert(index >= 0 and index < #icons.palette)
	end
	count += 1
end
assert(count == 40)
local value = luau.load(
	source:sub(source:find("local function liveValue"), source:find("local function analyze") - 1) .. "return liveValue"
)()
local row = { t = 10, values = {}, expiry = {}, durations = {} }
for _, i in { 21, 22, 23, 24, 26 } do
	assert(value(row, i) == "0")
	row.values[i] = 0
	assert(value(row, i) == "0")
	row.values[i] = 1
end
for _, pair in { { 0, "0" }, { 1, "X1.01" }, { 7200, "X1.11" }, { 14400, "X1.20" }, { 15000, "X1.20" } } do
	row.expiry[24] = row.t + pair[1]
	assert(value(row, 24) == pair[2], value(row, 24))
end
row.durations[24] = 30000
assert(value(row, 24) == "X1.11")
row.expiry[23] = 9010
assert(value(row, 23) == "X6.00" and value(row, 21) == "X1")
local gain = 0
local function step(t)
	local f = t % 390 / 390
	gain += if f > 0.85 then 1.5e10 else 1e9 * (1 + math.sin(t / 80))
	chart.sample(t, gain, f, if f > 0.85 then 2 else 1, function(name)
		if
			name:find("Mark")
			or (name:find("Aura") and name ~= "Balloon Aura")
			or name == "Baby Love"
			or name == "Melody"
			or name == "Bear Morph"
			or name == "Jelly Bean Sharing Bonus"
		then
			if t % (60 + #name * 5) < 20 then
				return true, 1, 20
			end
			return nil
		end
		if name == "Wealth Clock" then
			return true, 5, 1200
		end
		if name == "Bubble Bloat" then
			return true, 1, 9000
		end
		if name == "Tide Blessing" then
			return true, 1, 3200
		end
		local n = math.round(5 + 5 * math.sin(t / (10 + #name)))
		if name == "Red Boost" or name == "White Boost" then
			n = if t % (if name == "Red Boost" then 97 else 147) < 5 then 2 else 0
		end
		if name == "Inspire" then
			n = if t % 120 < 5 then 2 else 0
		end
		if n > 1 then
			return 1, n, 15
		end
	end)
end
step(0)
assert(chart.render(false, false, false):sub(2, 4) == "PNG")
for t = 1, 3600, 1 do
	step(t)
end
local image = chart.render(true, true, true, {
	balloon = true,
	nectars = { 20, 23, 19, 0, 1 },
	planters = {
		{ name = "Tacky Planter", field = "Pumpkin Patch", percent = 52 },
		{ name = "Pesticide Planter", field = "Pineapple Patch", percent = 45 },
		{ name = "Plastic Planter", field = "Pepper Patch", percent = 91 },
	},
})
local width, height = string.unpack(">I4I4", image, 17)
assert(width == 2240 and height >= 2988 and height <= 3550 and #image < 8000000)
fs.writeFile("dist/preview.png", image)
chart.sample(0, 0, 0, 1, function() end)
chart.sample(1, 0, 0, 1, function()
	return true, 4, 0.5
end)
chart.sample(2, 0, 0, 1, function() end)
chart.sample(11, 0, 0, 1, function() end)
local a = chart.metrics(1)
assert(a.known == 2 and a.active == 0.5 and a.mean == 1 and a.peak == 4)
assert(a.perMinute == 15)
chart.sample(12, 0, 0, 2, function()
	return true, 1, 1
end)
chart.sample(13, 0, 0, 3, function()
	return true, 1, 1
end)
chart.sample(14, 0, 0, 1, function() end)
assert(chart.metrics(1).perMinute == 10)
chart.sample(0, 0, 0, 2, function() end)
chart.sample(1, 0, 0, 2, function() end)
assert(chart.metrics(1).perMinute == nil)
assert(chart.render(true, false, false))
print("PASS chart startup, hour, reset")
local code = fs.readFile("src/startup/8.webhook.luau")
local tiles = {
	["Brown Bear Morph"] = { TimerStart = 99, TimerDur = 5 },
	["Guiding Star Aura+"] = { Combo = 4 },
	Haste = { TimerStart = 1, TimerDur = 3 },
}
local read = luau.load(
	"local BuffTile,workspace=...\n"
		.. code:sub(code:find("local function readBuff"), code:find("local function details") - 1)
		.. "return readBuff"
)({
	GetBuffTile = function(k)
		return tiles[k]
	end,
}, {
	GetServerTimeNow = function()
		return 100
	end,
})
assert(select(3, read("Bear Morph")) == 4 and select(2, read("Guiding Star Aura")) == 4 and not read("Haste"))
local part = code:sub(code:find("local function send"), code:find('Config.OnChange("webhook_test"', 1, true) - 1)
local received, notice
local settings = { webhook_graph_url = "https://discord.com/api/webhooks/123/fake" }
local send = luau.load("local S,chart,Services,State,request,capture,require=...\n" .. part .. "return send")(
	settings,
	chart,
	{ HttpService = {
		GenerateGUID = function()
			return "123"
		end,
	} },
	{
		Notify = function(_, msg)
			notice = msg
		end,
	},
	function(req)
		received = req
		return { StatusCode = 204 }
	end,
	function() end,
	function()
		return require("./src/integrations/discord_url")
	end
)
send(true, true)
assert(not received and notice == "Enable Send Session Honey")
settings.webhook_session = true
send(true, true)
assert(received and notice == "Sent", notice)
assert(received.Headers["Content-Type"] == "multipart/form-data; boundary=Atlas123")
assert(received.Body:find(chart.render(false, false, false), 1, true))
assert(received.Body:sub(-14) == "--Atlas123--\r\n")
print("PASS graph gate and multipart PNG")
