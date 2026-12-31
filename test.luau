local fs = require("@lune/fs")
local luau = require("@lune/luau")
local timer = fs.readFile("src/startup/3.combat.luau")
local status =
	luau.load(timer:sub(timer:find("const function status"), timer:find("Tasks.Add", 1, true) - 1) .. "return status")()
local node = {
	Visible = false,
	Text = "Crab: 01:23",
	FindFirstChild = function(self)
		return self
	end,
	IsA = function()
		return true
	end,
}
assert(status(nil, "a") == "Unavailable")
assert(status(node, "a") == "Ready ✅")
node.Visible = true
assert(status(node, "a") == "01:23")
local src = fs.readFile("src/startup/8.webhook.luau")
local mock = "local require=function() "
	.. fs.readFile("src/integrations/discord_url.luau")
	.. " end\n"
	.. [[
local S={webhook_url="https://discord.com/api/webhooks/123/fake",webhook_balloon=true,webhook_items=true}
local d={HiveBalloon={Pollen=321},Eggs={Ticket=44}}
local R={Cache=function() return d end}
local number=tostring
local honey={Value=9}
local items={}
local State={}
local sent=0
local Services={HttpService={JSONEncode=function(_,body) return body.content end}}
local function request(data)
 assert(data.Body:find("321") and data.Body:find("Ticket 44"))
 sent+=1
 return {StatusCode=204}
end
]]
luau.load(mock .. src:sub(src:find("local start ="), src:find("Config.OnChange", 1, true) - 1) .. [[
send(false,true)
assert(sent==1)
S.webhook_url="https://example.org"
send(false,true)
assert(sent==1)
assert(report(true):find("sample"))
]])()
print("Timer and Discord mock tests passed")

local url = luau.load(fs.readFile("src/integrations/discord_url.luau"))()
assert(url(" <https://discordapp.com/api/v10/webhooks/123/fake.X-_/?> ") == nil)
assert(
	url(" https://discordapp.com/api/v10/webhooks/123/fake.X-_/?wait=true ")
		== "https://discord.com/api/webhooks/123/fake.X-_?wait=true"
)
assert(url("<https://canary.discord.com/api/webhooks/123/abc>"))
assert(not url("https://discord.com.example.org/api/webhooks/123/abc"))
assert(not url("https://discord.com/api/webhooks/123/abc/../../x"))
print("URL tests passed")
