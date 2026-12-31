local fs=require("@lune/fs")
local luau=require("@lune/luau")
local s=fs.readFile("dist/script.luau")
print(#luau.compile(s))
for _,k in {"discord_reports","timer_crab","viciousKills","Killing Mondo Chick","prio_token"} do assert(s:find(k,1,true),k) end
