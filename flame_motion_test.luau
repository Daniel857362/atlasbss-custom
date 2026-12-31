local fs=require("@lune/fs")
local luau=require("@lune/luau")
local n=0;local function check(x,msg) assert(x,msg);n+=1 end
local function read(p)return fs.readFile(p)end
local manual=false;local function newMotion() return luau.load("local require=...\n"..read("src/core/farm_motion.luau"))(function(k) assert(k=="@s/features/manual_pause");return function()return manual end end)end
local Motion=newMotion()
local function p(x,z,y)return {X=x,Y=y or 0,Z=z or 0}end
local ctx={FarmSource="set_field"}
local config={autofarm=true,flames=true,scorching=true,scorching_score=0,bubbles=true}
local state={Active=true,Context=ctx,Task1={Name="set_field"},Task2={Name="flames",Priority=30},Humanoid={Health=100,WalkSpeed=20},FieldName="Rose",FieldPosition=p(0),FieldSize=p(60,60),Root={Position=p(-25,0)}}
local function allow(kind,time,pos,bucket,id,collect) state.Task2.Name=kind;return Motion.allow(state,config,ctx,pos,bucket,id,collect,time)end
check(allow("flames",0,p(10)));local ok,wait,stop=allow("bubbles",.01,p(-10));check(not ok and wait>=.28 and stop,"first blocked target stops stale motion")
ok,wait,stop=allow("token",.1,p(25));check(not ok and wait>0 and not stop,"no repeated stop")
check(allow("flames",.1,p(10)),"same target continues without delay")
check(not allow("flower",.299,p(25)));check(allow("flower",.3,p(25)),"300ms boundary")
local bucket={};check(allow("clouds",.6,p(4),bucket,1));check(allow("clouds",.61,p(9),bucket,1),"same moving target allowed")
check(not allow("clouds",.62,p(9),bucket,2),"different object not allowed")
check(allow("prio_token",.63,p(9)),"urgent priority bypass")
check(allow("flames",.64,p(10)),"fresh ordinary lease after urgent work")
check(allow("token_link",.65,p(-10)),"Link bypass")
check(allow("precise",.66,p(0)),"Precise bypass")
check(allow("xflame",.67,p(1),bucket,1,true),"X-Flame precise bypass")
check(allow("xflame",.68,p(15)),"X-Flame cluster gated")
check(not allow("flames",.7,p(-15)))
ctx.XFlame=true;check(not allow("flames",.71,p(-15)),"lineup flame cluster still gated");ctx.XFlame=nil
for _,flag in {"Avoid","BossGuard","Precise","ComboField","Gumdrops","ActiveQuest","RbcAdaptive","RbcConvert","LootOnly","LootTreats","Passive","SkipConvert","FieldRetry","NoField","NoFarm","IgnorePrio","IgnoreTokenLink","IgnorePrioBuff"} do
 ctx[flag]=true;check(allow("flames",.72,p(-15)),flag.." bypass");ctx[flag]=nil;check(allow("flames",.73,p(10)))
