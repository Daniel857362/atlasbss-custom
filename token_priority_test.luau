local fs = require("@lune/fs")
local luau = require("@lune/luau")
local Levels=luau.load(fs.readFile("src/utils/token_levels.luau"))()
local n = 0
local function check(ok, msg) assert(ok, msg); n += 1 end
local function read(path) return fs.readFile(path) end
local order = luau.load(read("src/tasks/order.luau"))()
local function before(a,b,list) check(table.find(list or order.farm,a) < table.find(list or order.farm,b), a.." before "..b) end
for _, task in {"convert","move_to_field","avoid_mondo","avoid_snail","avoid_vicious","avoid_aphid","avoid_mobs","precise","petals"} do before(task,"token_link"); before(task,"prio_token") end
for _, task in {"duped_smiley","duped_bear","duped_tokens","showers","coconuts","lobs","clouds","fuzz_bombs","leaves","flower","token"} do before("token_link",task); before("prio_token", task) end
for _, task in {"clouds","fuzz_bombs","leaves","flower"} do before("token",task) end
for _, task in {"blooms","bubbles","flames","overlap"} do before(task,"token") end
before("token_link","prio_token"); before("mob_loot","quests_priority",order.main); before("quests_priority","set_field",order.main)
local priorities = luau.load("local require=...\n"..read("src/utils/farm_priorities.luau"))(function(k) return if k=="@s/tasks/order" then order else {} end)
local default = priorities.Parse("")
check(#default==18); check(default[3]=="token_link" and default[4]=="prio_token" and default[14]=="token")
local custom = "showers,precise,duped_smiley,duped_bear,petals,duped_tokens,coconuts,lobs,token_link,prio_token,clouds,blooms,fuzz_bombs,bubbles,flames,token,leaves,flower"
check(table.concat(priorities.Parse(custom),",")==custom,"saved custom unchanged")
local defs=luau.load(read("src/utils/constants/priority/tokens.luau"))()
for _,t in defs.Loot do check(t.Default==true,t.Name) end
for _,t in defs.Treats do check(t.Default~=true,t.Name) end
local can=luau.load(read("src/utils/token_priority_interrupt.luau"))()
local function pos(x,y,z) return {X=x,Y=y or 0,Z=z or 0} end
local ctx={FarmSource="set_field"}
local state={Active=true,Context=ctx,Task1={Name="set_field"},Task2={Name="flower",Priority=100},Root={Position=pos(0)},Humanoid={Health=100,WalkSpeed=20},FieldName="Rose Field"}
local conf={autofarm=true,priority_tokens={Ticket=true}}
local man={Priorities={token_link=10,prio_token=11},EnabledTasks={token_link=true,prio_token=true}}
local function eligible(name,field,where,dur,p,paused) return can(state,conf,man,field or "Rose Field",p or pos(10),dur or 10,name or "prio_token",where or "Rose Field",paused or false) end
for _,task in {"token","clouds","fuzz_bombs","leaves","flower"} do state.Task2.Name=task; check(eligible()); check(eligible("token_link")) end
for _,task in {"convert","move_to_field","avoid_mobs","precise","petals","bubbles","flames","showers","duped_tokens","prio_token","token_link"} do state.Task2.Name=task; check(not eligible(),task) end
state.Task2.Name="flower"
for _,flag in {"Cancelled","Cancelled2","Avoid","BossGuard","NoField","NoFarm","XFlame","Precise","ComboField","ActiveQuest","RbcAdaptive","RbcConvert","Passive","LootOnly","LootTreats","SkipConvert","FieldRetry","IgnorePrio"} do ctx[flag]=true; check(not eligible(),flag); ctx[flag]=nil end
ctx.IgnoreTokenLink=true; check(not eligible("token_link")); ctx.IgnoreTokenLink=nil
for _,name in {"quests","windy","mob_loot","mobs","rbc","planters","follow"} do state.Task1.Name=name; check(not eligible(),name) end
state.Task1.Name="set_field";check(not eligible(nil,"Clover Field"));check(not eligible(nil,nil,"Clover Field"));check(not eligible(nil,nil,nil,0.6));check(not eligible(nil,nil,nil,10,pos(10,8)));check(not eligible(nil,nil,nil,nil,nil,true));ctx.Origin=pos(0);ctx.Range=5;check(not eligible());ctx.Range=nil;ctx.Origin=nil
state.Humanoid.Health=0; check(not eligible());state.Humanoid.Health=100;state.Humanoid.WalkSpeed=0;check(not eligible());state.Humanoid.WalkSpeed=20
conf.autofarm=false;check(not eligible());conf.autofarm=true;conf.stop_everything=true;check(not eligible());conf.stop_everything=false;ctx.Priority=9;check(not eligible());ctx.Priority=nil;man.EnabledTasks.prio_token=false;check(not eligible());man.EnabledTasks.prio_token=true
-- Run the real selector with mocked game state, not a duplicate implementation.
local buckets={Sticker={},PriorityToken={},ItemToken={},BuffToken={},TokenLink={},Token={},TreatToken={}}
local items={Field={["Rose Field"]=buckets},TokensIdMap={},TaskPrioTokens={}}
local selected,selector,linkSelector
local registered={}
local selectorManager={EnabledTasks={},Add=function(n,fn) registered[n]=fn end}
local moduleCache={}
local fakeClock={clock=function() return 0 end}
local fakeWorkspace={GetServerTimeNow=function() return 0 end}
local function req(k)
 if k=="@s/core/manager" then return selectorManager
 elseif k:find("@s/tasks/farm/utils/",1,true)==1 and (k:find("select_",1,true) or k:find("collect_priority_tokens",1,true)) then
  if not moduleCache[k] then moduleCache[k]=luau.load("local require,os,workspace=...\n"..read("src/"..k:sub(4)..".luau"))(req,fakeClock,fakeWorkspace) end
  return moduleCache[k]
 elseif k=="@s/state" then return state
 elseif k=="@s/utils/token_levels" then return Levels
 elseif k=="@s/core/config" then return {State=conf}
 elseif k=="@s/movement" then return {FarmParticle=function(_,_,bucket,id) selected={bucket,id};return true end}
 elseif k=="@s/tasks/farm/utils/check_range" then return function() return true end
 elseif k=="@s/tasks/farm/utils/hit" then return function() return false end
 elseif k=="@s/remotes" then return {GetBuffTile=function() return nil end}
 elseif k=="@s/listeners/state" then return {Items=items}
 else error(k) end
end
luau.load("local require=...\n"..read("src/tasks/farm/tokens/prio_token.luau"))(req)
luau.load("local require=...\n"..read("src/tasks/farm/tokens/token_link.luau"))(req)
selector,linkSelector=registered.prio_token,registered.token_link
buckets.Sticker[1]=pos(15);buckets.PriorityToken[1]=pos(15);buckets.PriorityToken[2]=pos(1);items.TokensIdMap[1]={End=20};items.TokensIdMap[2]={End=20}
check(selector({}) and selected[1]==buckets.Sticker and selected[2]==1,"sticker precedes closer loot")
items.TokensIdMap[1].End=0.1;check(selector({}) and selected[2]==2,"expired sticker cannot win")
-- Custom levels, distance tie, sticker default/override, reachable targets.
items.TokensIdMap[1].End=20; items.TokensIdMap[2].Name="Ticket"
conf[Levels.key("Sticker")]=3; conf[Levels.key("Ticket")]=10
check(selector({}) and selected[2]==2,"high item beats lower sticker")
conf[Levels.key("Sticker")]=10;check(selector({}) and selected[2]==1,"sticker wins level tie")
buckets.Sticker[1]=nil;buckets.PriorityToken[1]=nil
buckets.PriorityToken[3]=pos(12); items.TokensIdMap[3]={End=20,Name="Mythic Egg"}
conf[Levels.key("Ticket")]=2;conf[Levels.key("Mythic Egg")]=10
check(selector({}) and selected[2]==3,"far level 10 beats near level 2")
items.TokensIdMap[3].End=0.2;check(selector({}) and selected[2]==2,"expired high-level token loses")
items.TokensIdMap[3].End=20;conf[Levels.key("Ticket")]=10;check(selector({}) and selected[2]==2,"equal level prefers nearest")
conf[Levels.liveKey("Ticket")]=79;conf[Levels.liveKey("Mythic Egg")]=80
check(selector({}) and selected[2]==3,"80 beats a closer 79")
conf[Levels.liveKey("Ticket")]=100
check(selector({}) and selected[2]==2,"100 wins")
items.TaskPrioTokens["Mythic Egg"]=true;check(selector({}) and selected[2]==3,"task-required item remains ahead")
conf[Levels.liveKey("Ticket")]=nil;conf[Levels.liveKey("Mythic Egg")]=nil
items.TaskPrioTokens["Mythic Egg"]=nil;buckets.PriorityToken[3]=nil
buckets.ItemToken[2]=pos(1);check(selector({LootOnly=true}) and selected[2]==2)
-- Both real task entry points compare Link with the named token candidates.
buckets.TokenLink[40]=pos(3);items.TokensIdMap[40]={End=20};conf[Levels.key("Ticket")]=7
conf[Levels.key("Token Link")]=1;check(linkSelector({}) and selected[2]==2,"low link defers to higher loot")
check(selector({}) and selected[2]==2,"same result if priority slot comes first")
conf[Levels.key("Token Link")]=10;check(linkSelector({}) and selected[2]==40,"higher link wins")
check(selector({}) and selected[2]==40,"link wins even if custom priority task is earlier")
conf[Levels.key("Token Link")]=7;check(linkSelector({}) and selected[2]==40,"equal level retains Link precedence")
items.TokensIdMap[40].End=0.1;check(linkSelector({}) and selected[2]==2,"expired link loses")
items.TokensIdMap[40].End=20;buckets.TokenLink[40]=pos(3,8);check(selector({}) and selected[2]==2,"unreachable high link loses")
buckets.TokenLink[40]=pos(3);check(selector({IgnoreTokenLink=true}) and selected[2]==2);check(linkSelector({IgnorePrio=true}) and selected[2]==40)
selectorManager.EnabledTasks.token_link=false;check(selector({}) and selected[2]==2);selectorManager.EnabledTasks.token_link=true
selectorManager.EnabledTasks.prio_token=false;conf[Levels.key("Token Link")]=1;check(linkSelector({}) and selected[2]==40);selectorManager.EnabledTasks.prio_token=true
for _,flag in {"LootOnly","RbcAdaptive","RbcConvert","BossGuard","Avoid","XFlame","Precise","ComboField","NoField","NoFarm","Passive","ActiveQuest","SkipConvert","LootTreats"} do
 local c={[flag]=true}; check(linkSelector(c) and selected[2]==40,"special Link independent: "..flag)
 -- Adaptive selector needs its separate scoring fixture; Link isolation suffices here.
 if flag~="RbcAdaptive" then check(selector(c) and selected[2]==2,"special loot independent: "..flag) end
end
for _,job in {"mobs","windy","mob_loot","mondo","vicious","quests","rbc","planters"} do
 state.Task1.Name=job;check(linkSelector({}) and selected[2]==40,"job maintains separate Link: "..job);check(selector({}) and selected[2]==2,"job maintains separate loot: "..job)
end
state.Task1.Name="set_field";check(linkSelector({FarmSource="quests"}) and selected[2]==40)
check(linkSelector({FieldRetry=true}) and selected[2]==40);check(linkSelector({Gumdrops=true}) and selected[2]==40)
buckets.TokenLink[40]=nil;items.TokensIdMap[40]=nil
-- Exercise real token hook classification and one-shot cancellation in isolation.
local event, cancels = nil,0
man.CancelTask2=function(name) cancels+=1;ctx.Cancelled2=true end
local function hookReq(k)
 if k=="@s/types" then return {} elseif k=="@s/core/config" then return {State=conf,Subscribe=function(_,cb) end}
 elseif k=="@s/core/manager" then return man
 elseif k=="@s/state" then return state
 elseif k=="@s/utils/token_levels" then return Levels
 elseif k=="@s/core/config" then return {State=conf}
 elseif k=="@s/utils/token_priority_interrupt" then return can
 elseif k=="@s/features/manual_pause" then return function() return false end
 elseif k=="@s/movement/field" then return {Find=function() return "Rose Field" end}
 elseif k=="@s/utils/constants/bear_morph" then return luau.load(read("src/utils/constants/bear_morph.luau"))()
 elseif k=="@s/utils/constants/priority/duped" then return {}
 elseif k=="@s/utils/constants/priority/tokens" then return defs
 elseif k=="@s/listeners/state" then return {Items=items,List={}}
 elseif k=="@s/services" then return {ReplicatedStorage={EggTypes={GetChildren=function() return {} end}}}
 elseif k=="@s/remotes" then return {Events={CollectibleEvent={OnClientEvent={}}}} end
 error(k)
end
luau.load("local require,os,getconnections,hookfunction,newcclosure=...\n"..read("src/listeners/hooks/tokens.luau"))(hookReq,{clock=function() return 0 end},function() return {{Function=function() end}} end,function(_,f) event=f;return function() end end,function(f) return f end)
local function spawn(id,icon,rainbow,dur) ctx.Cancelled2=nil;event("Spawn",{ID=id,Icon=icon,Pos=pos(2),Dur=dur or 10,Rainbow=rainbow}) end
spawn(10,"rbxassetid://1629547638");check(cancels==1 and buckets.TokenLink[10]~=nil)
spawn(10,"rbxassetid://1629547638");check(cancels==1,"duplicate ignored")
spawn(11,"rbxassetid://1674871631");check(cancels==2 and buckets.PriorityToken[11]~=nil)
check(items.TokensIdMap[11].Name=="Ticket")
conf.priority_tokens.Ticket=nil; Levels.refresh(items,conf,0);check(buckets.PriorityToken[11]==nil and buckets.Token[11]~=nil and items.TokensIdMap[11].Bucket1==buckets.Token)
conf.priority_tokens.Ticket=true; Levels.refresh(items,conf,0);check(buckets.Token[11]==nil and buckets.PriorityToken[11]~=nil and items.TokensIdMap[11].Bucket1==buckets.PriorityToken)
buckets.PriorityToken[11]=nil;conf.priority_tokens.Ticket=nil; Levels.refresh(items,conf,0);check(buckets.Token[11]==nil,"never restore removed target")
conf.priority_tokens.Ticket=true
spawn(12,"rbxassetid://1",true);check(cancels==3 and buckets.Sticker[12]~=nil)
spawn(13,"rbxassetid://2");check(cancels==3 and buckets.Token[13]~=nil)
spawn(14,"rbxassetid://1629547638",false,0.1);check(cancels==3)
state.Task2.Name="convert";spawn(15,"rbxassetid://1629547638");check(cancels==3)
event("Collect",{ID=12});check(items.TokensIdMap[12]==nil and buckets.Sticker[12]==nil and buckets.PriorityToken[12]==nil)
local function checkAbility(name,icon)
 conf.priority_tokens[name]=true
 conf[Levels.liveKey(name)]=87
 spawn(55,icon)
 check(items.TokensIdMap[55].Name==name and buckets.PriorityToken[55]~=nil and Levels.rank(conf,name)==87,name)
 conf.priority_tokens[name]=nil
 Levels.refresh(items,conf,0)
 check(buckets.Token[55]~=nil and not buckets.PriorityToken[55])
 event("Collect",{ID=55})
end
for _,icon in hookReq("@s/utils/constants/bear_morph") do
 checkAbility("Bear Morph",icon)
 checkAbility("Bear Morph",(icon:gsub("rbxassetid://","http://www.roblox.com/asset/?id=")))
end
checkAbility("Rage","rbxassetid://1442700745")
for i,asset in {"1472135114","2028574353","1629547638"} do
 spawn(80+i,"https://www.roblox.com/asset/?id="..asset)
 check((if i==3 then buckets.TokenLink else buckets.TreatToken)[80+i]~=nil,"URL token "..asset)
end
print("Token priority checks: "..n.." passed")local wakeups=0
man.CancelTask1=function(name) assert(name=="mob_loot");wakeups+=1 end
items.AwaitDrop={field="Rose Field",admitUntil=3}
spawn(9001,"rbxassetid://987654321")
check(wakeups==1 and items.TokensIdMap[9001].Spawned,"late drop wakes pending session")
items.AwaitDrop.admitUntil=-1
spawn(9002,"rbxassetid://987654321")
check(wakeups==1,"expired drop window does not interrupt farming")
