-- Display/data only. Never starts the game, executes the bundle, connects events,
-- reads game state, calls an external service or tests character actions.
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local Core = require("./src/features/mob_timer_core")
local labels = require("./src/features/mob_timer_labels")
local fmt = require("./src/utils/format").FormatTime
local selection = require("./src/library/features/multi_selection")
local passed, failed = 0, 0
local function check(actual, expected, name)
    if actual == expected then
        passed += 1
        print("PASS " .. name)
    else
        failed += 1
        print("FAIL " .. name .. " | expected " .. tostring(expected) .. " | got " .. tostring(actual))
    end
end
for text, seconds in {
    ["1:05:48:47"] = 107327, ["1:00:00:00"] = 86400, ["23:59:59"] = 86399,
    ["2:02:03:04"] = 180184, ["1:00"] = 60, ["59s"] = 59, ["1s"] = 1,
} do
    check(Core.ParseCountdown("Tunnel Bear: "..text),seconds,"duration "..text)
    check(labels.BossText(true,"Tunnel Bear: "..text,Core.ParseCountdown),text,"Tunnel Bear "..text)
end
for _, text in {"1:24:00:00","1:00:60:00","1:00:00:60","-1:00:00:00","60s","-1s","0s","2:00:00:00:00"} do
    check(labels.BossText(true,text,Core.ParseCountdown),"Unavailable","invalid "..text)
end
local selected = {"A", "B", "C"}
for _, id in {"stingers_wl", "starsaw_wl"} do
    check(selection.policy(id), "none", id .. " opt-in default")
    local history = selection.newHistory()
    local previous = {A = true, C = true}
    local cleared = selection.reset(id, selected, false, previous)
    check(next(cleared), nil, id .. " reset removes choices")
    check(history.Record(previous, cleared), true, id .. " records previous choices")
    check(selection.equal(history.Undo(), previous), true, id .. " undo restores exact set")
end
local bl = selection.reset("roboparty_mobs_bl", selected, true, {Old = true})
check(bl.A and bl.B and bl.C and bl.Old, true, "Robo Party blacklist reset removes all allowed options")
for text, seconds in {
    ["2:05"] = 125,
    ["1:02:03"] = 3723,
    ["Ready in 2:05"] = 125,
    ["0:00"] = 0,
    ["75:59"] = 4559,
} do
    check(Core.ParseCountdown(text), seconds, "parse " .. text)
end
for _, text in {"0?", "1:60", "1:62:00", "-1:02", "1:2", "", "Unknown"} do
    check(Core.ParseCountdown(text), nil, "invalid " .. text)
end
check(fmt(125), "00:02:05", "format mm:ss")
check(fmt(3723), "01:02:03", "format hh:mm:ss")
local records = {}
local a,b = "Ladybug Bush 2", "Ladybug Bush 3"
local function row(last, event, visible, text, count)
    return {count=count or 1, cacheAvailable=true, cacheKill=last, eventKill=event, cooldown=300, labelVisible=visible, labelText=text}
end
Core.Update(records, {[a]=row(950,nil,nil),[b]=row(700,nil,nil)}, 1000)
check(records[a].remaining,250,"clock A")
check(records[b].status,"ready","independent elapsed B")
Core.Update(records,{[a]=row(950,1001,false),[b]=row(700,nil,nil)},1001)
check(records[a].lastKill,1001,"newer history for A")
check(records[b].lastKill,700,"B independent")
Core.Update(records,{[a]=row(950,990,false),[b]=row(700,nil,true,"0?")},1002)
check(records[a].lastKill,1001,"old observation does not overwrite history")
check(records[b].status,"unknown","unparseable visible timer not ready")
Core.Update(records,{[a]=row(950,5000,false),[b]=row(700,nil,true,"2:00")},1003)
check(records[a].lastKill,1001,"future observation not history")
check(records[b].remaining,120,"positive visible countdown")
Core.Update(records,{[a]=row(1001,nil,nil,nil,2)},1004)
check(records[a].status,"unknown","ambiguous observation")
Core.Update(records,{},1005)
check(records[a].lastKill,1001,"missing record retains history")
check(records[a].status,"unknown","missing availability not ready")
local view = {a={mob="Ladybug",field="A",status="cooldown",remaining=12}, b={mob="Ladybug",field="B",status="unknown"}}
check(labels.Text(view,"Ladybug",function()return true end,fmt),"Known min 00:00:12","partial display labelled")
-- Invoke one tick of ACTUAL display startup; world is fabricated; no real client.
local data = {
    {"Commando Chick","Commando Chick","timer_commando"},
    {"Coconut Crab","CoconutCrab","timer_crab"},
    {"Tunnel Bear","TunnelBear","timer_tunnel"},
    {"King Beetle","King Beetle Cave","timer_beetle"},
    {"Stump Snail","StumpSnail","timer_snail"},
}
local callbacks, updates = {}, {}
local current = {}
local function nest(children)
    return {FindFirstChild=function(_,name)return children[name] end}
