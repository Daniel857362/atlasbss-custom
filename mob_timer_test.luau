local fs = require("@lune/fs")
local luau = require("@lune/luau")
local Core = require("./src/features/mob_timer_core")
local records = {}
local a, b = "Ladybug Bush 2", "Ladybug Bush 3" -- same mob AND field
local c = "MushroomBush"
local checks = 0
local function check(ok, message)
	assert(ok, message)
	checks += 1
end
local function update(now, obs)
	return Core.Update(records, obs, now)
end
local function o(cache, event, cooldown, visible, text, count)
	return { count=count or 1, cacheAvailable=true, cacheKill=cache, eventKill=event, cooldown=cooldown, labelVisible=visible, labelText=text }
end
check(Core.Spawners[a].mob == Core.Spawners[b].mob and Core.Spawners[a].field == Core.Spawners[b].field)
check(Core.ParseCountdown("Ready in 2:05") == 125)
check(Core.ParseCountdown("1:02:03") == 3723)
check(Core.ParseCountdown("1:99:00") == nil)
check(Core.ParseCountdown("2:60") == nil)
check(Core.ParseCountdown("unknown") == nil)
check(Core.ParseCountdown("-1:02") == nil)
local absentCache=o(nil,nil,300,false); absentCache.cacheAvailable=false
update(999,{[c]=absentCache})
check(records[c].status=="unknown", "hidden label alone while cache is unavailable")
update(999,{[c]=o(nil,nil,nil,false)})
check(records[c].status=="unknown", "hidden label without valid cooldown")
update(1000, {[a]=o(950,nil,300),[b]=o(700,nil,300),[c]=o(nil,nil,300)})
check(records[a].status=="cooldown" and records[a].remaining==250 and records[a].lastKill==950)
check(records[b].status=="ready" and records[b].remaining==0 and records[b].lastKill==700)
check(records[c].status=="unknown" and records[c].lastKill==nil)
update(1001, {[a]=o(950,1001,300),[b]=o(700,nil,300),[c]=o(nil,nil,300,false)})
check(records[a].lastKill==1001 and records[a].remaining==300 and records[b].status=="ready")
check(records[c].status=="ready" and records[c].lastKill==nil) -- timer UI only, never fabricate kill
update(1002, {[a]=o(950,990,300),[b]=o(nil,nil,300,true,"1:20"),[c]=o(nil,nil,nil,true,"0:00")})
check(records[a].lastKill==1001 and records[a].remaining==299, "duplicate/stale event monotonic")
check(records[b].status=="cooldown" and records[b].remaining==80)
check(records[c].status=="unknown" and records[c].lastKill==nil, "visible zero not ready")
update(1003, {[a]=o(950,5000,300,false),[b]=o(700,nil,300,true,"2:00")})
check(records[a].lastKill==1001 and records[a].remaining==298, "invalid future event and stale hidden UI")
check(records[b].status=="cooldown" and records[b].remaining==120, "visible cooldown overrides elapsed cache")
check(records[c].status=="unknown")
update(1004, {[a]=o(1001,nil,nil),[b]=o(700,nil,300,nil,nil,2)})
check(records[a].status=="unknown" and records[a].lastKill==1001, "missing cooldown")
check(records[b].status=="unknown" and records[b].reason=="ambiguous_spawner")
update(1301, {[a]=o(1000,nil,300,false)})
check(records[a].status=="unknown" and records[a].lastKill==1001, "expired but stale evidence")
update(1301, {[a]=o(1001,nil,300)})
check(records[a].status=="ready" and records[a].lastKill==1001, "actual elapsed cooldown")
update(1302, {[a]=o(1302,nil,300)})
check(records[a].status=="cooldown" and records[a].lastKill==1302, "subsequent confirmed kill")
update(1303, {})
check(records[a].status=="unknown" and records[a].lastKill==1302, "missing spawner preserves history")