end
for _,job in {"mobs","windy","mondo","quests","rbc","planters"} do state.Task1.Name=job;ctx.FarmSource=job;check(allow("flames",.74,p(-15)));state.Task1.Name="set_field";ctx.FarmSource="set_field";check(allow("flames",.75,p(10))) end
state.FieldName="Pine";check(allow("flower",.76,p(-20)),"field resets gate");state.FieldName="Rose";check(allow("flames",.77,p(10)))
state.Humanoid={Health=100,WalkSpeed=20};check(allow("flower",.78,p(-20)),"respawn resets gate")
manual=true;check(allow("flames",.79,p(10)),"manual bypass existing stop controls");manual=false
-- Prove event coalescing across different environmental tasks, and no urgent cancellation.
state.Task2={Name="flower",Priority=100};local man={Priorities={flames=30,xflame=15,bubbles=29,clouds=40,fuzz_bombs=41}}
check(Motion.canWake(state,config,man,ctx,"flames","Rose",1));check(not Motion.canWake(state,config,man,ctx,"bubbles","Rose",1.01));check(not Motion.canWake(state,config,man,ctx,"clouds","Rose",1.2));check(Motion.canWake(state,config,man,ctx,"fuzz_bombs","Rose",1.31));check(not Motion.canWake(state,config,man,ctx,"flames","Pine",2));state.Task2.Name="prio_token";check(not Motion.canWake(state,config,man,ctx,"xflame","Rose",2),"fire cannot cancel priority loot")
state.Task2.Name="precise";check(not Motion.canWake(state,config,man,ctx,"xflame","Rose",2));state.Task2.Name="flower"
local buffs={};local function buff(k) local v=buffs[k];if v then return v[1],v[2] end end
check(Motion.flameJob(config,100,buff)==nil,"no actual aura/heat, no preemption");buffs["Flame Heat"]={97};check(Motion.flameJob(config,100,buff)==nil);buffs["Flame Heat"]={95};check(Motion.flameJob(config,100,buff)=="flames");buffs["Scorching Star Aura"]={90,23};check(Motion.flameJob(config,100,buff)=="xflame");config.scorching_score=20;check(Motion.flameJob(config,100,buff)=="flames");check(Motion.flameJob({face_fires=true},100,buff)==nil)
check(not Motion.bubbleEnabled({face_bubbles=true},buff));check(Motion.bubbleEnabled({bubbles=true},buff));check(not Motion.bubbleEnabled({pop_star=true},buff));buffs["Pop Star Aura"]={90,1};check(Motion.bubbleEnabled({pop_star=true},buff))
-- Actual shared cluster selector: stable hold, useful coverage, moved/invalid cluster, field reset.
local V={new=function(x,y,z)return p(x,z,y)end};local Target=luau.load("local Vector3=...\n"..read("src/tasks/farm/utils/flame_target.luau"))(V)
local function range()return true end;local function hit()return false end
state.Root.Position=p(-25);state.FieldPosition=p(0);state.FieldSize=p(60,60);state.FieldName="Rose"
local a,b,c,d=p(10,0),p(13,1),p(16,0),p(20,0);local flames={[a]=true,[b]=true,[c]=true}
local goal=Target.pick(state,ctx,flames,true,0,range,hit);check(goal~=nil and goal.X>0,"first cluster chosen");flames[d]=true;local held=Target.pick(state,ctx,flames,true,.1,range,hit);check(held==goal,"new flame retains center within 600ms")
state.Root.Position=goal;check(Target.pick(state,ctx,flames,true,.2,range,hit)==nil,"no move when already within equivalent coverage")
state.Root.Position=p(25);local old=flames;flames={[p(-20)]=true,[p(-23,2)]=true};local moved=Target.pick(state,ctx,flames,true,.3,range,hit);check(moved and moved.X<0,"empty old cluster invalidates immediately")
check(Target.pick(state,ctx,{},true,.4,range,hit)==nil);state.Root.Position=p(-20);check(Target.pick(state,ctx,flames,true,.5,range,hit)==nil,"already covered all flames")
state.Root.Position=p(25);check(Target.pick(state,ctx,flames,false,.6,range,hit)~=nil,"legacy special mode still returns grid target")
state.Root.Position=p(-25);flames=old;local excluded=Target.pick(state,ctx,flames,true,.7,function(pos)return pos.X<0 end,hit);check(not excluded or excluded.X<0,"range restriction honored")
-- Run real Flame and X-Flame task entry points. No artificial particle data beyond isolated fixture.
local registered={};local items={Flame={},Precise={},PreciseCollected={},Field={Rose={BuffToken={}}}};local manager={EnabledTasks={},Add=function(name,fn)registered[name]=fn end}
local now=10;local moves={};local ws={GetServerTimeNow=function()return 100 end};local osMock={clock=function()return now end}
local function req(k)
 if k=="@s/core/manager" then return manager elseif k=="@s/state" then return state elseif k=="@s/listeners/state" then return {Items=items} elseif k=="@s/core/config" then return {State=config} elseif k=="@s/listeners/get_item_field" then return function()return "Rose"end elseif k=="@s/tasks/farm/utils/check_range" then return range elseif k=="@s/tasks/farm/utils/hit" then return hit elseif k=="@s/remotes" then return {GetBuffInfo=buff} elseif k=="@s/movement" then return {FarmParticle=function(pos,dist,_,_,_,_,_,_,validate)table.insert(moves,{pos,dist,validate});if validate then check(validate(),"live cluster validator accepts observed fire") end;return true end} elseif k=="@s/core/farm_motion" then return Motion elseif k=="@s/tasks/farm/utils/flame_target" then return Target else error(k) end
