local fs=require("@lune/fs")
local luau=require("@lune/luau")
local checks, now, waits = 0, 0, 0
local manualPaused = false
local function check(ok, message)
	assert(ok,message)
	checks += 1
end
local settings={autofarm=true,stop_everything=false,honey_tokens=false, blooms=true,blooms_red=true,blooms_red_prio=1,blooms_blue=true,blooms_blue_prio=2}
local context={FarmSource="set_field"}
local currentHumanoid={Health=100,WalkSpeed=20}
local State={Active=true,Context=context,Humanoid=currentHumanoid,Root={Position={X=0,Y=0,Z=0}},Task1={Name="set_field"},FieldName="Rose Field"}
local fakeOs={clock=function() return now end}
local lastWait
local fakeTask={wait=function(dt) waits+=1; lastWait=dt; now+=dt end}
local Pace=luau.load("local require,os,task=...\n"..fs.readFile("src/core/action_pace.luau"))(
	function(k) assert(k=="@s/features/manual_pause"); return function() return manualPaused end end,fakeOs,fakeTask
)
local function normal()
	table.clear(context);context.FarmSource="set_field";State.Task1={Name="set_field"}
	manualPaused=false;settings.stop_everything=false;State.Active=true;State.Humanoid.Health=100
end
local function reset()
	context.FarmSource="mobs";State.Task1={Name="mobs"};check(not Pace.ordinary(State,settings,context))
	normal();check(Pace.ordinary(State,settings,context))
end
local bucket={ [1]={},[2]={},[3]={},[4]={} }
check(Pace.allow("token",bucket,1,State,settings,context))
check(Pace.allow("token",bucket,2,State,settings,context))
local before=waits
check(Pace.same("token",bucket,2) and Pace.allow("token",bucket,2,State,settings,context))
check(waits==before,"same action never waits or counts again")
check(not Pace.allow("token",bucket,3,State,settings,context) and waits==before+1 and lastWait<=0.03)
now+=0.6
check(Pace.allow("token",bucket,3,State,settings,context))
bucket[3]={};check(not Pace.same("token",bucket,3),"replaced bucket entry invalidates sticky selection")
bucket[3]=nil;check(not Pace.allow("token",bucket,3,State,settings,context))
for _,source in {"mobs","windy","vicious","mondo","stump_snail","quests","quests_priority","rbc","planters","follow","field_boost","guiding","planter_field","convert"} do
	context.FarmSource=source;State.Task1={Name=source}
	check(not Pace.ordinary(State,settings,context),"exempt job "..source)
end
normal()
for _,flag in {"ActiveQuest","XFlame","Precise","ComboField","Gumdrops","NoField","NoFarm","LootOnly","LootTreats","RbcAdaptive","RbcConvert","BossGuard","Avoid","Passive","SkipConvert","FieldRetry","IgnorePrio","IgnorePrioBuff","IgnoreTokenLink","Cancelled","Cancelled2"} do
	context[flag]=true;check(not Pace.ordinary(State,settings,context),"exempt flag "..flag);context[flag]=nil
end
manualPaused=true;check(not Pace.ordinary(State,settings,context));manualPaused=false
settings.stop_everything=true;check(not Pace.ordinary(State,settings,context));settings.stop_everything=false
State.Humanoid.Health=0;check(not Pace.ordinary(State,settings,context));State.Humanoid.Health=100
check(Pace.ordinary(State,settings,context))
State.Task2={Name="convert"};check(not Pace.ordinary(State,settings,context))
State.Task2=nil

local tasks={}
local Items={Field={},TokensIdMap={},Leaves={},Bloom={}}
local function pos(n) return {X=n,Y=0,Z=n} end
local function fieldBucket()
	return {Token={},ItemToken={},TreatToken={},PriorityToken={},Sticker={},BuffToken={},TokenLink={}}
