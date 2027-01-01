-- Actual shared collector, event and token records; no live game actions.
local fs=require("@lune/fs")
local luau=require("@lune/luau")
local V=require("@lune/roblox").Vector3
local Enum={Material={Air="Air"}}
local n=0;local function check(x,msg)assert(x,msg);n+=1;print("PASS "..tostring(msg or "pending before deadline"))end
local function read(p)return fs.readFile(p)end
local Control=luau.load("local Vector3=...\n"..read("src/features/windy_control.luau"))(V)
local Core=luau.load(read("src/features/mob_timer_core.luau"))()
local Tokens=luau.load(read("src/utils/constants/priority/tokens.luau"))()
local MobLoot=luau.load("local require=...\n"..read("src/features/mob_loot.luau"))(function(k) return ({["@s/features/windy_control"]=Control,["@s/features/mob_timer_core"]=Core,["@s/utils/constants/priority/tokens"]=Tokens})[k] end)
local now,serverNow=0,10000
local function pos(x,z)return V.new(x,10,z or 0)end
local function bucket()return {Sticker={},ItemToken={},TreatToken={},PriorityToken={},Token={}}end
local items={Field={["Rose Field"]=bucket(),["Clover Field"]=bucket(),None=bucket()},TokensIdMap={},WindyMob={},Avoid={},KillTime={}}
local settings={autofarm=true,windy=true}
local moved,direction,cancel,forwarded=0,nil,0,0
local h={Health=100,MaxHealth=100,WalkSpeed=16,FloorMaterial="Ground",Move=function(_,v)direction=v end}
local state={Root={Position=pos(120)},Humanoid=h,Active=true,Context={}}
local function find(p) if p.X>=0 and p.X<100 then return "Rose Field" elseif p.X>=100 and p.X<200 then return "Clover Field" end end
local fields={ ["Rose Field"]=pos(50),["Clover Field"]=pos(150) }
local field={Find=find,FieldNames={["Rose Field"]=true,["Clover Field"]=true},Set=function(name)state.FieldName=name;state.FieldPosition=fields[name]end}
local tasks={};local manager={EnabledTasks={},Add=function(name,fn)tasks[name]=fn end,CancelTask1=function(name)check(name=="mob_loot","wake only common slot");cancel+=1 end}
local function token(f,kind,id,x,expires,name)
 local b=items.Field[f][kind];b[id]=pos(x);items.TokensIdMap[id]={End=expires,Bucket1=b,Name=name}