end
local function fakeLabel(visible,text,class)
    local label={Visible=visible, Text=text, IsA=function(_,kind)return kind=="TextLabel" and class~="other" end}
    return nest({TimerAttachment=nest({TimerGui=nest({TimerLabel=label})})})
end
local deps={
    ["@s/core/config"]={GetUpdateEvent=function(id)return function(value)updates[id]=value end end},
    ["@s/core/tasks"]={Add=function(name,fn)callbacks[name]=fn end},
    ["@s/features/mob_timers"]={Refresh=function()return {} end},
    ["@s/features/mob_timer_labels"]=labels,
    ["@s/features/mob_timer_core"]=Core,
    ["@s/features/field_available"]=function()return true end,
    ["@s/utils/format"]={FormatTime=fmt},
}
local world={FindFirstChild=function(_,name)if name=="MonsterSpawners" then return nest(current) end end}
luau.load("local require,workspace,task=...\n"..fs.readFile("src/startup/3.combat.luau"))(
    function(k)return assert(deps[k],k)end,
    world,
    {wait=function()error("FIXTURE_TICK_END")end}
)
local function tick()
    local ok, err=pcall(callbacks.boss_timers)
    assert(not ok and string.find(tostring(err),"FIXTURE_TICK_END",1,true),tostring(err))
end
for _, v in data do current[v[2]]=fakeLabel(true,v[1]..": 1:02:03") end
tick()
for _, v in data do check(updates[v[3]],v[1]..": 1:02:03",v[3].." visible text") end
for _, v in data do current[v[2]]=fakeLabel(false,"old") end
tick()
for _, v in data do check(updates[v[3]],v[1]..": Ready ✅",v[3].." hidden label display") end
table.clear(current);tick()
for _, v in data do check(updates[v[3]],v[1]..": Unavailable",v[3].." missing label") end
for _,v in data do current[v[2]]=fakeLabel(false,"old","other") end
tick()
for _,v in data do check(updates[v[3]],v[1]..": Unavailable",v[3].." wrong label type is not Ready") end
-- This is intentionally a regression requirement for a display-only issue:
-- an unparsable '0?' should be rendered as Unavailable, never mistaken for a timer.
for _, v in data do current[v[2]]=fakeLabel(true,"0?") end
tick()
for _, v in data do check(updates[v[3]],v[1]..": Unavailable",v[3].." invalid visible text (quality check)") end
-- Pure presentation edge cases; missing/malformed observations cannot validate a countdown.
check(labels.BossText(true,"Boss: 2:05",Core.ParseCountdown),"2:05","valid short countdown")
check(labels.BossText(true,"Ready in 2:05",Core.ParseCountdown),"Ready in 2:05","game wording kept")
check(labels.BossText(true,"1:02:03",Core.ParseCountdown),"1:02:03","valid long countdown")
for _,bad in {"0:00","0?","1:60","", "Not available",false,123} do
    check(labels.BossText(true,bad,Core.ParseCountdown),"Unavailable","invalid display value: "..tostring(bad))
end
check(labels.BossText(true,nil,Core.ParseCountdown),"Unavailable","missing text")
check(labels.BossText(nil,"2:05",Core.ParseCountdown),"Unavailable","visibility unknown")
check(labels.BossText(false,"old",Core.ParseCountdown),"Ready ✅","existing hidden label behavior")
print("Combat display/data audit: PASS",passed,"FAIL",failed)
if failed > 0 then error("Display quality checks failed") end