end
local rose=fieldBucket();Items.Field["Rose Field"]=rose
local QuestTasks={}
local farmed,reject,removeLeaf
local Heartbeat={Wait=function()
	now+=0.05
	if removeLeaf then Items.Leaves[removeLeaf]=nil end
	return 0.05
end}
local modules={
	["@s/types"]={},["@s/core/action_pace"]=Pace,
	["@s/core/manager"]={Add=function(name,fn) tasks[name]=fn end,EnabledTasks={}},
	["@s/state"]=State,["@s/core/config"]={State=settings,Values=settings},
	["@s/listeners/state"]={Items=Items},
	["@s/tasks/farm/overlap"]=function() return true end,
	["@s/tasks/farm/utils/check_range"]=function(p) return p~=reject end,
	["@s/tasks/farm/utils/hit"]=function() return false end,
	["@s/movement"]={FarmParticle=function(_,_,bucket,id) farmed={bucket=bucket,id=id};return false end},
	["@s/features/rbc_score"]={token=function(distance) return distance end},
	["@s/features/quests"]={State={Tasks=QuestTasks}},
	["@s/listeners/get_item_field"]=function(_,data) return data.Field end,
	["@s/services"]={RunService={Heartbeat=Heartbeat}},
}
local function loadTask(path)
	return luau.load("local require,os,task=...\n"..fs.readFile(path))(function(k) return assert(modules[k],k) end,fakeOs,fakeTask)
end
loadTask("src/tasks/farm/tokens/token.luau")
loadTask("src/tasks/farm/particles/blooms.luau")
loadTask("src/tasks/farm/particles/leaves.luau")
reset()
rose.Token[1]={Pos=pos(5)}
Items.TokensIdMap[1]={End=now+100}
tasks.token(context);check(farmed.id==1)
rose.Token[2]={Pos=pos(1)}
Items.TokensIdMap[2]={End=now+100}
tasks.token(context);check(farmed.id==1,"ordinary token stays on valid target")
Items.TokensIdMap[1].End=now
tasks.token(context);check(farmed.id==2,"expired sticky target is reconsidered")
local tokenBurstWaits=waits
context.FarmSource="windy";context.LootOnly=true;State.Task1={Name="windy"}
rose.ItemToken[8]={Pos=pos(2)}
tasks.token(context)
check(farmed.id==8 and waits==tokenBurstWaits,"Windy loot bypass")
context.LootOnly=nil;context.FarmSource="rbc";context.RbcAdaptive=true;State.Task1={Name="rbc"}
tasks.token(context);check(farmed.id==2 and waits==tokenBurstWaits,"RBC adaptive selection and timing unchanged")
reset()
local other=fieldBucket();Items.Field["Clover Field"]=other
other.Token[9]={Pos=pos(0.5)};Items.TokensIdMap[9]={End=now+100}
context.NoField=true
tasks.token(context);check(farmed.id==9 and waits==tokenBurstWaits,"NoField retains cross-field nearest selection")
context.NoField=nil;Items.Field["Clover Field"]=nil
reset()
Items.TokensIdMap[1].End=now+100;rose.Token[2]=nil;Items.TokensIdMap[2]=nil
tasks.token(context);check(farmed.id==1)
rose.Token[2]={Pos=pos(1)};Items.TokensIdMap[2]={End=now+100}
Items.TokensIdMap[1]={End=now+100}
tasks.token(context);check(farmed.id==2,"same token id with new identity is not retained")

reset()
Items.Bloom[1]={Position=pos(5),Field="Rose Field",Petals={"Red"}}
check(tasks.blooms(context)==true and context.Origin==Items.Bloom[1].Position)
context.Origin=nil;context.Range=nil
Items.Bloom[2]={Position=pos(1),Field="Rose Field",Petals={"Red"}}
tasks.blooms(context);check(context.Origin==Items.Bloom[1].Position,"sticky equal-priority bloom")
context.Origin=nil;context.Range=nil
Items.Bloom[3]={Position=pos(3),Field="Rose Field",Petals={"Blue"}}
tasks.blooms(context);check(context.Origin==Items.Bloom[3].Position,"higher-priority bloom displaces sticky one")
context.Origin=nil;context.Range=nil
QuestTasks.Blooms=true;QuestTasks.PetalColor="Red";QuestTasks.MatchBloom=function(_,petals) return petals[1]=="Red" end
context.FarmSource="quests";State.Task1={Name="quests"};context.ActiveQuest={}
local prior=waits
tasks.blooms(context);check(context.Origin==Items.Bloom[2].Position and waits==prior,"petal quest matching and timing preserved")
QuestTasks.Blooms=nil;QuestTasks.PetalColor=nil;QuestTasks.MatchBloom=nil