end
luau.load("local require,os,workspace,Vector3=...\n"..read("src/tasks/farm/red/flames.luau"))(req,osMock,ws,V)
luau.load("local require,os,workspace,Vector3=...\n"..read("src/tasks/farm/red/xflame.luau"))(req,osMock,ws,V)
config.scorching_score=0;config.precise=false;state.Root.Position=p(-25);state.Task2.Name="flames";for pos in old do items.Flame[pos]={End=20}end
check(registered.flames(ctx) and #moves==1,"ordinary flame task delegates stabilized target");state.Root.Position=moves[1][1];check(registered.flames(ctx) and #moves==1,"no repeat movement inside coverage")
state.Root.Position=p(-25);state.Task2.Name="xflame";check(registered.xflame(ctx) and #moves==2,"Scorching cluster uses same selection")
for _,data in items.Flame do data.End=now-1 end;check(not moves[2][3](),"mid-walk stale cluster validator rejects");check(registered.xflame(ctx) and #moves==2,"expired fire not used")
-- Exercise real LocalFX callback with isolated game-service mocks. Flame and
-- bubble observations remain recorded even when no cancellation is justified.
local event,cancels=nil,{};local eventMotion=newMotion();local eitems={Flame={},Bubble={},Shower={},Lob={},CogSaw={},CrabCoconut={},ComboCoconut={},Coconut={},Precise={},PreciseGroup={},Field={}}
local emanager={EnabledTasks={},Priorities={xflame=15,flames=30,bubbles=29},CancelTask1=function()end,CancelTask2=function(name)table.insert(cancels,name)end}
local user={UserId=7};local ws2={ServerTime={},GetServerTimeNow=function()return 100 end};local now2=20
local function hookReq(k)
 if k=="@s/types" then return {} elseif k=="@s/core/manager" then return emanager elseif k=="@s/core/config" then return {State=config} elseif k=="@s/services" then return {LocalPlayer=user} elseif k=="@s/state" then return state elseif k=="@s/movement/field" then return {Find=function(pos)return if pos.X>50 then "Other" else "Rose"end,FieldNames={}} elseif k=="@s/listeners/state" then return {Items=eitems,List={}} elseif k=="@s/features/puffshrooms" then return {} elseif k=="@s/features/lob_flight" then return function()end elseif k=="@s/remotes" then return {Events={LocalFX={OnClientEvent={}}},GetBuffInfo=buff} elseif k=="@s/core/farm_motion" then return eventMotion else error(k) end
end
luau.load("local require,os,workspace,game,getconnections,hookfunction,newcclosure=...\n"..read("src/listeners/hooks/particles.luau"))(hookReq,{clock=function()return now2 end},ws2,{ReplicatedStorage={FindFirstChild=function()return nil end}},function()return {{Function=function()end}} end,function(_,f)event=f;return function()end end,function(f)return f end)
state.Task2={Name="flower",Priority=100};config.flames=false;config.scorching=false;config.face_fires=true;local f1=p(0);event("LocalFlames",{PID=7,P=f1,T=10});check(eitems.Flame[f1]~=nil and #cancels==0,"facing-only not preempting")
config.scorching=true;config.flames=true;buffs["Scorching Star Aura"]=nil;buffs["Flame Heat"]={98};local f2=p(2);event("LocalFlames",{PID=7,P=f2,T=10});check(#cancels==0 and eitems.Flame[f2]~=nil,"inactive actions do not wake")
buffs["Flame Heat"]={90};now2=21;event("LocalFlames",{PID=7,P=p(3),T=10});check(#cancels==1 and cancels[1]=="flames")
now2=21.01;event("LocalFlames",{PID=7,P=p(4),T=10});check(#cancels==1,"burst coalesced")
now2=21.4;event("LocalFlames",{PID=7,P=p(100),T=10});check(#cancels==1,"other field ignored for wake")
now2=21.5;buffs["Scorching Star Aura"]={90,10};event("LocalFlames",{PID=7,P=p(5),T=10});check(#cancels==2 and cancels[2]=="xflame","actual aura wakes true job")
now2=22;state.Task2.Name="prio_token";event("LocalFlames",{PID=7,P=p(6),T=10});check(#cancels==2,"no cancel rare loot")
-- Confirm production movement uses the gate in the branch that would issue a new Humanoid:Move.
local movement=read("src/movement/init.luau");check(movement:find("if not walking then",1,true) and movement:find("FarmMotion.allow(State, guardConfig, Context, pos, bucket, id, collect, os.clock())",1,true) and movement:find("task.wait(math.min(remaining, 0.03))",1,true))
print("Flame and routine motion checks: "..n.." passed")