-- Selected/quest tasks share bounded *attempt* timers, not kill timestamps.
local visit = Core.NewVisits(45,180)
local both = {}
update(2000, {[a]=o(1302,nil,300,false),[b]=o(700,nil,300,false),[c]=o(nil,nil,300,false)})
for k,r in records do both[k]=r end
local allowed = function() return true end
local wanted = { Ladybug=true }
local first = visit.Choose("selected",wanted,both,0,"Strawberry Field",allowed,"character1")
check(first.field=="Strawberry Field" and #first.spawners==2, "same-name mobs independent")
visit.Clear("selected")
local quest = visit.Choose("quest",wanted,both,20,"Strawberry Field",allowed,"character1")
check(quest.field=="Strawberry Field", "task switch retains deadline")
local nextTarget = visit.Choose("quest",wanted,both,45,"Strawberry Field",allowed,"character1")
check(nextTarget.field=="Mushroom Field", "both same-field spawners timeout independently")
visit.Choose("quest",wanted,both,46,"Mushroom Field",allowed,"character2")
check(visit.Choose("selected",wanted,both,47,"Mushroom Field",allowed,"character2")==nil, "respawn prevents immediate retries")
check(both[a].lastKill==1302 and both[b].lastKill==700 and both[a].status=="ready", "attempts never alter timers")
check(visit.Choose("selected",wanted,both,225,"Strawberry Field",allowed,"character2").field=="Strawberry Field")
both[a].status="cooldown"
both[b].status="unknown"
check(visit.Choose("selected",wanted,both,226,"Strawberry Field",allowed,"character2").field=="Mushroom Field")
check(visit.Choose("selected",wanted,both,227,"Mushroom Field",function() return false end,"character2")==nil)
both[a].status="ready"
check(visit.Choose("selected",wanted,both,228,"Strawberry Field",allowed,"character2").field=="Strawberry Field", "genuine cooldown resolves retry")

-- Adapter and actual scheduler entry-point mocks. No Roblox/executor/account.
local stamp, mono = 3000, 0
local label
local function spawner(id, timer)
	local x = {Name=id}
	function x:FindFirstChild(n)
		if n=="TimerAttachment" and timer then
			return {FindFirstChild=function(_, name)
				if name=="TimerGui" then return {FindFirstChild=function(_, n2)
					if n2=="TimerLabel" then return timer end
				end} end
			end}
		end
	end
	return x
end
label = { Visible=false, Text="", IsA=function(_, ctype) return ctype=="TextLabel" end }
local spawned = { spawner(a,label),spawner(b,label) }
local Workspace = { GetServerTimeNow=function() return stamp end, FindFirstChild=function(_, name)
	if name=="MonsterSpawners" then return {GetChildren=function() return spawned end} end
end }
local killTimes = {}
local cache = {MonsterTimes={[a]=2900,[b]=2500}}
local R = {Cache=function() return cache end,GetSpawnerCooldown=function() return 300 end}
local S = {ladybug=true}
local jobs, subscriptions, enabled = {},{},{}
local State = { Character={},Root={Position="Strawberry Field"}, Console={Status=function() end} }
local F = { Find=function(p) return p end, Set=function(field) State.FieldName=field end }
local modules = {
	["@s/features/mob_timer_core"]=Core,
	["@s/features/mob_loot"]={Observe=function()return false end},
	["@s/state"]={Active=false},["@s/movement/field"]={Find=function()return nil end},["@s/core/manager"]={CancelTask1=function()error("inactive farm")end},["@s/remotes"]=R,["@s/listeners/state"]={Items={KillTime=killTimes}},
	["@s/movement/field"]=F,["@s/features/field_available"]=allowed,["@s/state"]=State,
	["@s/core/manager"]={Add=function(name, fn) jobs[name]=fn end,Cancel=function(name,v) enabled[name]=v end},
	["@s/core/config"]={Values=S,Subscribe=function(name,fn) subscriptions[name]=fn end},
}
local function loadMock(path)
	return luau.load("local require, workspace, os = ...\n" .. fs.readFile(path))(
		function(key) return assert(modules[key], key) end,
		Workspace, {clock=function() return mono end}
	)
end
local Timers = loadMock("src/features/mob_timers.luau")
modules["@s/features/mob_timers"] = Timers
loadMock("src/tasks/main/mobs.luau")
check(enabled.mobs and jobs.mobs({})=="farm" and State.FieldName=="Strawberry Field", "actual mob task ready spawner")
check(Timers.Refresh()[a].status=="cooldown" and Timers.Refresh()[b].status=="ready")
killTimes[b]=3000
mono, stamp = 1,3001
check(jobs.mobs({})==true and Timers.Refresh()[b].lastKill==3000, "confirmed kill stops normal task immediately next refresh")
S.ladybug=false
subscriptions.ladybug()
check(not enabled.mobs and Timers.Refresh()[b].lastKill==3000)
S.ladybug=true
subscriptions.ladybug()
mono, stamp = 2,3300
check(jobs.mobs({})=="farm" and Timers.Refresh()[b].status=="ready")
spawned={spawner(a,label),spawner(a,label),spawner(b,label)}
mono=3
check(Timers.Refresh()[a].reason=="ambiguous_spawner")
spawned={}
mono=4
check(jobs.mobs({})==true and Timers.Refresh()[b].lastKill==3000 and Timers.Refresh()[b].status=="unknown")

-- Actual existing kill hook: one hook, original forwarded, monotonic by ID.
local callbacks, forwarded = nil, 0
local marker={}
local HookItems={KillTime={}}
local hookDeps={
	["@s/types"]={},["@s/core/config"]={State={}},
	["@s/listeners/state"]={List={},Items=HookItems},
	["@s/remotes"]={Events={ServerMonsterEvent={OnClientEvent={}}}},
	["@s/features/mob_timer_core"]=Core,
	["@s/features/mob_loot"]={Observe=function()return false end},
	["@s/state"]={Active=false},["@s/movement/field"]={Find=function()return nil end},["@s/core/manager"]={CancelTask1=function()error("inactive farm")end},
}
local hookSource=fs.readFile("src/listeners/hooks/monsters.luau")
luau.load("local require, workspace, getconnections, hookfunction, newcclosure = ...\n" .. hookSource)(
	function(k) return assert(hookDeps[k],k) end,
	Workspace,
	function() return {{Function=marker}} end,
	function(_, f) assert(not callbacks); callbacks=f; return function() forwarded+=1 end end,
	function(f) return f end
)
callbacks({Action="Kill",Spawner=a,KillTime=3200})
callbacks({Action="Kill",Spawner=a,KillTime=3100})
callbacks({Action="Kill",Spawner=b,KillTime=3250})
callbacks({Action="Kill",Spawner=b,KillTime=99999})
callbacks({Action="Kill",Spawner=7,KillTime=3251})
callbacks({Action="Spawn",Spawner=a,KillTime=3280})
check(HookItems.KillTime[a]==3200 and HookItems.KillTime[b]==3250 and forwarded==6)
print("PASS",checks,"normal mob per-spawner timers, shared visit bounds, respawn, integration, and existing hook checks")