reset()
-- Load leaf module separately with a successful approach and mocked heartbeat.
modules["@s/movement"]={FarmParticle=function(_,_,b,id) farmed={bucket=b,id=id};return true end}
loadTask("src/tasks/farm/particles/leaves.luau")
local leaf1,leaf2={Position=pos(5)},{Position=pos(1)}
Items.Leaves[leaf1]={Field="Rose Field"}
local started=now
check(tasks.leaves(context)==false and farmed.id==leaf1 and now-started>=0.2 and now-started<=0.25,"ordinary leaf wait bounded")
Items.Leaves[leaf2]={Field="Rose Field"}
check(tasks.leaves(context)==false and farmed.id==leaf1,"ordinary leaf sticky")
reject=leaf1.Position
check(tasks.leaves(context)==false and farmed.id==leaf2,"invalid sticky leaf is replaced")
reject=nil
normal();context.FarmSource="mobs";State.Task1={Name="mobs"};removeLeaf=leaf2
local prevWaits=waits
check(tasks.leaves(context)==true and not Items.Leaves[leaf2] and waits==prevWaits,"nonordinary leaf retains prior wait behavior")
removeLeaf=nil

-- Actual ShiftLock code with mocked GUI. Repeated enable calls are paced only
-- in ordinary farming, stop/unlock is immediate.
reset()
local input={MouseBehavior="Default"}
local button={Visible=true,MouseButton1Click={}}
function button:IsA(class) return class=="GuiButton" end
local holder={FindFirstChild=function(_,name) if name=="MouseLockLabel" then return button end end}
local clicks=0
modules["@s/services"]={UserInputService=input,RunService={Heartbeat=Heartbeat},LocalPlayer={PlayerGui={FindFirstChild=function(_,name)
	if name=="ShiftLockButton" then return holder end
end}}}
modules["@s/movement/walk"]={Stopped=function() return false end}
local Enum={MouseBehavior={LockCenter="LockCenter"},ControlMode={MouseLockSwitch="MouseLockSwitch"}}
local movementFace=luau.load("local require,os,Enum,UserSettings,firesignal=...\n"..fs.readFile("src/movement/face.luau"))(
	function(k) return assert(modules[k],k) end,fakeOs,Enum,function() return {GameSettings={}} end,function() clicks+=1 end
)
check(movementFace.ShiftLock(true)==true and clicks==1)
for _=1,100 do check(not movementFace.ShiftLock(true)) end
check(clicks==1,"ordinary repeated ShiftLock calls do not click repeatedly")
now+=0.51;check(movementFace.ShiftLock(true) and clicks==2)
input.MouseBehavior="LockCenter";check(movementFace.ShiftLock(true) and clicks==2)
check(movementFace.ShiftLock(false) and clicks==3,"unlock immediate")
context.FarmSource="quests";State.Task1={Name="quests"};input.MouseBehavior="Default"
check(movementFace.ShiftLock(true) and movementFace.ShiftLock(true) and clicks==5,"special job behavior not throttled")
local step=luau.load(fs.readFile("src/features/face_step.luau"))()
check(math.abs(step(math.pi,1/60,true))<=math.rad(90)/60)
check(math.abs(step(math.pi,1/60,false)-math.rad(115)/60)<1e-8)
check(step(math.rad(4),1/60,true)==0)
print("PASS",checks,"smooth-farm source checks: pacing, bypasses, live target retention, camera and ShiftLock")
