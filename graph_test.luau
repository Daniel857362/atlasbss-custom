local fs = require("@lune/fs")
local luau = require("@lune/luau")
local format = luau.load(fs.readFile("src/utils/format.luau"))()
local canvas = require("./src/integrations/chart_png")
local source = fs.readFile("src/integrations/farm_chart.luau")
local chart = luau.load("local canvas=...\n" .. source:sub((source:find("local names"))))(canvas)(
	format.FormatNum,
	format.FormatTime
)
local gain = 0
local function step(t)
	local f = t % 390 / 390
	gain += if f > 0.85 then 1.5e10 else 1e9 * (1 + math.sin(t / 80))
	chart.sample(t, gain, f, if f > 0.85 then 2 else 1, function(name)
		local n = math.round(5 + 5 * math.sin(t / (10 + #name)))
		if n > 1 then
			return 1, n
		end
	end)
end
step(0)
assert(chart.render(false, false, false):sub(2, 4) == "PNG")
for t = 5, 3600, 5 do
	step(t)
end
local image = chart.render(true, true, true)
local width, height = string.unpack(">I4I4", image, 17)
assert(width == 2240 and height == 1644 and #image < 4000000)
fs.writeFile("dist/preview.png", image)
step(0)
assert(chart.render(true, false, false))
print("PASS chart startup, hour, reset")
local code = fs.readFile("src/startup/8.webhook.luau")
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