end
local function collect(id)local r=items.TokensIdMap[id];if r then r.Bucket1[id]=nil;items.TokensIdMap[id]=nil end end
local deps={
 ["@s/services"]={RunService={PreRender={Wait=function() end}}},
 ["@s/core/manager"]=manager,["@s/core/config"]={State=settings},["@s/state"]=state,["@s/movement/field"]=field,
 ["@s/listeners/state"]={Items=items,List={}},["@s/features/windy_control"]=Control,["@s/features/mob_loot"]=MobLoot,["@s/features/mob_timer_core"]=Core,
 ["@s/features/boss_guard"]={current=function()return nil end},["@s/movement"]={Move=function(p)state.Root.Position=p;moved+=1;return true end},["@s/features/manual_pause"]=function()return false end,
 ["@s/types"]={},["@s/remotes"]={Events={ServerMonsterEvent={OnClientEvent={}}}}
}
local function req(k)return assert(deps[k],k)end
luau.load("local require,Vector3,Enum,os=...\n"..read("src/tasks/main/mob_loot.luau"))(req,V,Enum,{clock=function()return now end})
local loot=tasks.mob_loot;check(loot and manager.EnabledTasks.mob_loot,"only common collector registered")
local order=luau.load(read("src/tasks/order.luau"))();check(table.find(order.main,"mob_loot")==4 and table.find(order.main,"rbc")==3 and not table.find(order.main,"windy_loot"),"global slot 4 after RBC")
check(table.find(order.main,"mob_loot")<table.find(order.main,"claim_quests") and table.find(order.main,"mob_loot")<table.find(order.main,"quests_priority") and table.find(order.main,"mob_loot")<table.find(order.main,"mobs"),"before every normal quest/mob task")
local event
luau.load("local require,workspace,os,getconnections,hookfunction,newcclosure=...\n"..read("src/listeners/hooks/monsters.luau"))(req,{GetServerTimeNow=function()return serverNow end},{clock=function()return now end},function()return {{Function=function()end}} end,function(_,f)event=f;return function()forwarded+=1 end end,function(f)return f end)
local function kill(kind,spawner,stamp,amount)event({Action="Kill",MonsterType=kind,Spawner=spawner,KillTime=stamp,Amount=amount})end
check(loot({})==true,"empty queue does not block")
event({Action="Damage",MonsterType="Scorpion",Spawner="RoseBush"});check(not MobLoot.Current(now) and cancel==0,"damage ignored")
kill("Scorpion","RoseBush",serverNow-30);check(not MobLoot.Current(now),"stale replay ignored")
kill("Scorpion","RoseBush",serverNow,0);check(not MobLoot.Current(now),"zero kills ignored")
token("Rose Field","ItemToken",1,54,30);token("Rose Field","Sticker",2,55,30);token("Rose Field","TreatToken",3,53,30);token("Rose Field","Token",4,45,30,"Ticket");token("Rose Field","Token",5,52,30,"Haste");token("Clover Field","ItemToken",6,150,30)
kill("Scorpion","RoseBush",serverNow);check(MobLoot.Current(now).field=="Rose Field" and cancel==1,"exact spawner chooses old field, even after player leaves")
kill("Scorpion","RoseBush",serverNow);check(#MobLoot.queue==1 and cancel==1,"duplicate kill not reopening window")
check(items.KillTime.RoseBush==serverNow,"mob timer confirmation retained")
check(loot({})==false and moved==1 and find(state.Root.Position)=="Rose Field","queued loot returns to kill field before quests")
now=0.1;check(loot({})==false and MobLoot.Current(now).target==2 and items.TokensIdMap[2],"sticker first, no fake collection")
collect(2);now=0.2;check(loot({})==false and MobLoot.Current(now).target==1,"item follows sticker");collect(1)
now=0.3;check(loot({})==false and MobLoot.Current(now).target==4,"named ordinary loot recognized even without enabled priority");collect(4)
now=0.4;check(loot({})==false and MobLoot.Current(now).target==3,"honey/treat drops collected");collect(3)
now=1;token("Rose Field","ItemToken",7,57,9);check(loot({})==false and MobLoot.Current(now).target==7,"late token picked before quest resumes");collect(7)
now=2;check(loot({})==true and MobLoot.Current(now),"empty window yields while still accepting late drops")
now=7;check(loot({})==true and not MobLoot.Current(now) and items.TokensIdMap[5] and items.TokensIdMap[6],"ability and other field left untouched; quest resumes")
-- Confirmed simultaneous kills merge, death preserves known-field loot.
serverNow+=8;now=8;token("Rose Field","ItemToken",8,46,30);kill("Scorpion","RoseBush",serverNow);kill("Scorpion","RoseBush2",serverNow);check(#MobLoot.queue==1,"simultaneous same-field kills merged")
h.Health=0;check(loot({})==true and MobLoot.Current(now),"death retains known-field session")
h.Health=100;state.Root.Position=pos(120);now=9;check(loot({})==false and find(state.Root.Position)=="Rose Field","respawn returns to known field")
collect(8);now=16;check(loot({})==true,"resumes after both drops collected")
-- Unknown types use only bounded observed local area, including outside fields.
state.Root.Position=pos(240);serverNow+=10;now=18;token("None","ItemToken",9,244,50);token("None","ItemToken",10,330,50);kill("Unknown Mob",nil,serverNow);check(loot({})==false and MobLoot.Current(now).target==9 and MobLoot.Current(now).records[10]==nil,"out-of-field reward is locally bounded")
collect(9);now=25;check(loot({})==true and items.TokensIdMap[10],"no unrelated cave navigation")
state.Root.Position=pos(120);now=26;serverNow+=8;token("Clover Field","ItemToken",11,125,70);kill("Vicious Bee",nil,serverNow);check(MobLoot.Current(now).field=="Clover Field","Vicious uses observed field")
collect(11);now=33;check(loot({})==true,"general Vicious loot drained")
-- Windy managed field transition is adopted by same scheduler, not duplicated.
Control.ObserveFight({},"Rose Field",34);now=34;serverNow+=8;kill("Windy Bee",nil,serverNow);check(not MobLoot.Current(now),"managed Windy not enqueued twice");Control.OpenLoot(now);token("Rose Field","ItemToken",12,45,80);state.Root.Position=pos(40);check(loot({})==false and Control.loot.target==12,"same global collector handles Windy")
collect(12);now=41;check(loot({})==true and not Control.loot,"Windy released")
-- Non-acknowledged, uncollectable drop cannot indefinitely block the schedule.
state.Root.Position=pos(40);now=42;serverNow+=8;token("Rose Field","ItemToken",13,60,1000);kill("Scorpion","RoseBush",serverNow);check(loot({})==false);now=68;check(loot({})==true and items.TokensIdMap[13],"hard deadline releases queue without fake collect")
check(forwarded==11,"original server handler forwarded")
print("Unified mob loot checks:",n)-- Mondo: collect all ground token groups even when honey farming is off.
local mountain="Mountain Top Field"
local top=bucket()
top.BuffToken={}
top.TokenLink={}
items.Field[mountain]=top
settings.mondo=true
settings.mondo_loot=true
settings.honey_tokens=false
now=80
for i,k in {"Sticker","ItemToken","TreatToken","PriorityToken","Token","TokenLink","BuffToken"} do
 token(mountain,k,100+i,20+i,105)
end
top.BuffToken[107]={Pos=pos(27),Name="Focus"}
token(mountain,"Token",108,25,79)
check(MobLoot.Observe({Action="Kill",MonsterType="Mondo Chick"},state,items,settings,find,now,serverNow),"Mondo event opens loot")
MobLoot.OpenMondo(items,now)
local session=MobLoot.Current(now)
check(#MobLoot.queue==1 and session.mondo and not session.records[108],"Mondo deduplicated and expired token excluded")
for id=101,107 do check(session.records[id] and session.records[id].pos.X==id-80,"Mondo group "..id) end
check(session.records[106].priority < session.records[105].priority,"links before ordinary drops")
for id=101,107 do collect(id) end
Control.Capture(session,items.Field,items.TokensIdMap,now+1)
check(not next(session.records),"collected items released")
token(mountain,"Token",109,40,120)
Control.Capture(session,items.Field,items.TokensIdMap,now+2)
check(session.records[109],"late unclassified drop")
collect(109)
now+=7
check(loot({})==true and not MobLoot.Current(now),"empty Mondo field releases before 40s")
field.FieldNames[mountain]=true
field.Find=function()return mountain end
state.Root.Position=pos(20)
now=90
token(mountain,"TokenLink",110,20,120)
token(mountain,"TreatToken",111,35,120)
MobLoot.OpenMondo(items,now)
loot({})
now+=0.05
loot({})
check(direction.X>0 and MobLoot.Current(now).target==111,"Mondo moves toward treats instead of waiting over a Link")
settings.mondo_loot=false
check(loot({})==true and not MobLoot.Current(now),"toggle releases Mondo")
local strawberry="Strawberry Field"
local berries=bucket()
berries.TokenLink={}
items.Field[strawberry]=berries
field.FieldNames[strawberry]=true
field.Find=function()return strawberry end
state.Root.Position=pos(20)
now=110
serverNow+=30
local callback
deps["@s/core/listeners"]={Add=function(_,c)assert(c)end}
deps["@s/remotes"].Events.ServerMonsterEvent.OnClientEvent.Connect=function(_,cb)callback=cb return {} end
luau.load("local require,workspace,os,getconnections=...\n"..read("src/listeners/hooks/monsters.luau"))(req,{GetServerTimeNow=function()return serverNow end},{clock=function()return now end},function()return {} end)
callback({Action="Kill",Spawner="Ladybug Bush 2",KillTime=serverNow})
check(MobLoot.Current(now).field==strawberry,"direct kill listener recovers Ladybug from spawner")
now+=0.6
check(loot({}) and items.AwaitDrop,"does not idle for missing drop")
token(strawberry,"Token",201,36,140)
items.TokensIdMap[201].Spawned=now
token(strawberry,"Token",202,24,140)
items.TokensIdMap[202].Spawned=now-10
token(strawberry,"TreatToken",203,20,140)
check(not loot({}) and direction.X>0 and MobLoot.Current(now).target==201 and not MobLoot.Current(now).records[202],"skip token underfoot and old ability, move toward fresh unknown drop")
token(strawberry,"TokenLink",204,10,140)
now+=0.1
check(not loot({}) and direction.X<0,"Link immediately takes precedence")
collect(204)
collect(203)
now+=0.1
loot({})
token(strawberry,"Token",205,8,140)
items.TokensIdMap[205].Spawned=now
now+=1.2
check(not loot({}) and direction.X<0 and MobLoot.Current(now).target==205,"stuck target yields within 1.2s")
