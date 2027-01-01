local fs=require("@lune/fs")
local luau=require("@lune/luau")
local function read(p) return fs.readFile(p) end
local Levels=luau.load(read("src/utils/token_levels.luau"))()
local Pref=luau.load("local require=...\n"..read("src/utils/token_preference_editor.luau"))(function(k)assert(k=="@s/utils/token_levels");return Levels end)
local Duped=luau.load(read("src/utils/constants/priority/duped.luau"))()
local Tokens=luau.load(read("src/utils/constants/priority/tokens.luau"))()
local n=0
local function check(x,msg)assert(x,msg);n+=1 end
local defaults,keys,legacyCount,prefCount,flagCount={},{},0,0,0
local builder={Tab=function(_,_,x)return x end,Folder=function(_,x)return x end,
 Slider=function(_,id,min,max,default)
   check(not keys[id],"duplicate config key");keys[id]=true;defaults[id]=default
   if id:find("^priority_token_score_") then check(min==-1 and max==100 and default==-1) elseif id:find("^priority_token_level_") then check(min==1 and max==10);legacyCount+=1
   elseif id:find("^priority_token_preference_v2_enabled_") then check(min==0 and max==2 and default==0);flagCount+=1
   else check(min==0 and max==100 and default==0);prefCount+=1 end
   return {}
 end,
 Dropdown=function(_,id,_,default)defaults[id]=default;return {} end
}
local function schemaWith(b)
 return luau.load("local require=...\n"..read("src/ui_modals/schema/priority_tokens.luau"))(function(k)
   if k=="@s/ui_schema/builder" then return b elseif k=="@s/utils/constants/priority/duped" then return Duped
   elseif k=="@s/utils/constants/priority/tokens" then return Tokens elseif k=="@s/utils/token_levels" then return Levels
   elseif k=="@s/utils/token_preference_editor" then return Pref end
   error(k)
 end)
end
schemaWith(builder)
check(legacyCount==67 and prefCount==67 and flagCount==65,"legacy and distinct v2 keys per listed token")
check(Levels.current(defaults,"Bear Morph")==50 and Levels.current(defaults,"Rage")==0)
local state=table.clone(defaults);state.priority_tokens={Ticket=true,["Mythic Egg"]=true}
check(Levels.display(state,"Ticket")==5 and Levels.display(state,"Sticker")==10 and Levels.display(state,"Token Link")==10)
check(Levels.display(state,"Gold Egg")==0)
check(Pref.display(state,"Ticket")==50 and Pref.display(state,"Sticker")==100 and Pref.display(state,"Token Link")==100)
check(Pref.display(state,"Gold Egg")==1,"legacy zero becomes one only in draft")
-- Even a previously stored positive but hidden value is a displayed zero.
local unchecked={priority_tokens={}}
for _,list in {Duped,Tokens.Ability,Tokens.Loot,Tokens.Treats} do
	for _,token in list do
		local name=token.Name
		unchecked[Levels.key(name)]=8
		check(Levels.display(unchecked,name)==0 and Pref.display(unchecked,name)==1,"old visible 0 -> draft 1: "..name)
		check(unchecked[Pref.key(name)]==nil and unchecked[Pref.enabledKey(name)]==nil,"projection did not edit settings")
	end
end
unchecked[Pref.key("Gold Egg")]=7
check(Pref.display(unchecked,"Gold Egg")==7,"explicit new seven on legacy-off row stays seven")
unchecked[Pref.enabledKey("Gold Egg")]=Pref.Disabled
check(Pref.get(unchecked,"Gold Egg")==7 and Pref.display(unchecked,"Gold Egg")==0,"explicit draft off remains off")
unchecked[Pref.key("Gold Egg")]=nil
check(Pref.get(unchecked,"Gold Egg")==1 and Pref.display(unchecked,"Gold Egg")==0,"explicit draft off with unentered score remains off")
check(Pref.ReservedCategory>Pref.Max and Levels.rank(state,"Ticket",{Ticket=true})>10,"separate reserved bounds; legacy untouched")
state[Levels.key("Ticket")]=7
check(Pref.display(state,"Ticket")==70,"old seven projects to seventy")
state[Pref.key("Ticket")]=7
check(Pref.display(state,"Ticket")==7 and Levels.display(state,"Ticket")==7,"explicit new seven never scales")
for _,bad in {-1,101,0/0,math.huge,"bad",1.5} do
 state[Pref.key("Ticket")]=bad
 check(Pref.display(state,"Ticket")==70,"malformed value inherits safe legacy")
end
state[Pref.key("Ticket")]=0;state[Levels.key("Ticket")]=5
check(Pref.display(state,"Ticket")==50)
check(Levels.get({[Levels.key("Ticket")]=99},"Ticket")==10 and Levels.get({[Levels.key("Ticket")]=-5},"Ticket")==1,"legacy validation unchanged")

-- Existing slider/mode UI with synthetic instances only.
local listeners,updates,sliders,buttons,modal,labels={},{},{},{},nil,{}
local function signal() local s={handlers={}}; function s:Connect(f)table.insert(self.handlers,f)end;function s:Once(f)self:Connect(f)end;function s:fire(...)for _,f in self.handlers do f(...) end end;return s end
local config={State=state}
config.Subscribe=function(id,fn)listeners[id]=listeners[id] or {};table.insert(listeners[id],fn);return function()local i=table.find(listeners[id],fn);if i then table.remove(listeners[id],i) end end end
config.GetUpdateEvent=function(id)return updates[id]end
config.Set=function(id,value)state[id]=value;for _,fn in listeners[id] or {} do fn(value) end end
local fakeInstance={new=function()return{}end}
local fakeUDim={new=function(...)return {...}end,fromOffset=function(...)return {...}end}
local fakeVector={new=function(...)return {...}end}
local multiCreates=0
local function req(k)
 if k=="@s/types" then return {}
 elseif k=="@s/core/config" then return config
 elseif k=="@s/utils/token_levels" then return Levels
 elseif k=="@s/utils/token_preference_editor" then return Pref
 elseif k=="@s/library/show_if" then return {SetVisible=function(row,b)row.Visible=b end}
 elseif k=="@s/library/utils" then return {AddListLayout=function()return{}end}
 elseif k=="@s/library/elements/multi_actions" then return function(_,_,_,_,set)multiCreates+=1;return{Commit=function(v)set(v)end,External=function()end}end
 elseif k=="@s/library/elements/button" then return function(row,title)local s={Activated=signal()};local grp=row.Parent and row.Parent.group or row.group or "";buttons[grp..title]=s;return s end
 elseif k=="@s/library/elements/modal" then return function(_,_,title)local d=signal();modal={title=title,Instance={Destroying=d,Destroy=function()d:fire()end},Box={group="",TextBox={Text="",GetPropertyChangedSignal=function()return signal()end}}};return modal end
 elseif k=="@s/library/elements/folder" then return function(_,title)return{Instance={},Box={group=title}}end
 elseif k=="@s/library/elements/slider" then return function(_,name,id,min,max,initial,onChange)local s={Title={},value=initial,min=min,max=max};function s:change(v)onChange(id,v)end;updates[id]=function(v)s.value=v end;sliders[name]=s;return s end
 elseif k=="@s/library/elements/label" then return function(_,text)table.insert(labels,text);return{}end
 elseif k=="@s/utils/constants/priority/duped" then return Duped
 elseif k=="@s/utils/constants/priority/tokens" then return Tokens end
 error(k)
end
local open=luau.load("local require,Instance,UDim2,Vector2,Enum=...\n"..read("src/ui_modals/priority_tokens.luau"))(req,fakeInstance,fakeUDim,fakeVector,{FillDirection={Horizontal=1}})
local function press(id)assert(buttons[id],id).Activated:fire()end
open({})
check(sliders.Ticket.min==0 and sliders.Ticket.max==100 and sliders.Ticket.value==50,"active 0-100 editor")
check(sliders.Sticker.min==0 and sliders.Sticker.value==100 and sliders["Token Link"].max==100)
sliders.Sticker:change(0);check(Levels.current(state,"Sticker")==0);sliders["Token Link"]:change(2);check(state[Levels.liveKey("Token Link")]==2 and sliders["Token Link"].value==2)
sliders.Ticket:change(10);check(state[Levels.liveKey("Ticket")]==10 and state.priority_tokens.Ticket)
sliders["Mythic Egg"]:change(7);check(state[Levels.liveKey("Mythic Egg")]==7)
sliders.Ticket:change(0);check(not state.priority_tokens.Ticket and state[Levels.liveKey("Ticket")]==10)
press("LootEnable All");check(state.priority_tokens.Ticket and sliders.Ticket.value==10 and sliders["Mythic Egg"].value==7)
press("LootDisable All");check(not state.priority_tokens.Ticket and sliders.Ticket.value==0)
press("LootReset");check(state.priority_tokens.Ticket and sliders.Ticket.value==50 and state[Levels.liveKey("Mythic Egg")]==50)
sliders.Sticker:change(3);check(sliders.Sticker.value==3 and state[Levels.liveKey("Sticker")]==3)
config.Set(Levels.liveKey("Ticket"),7);check(sliders.Ticket.value==7)
sliders["Gold Egg"]:change(8)
sliders["Gold Egg"]:change(0)
check(Levels.display(state,"Gold Egg")==0 and state[Levels.liveKey("Gold Egg")]==8)
local legacyState=table.clone(state.priority_tokens)
local multiBefore=multiCreates
local oldTicket=sliders.Ticket
press("Manual 1–100 draft")
check(modal.title=="Priority Tokens: manual draft" and multiCreates==multiBefore,"draft separate, no legacy reset/undo")
check(sliders.Ticket.max==100 and sliders.Ticket.min==0 and sliders.Ticket.value==7)
check(sliders["Gold Egg"].value==1 and not state.priority_tokens["Gold Egg"] and state[Levels.liveKey("Gold Egg")]==8,"UI old zero -> 1 without writing old settings")
sliders["Gold Egg"]:change(0)
check(sliders["Gold Egg"].value==0 and state[Pref.key("Gold Egg")]==1 and state[Pref.enabledKey("Gold Egg")]==Pref.Disabled,"user can still explicitly turn draft off")
sliders["Gold Egg"]:change(1)
check(sliders["Gold Egg"].value==1 and not state.priority_tokens["Gold Egg"],"draft enabling does not enable existing game setting")
check(sliders.Sticker.min==1 and sliders.Sticker.value==3 and sliders["Token Link"].value==2)
oldTicket:change(9);check(state[Levels.liveKey("Ticket")]==7,"old modal callback ignores stale events")
sliders.Ticket:change(7);check(state[Pref.key("Ticket")]==7 and sliders.Ticket.value==7)
sliders["Token Link"]:change(1);check(state[Pref.key("Token Link")]==1 and state[Levels.liveKey("Token Link")]==2)
sliders.Sticker:change(100);sliders.Sticker:change(0);check(state[Pref.key("Sticker")]==100 and sliders.Sticker.value==100,"special cannot turn off")
sliders.Ticket:change(0)
check(state[Pref.key("Ticket")]==7 and state[Pref.enabledKey("Ticket")]==Pref.Disabled and sliders.Ticket.value==0)
check(state.priority_tokens.Ticket==legacyState.Ticket and state[Levels.liveKey("Ticket")]==7)
press("LootEnable All");check(sliders.Ticket.value==7 and state.priority_tokens.Ticket==legacyState.Ticket)
press("LootDisable All");check(sliders.Ticket.value==0 and state.priority_tokens.Ticket==legacyState.Ticket)
press("LootReset");check(state[Pref.key("Ticket")]==50 and state[Levels.liveKey("Ticket")]==7 and state.priority_tokens.Ticket==legacyState.Ticket)
for k,v in legacyState do check(state.priority_tokens[k]==v,"draft kept active selection map") end
for k,v in state.priority_tokens do check(legacyState[k]==v,"draft did not enable other active selections") end
press("Back to active 0–100 priorities")
check(sliders.Ticket.max==100 and sliders.Ticket.value==7 and sliders.Sticker.value==3 and sliders["Token Link"].value==2)
press("Manual 1–100 draft");check(sliders.Ticket.max==100 and sliders.Ticket.value==50 and sliders.Sticker.value==100)
open({});for _,list in listeners do check(#list==0,"subscriptions cleaned on close") end
open({});check(sliders.Ticket.max==100 and sliders.Ticket.value==7)
open({});for _,list in listeners do check(#list==0,"legacy subscriptions cleaned")end

-- Actual configuration schema and import/export with mocked services. No user files.
local serde=require("@lune/serde")
local services={HttpService={JSONEncode=function(_,v)return serde.encode("json",v)end,JSONDecode=function(_,v)return serde.decode("json",v)end}}
local cstate={ActiveConfig="old"};local ctask={spawn=function(fn,...)fn(...)end}
local configReal=luau.load("local require,task=...\n"..read("src/core/config.luau"))(function(k)if k=="@s/types" then return{}elseif k=="@s/state" then return cstate elseif k=="@s/services" then return services end;error(k)end,ctask)
local builderReal=luau.load("local require=...\n"..read("src/ui_schema/builder.luau"))(function()return{}end)
configReal.GenerateDefaults({schemaWith(builderReal)})
check(configReal.Defaults[Levels.key("Ticket")]==5 and configReal.Defaults[Pref.key("Ticket")]==0 and configReal.Defaults[Pref.enabledKey("Ticket")]==0)
local fakeFiles={}
local files=luau.load("local require,task,isfile,readfile=...\n"..read("src/features/config/files.luau"))(
 function(k)if k=="@s/state" then return cstate elseif k=="@s/core/config" then return configReal elseif k=="@s/features/config/autoload" then return{}elseif k=="@s/movement/field" then return{FieldNames={}}elseif k=="@s/services" then return services end;error(k)end,
 ctask,function(path)return fakeFiles[path]~=nil end,function(path)return assert(fakeFiles[path])end)
local old={priority_tokens={Ticket=true},[Levels.key("Ticket")]=7,[Levels.key("Sticker")]=4,[Levels.key("Gold Egg")]=8}
fakeFiles["atlas/legacy.json"]=serde.encode("json",old)
check(files.LoadConfig("legacy"));check(cstate.ActiveConfig=="legacy")
check(Levels.display(configReal.State,"Ticket")==7 and Pref.display(configReal.State,"Ticket")==70 and Pref.display(configReal.State,"Sticker")==40)
check(Pref.display(configReal.State,"Gold Egg")==1 and Levels.display(configReal.State,"Gold Egg")==0 and Levels.get(configReal.State,"Gold Egg")==8 and configReal.State[Pref.key("Gold Egg")]==0 and configReal.State[Pref.key("Ticket")]==0,"read-only migration of legacy zero")
local projected=serde.decode("json",configReal.Export(true))
check(projected[Levels.key("Gold Egg")]==8 and projected[Pref.key("Gold Egg")]==nil and not projected.priority_tokens["Gold Egg"],"opening the draft cannot rewrite exported old hidden score or checkbox")
configReal.Set(Pref.key("Ticket"),7,true);configReal.Set(Pref.enabledKey("Ticket"),1,true)
configReal.Set(Pref.key("Sticker"),1,true);configReal.Set(Pref.key("Token Link"),100,true)
configReal.Set(Pref.enabledKey("Gold Egg"),1,true)
local saved=configReal.Export(true);local decoded=serde.decode("json",saved)
check(decoded[Pref.key("Ticket")]==7 and decoded[Levels.key("Ticket")]==7 and decoded[Pref.key("Sticker")]==1)
check(decoded.priority_tokens.Ticket and not decoded.priority_tokens["Gold Egg"] and decoded[Pref.enabledKey("Gold Egg")]==1,"draft flags distinct in export")
check(decoded[Pref.key("Token Link")]==100,"explicit default stored against sentinel")
fakeFiles["atlas/new.json"]=saved;fakeFiles["atlas/empty.json"]="{}"
check(files.LoadConfig("empty"));check(Pref.get(configReal.State,"Ticket")==50 and Pref.display(configReal.State,"Sticker")==100)
check(files.LoadConfig("new"));check(Pref.display(configReal.State,"Ticket")==7 and Pref.display(configReal.State,"Sticker")==1 and Pref.display(configReal.State,"Gold Egg")==1)
check(files.LoadConfig("legacy"));check(Pref.display(configReal.State,"Ticket")==70 and Pref.display(configReal.State,"Sticker")==40)
check(files.ImportJSON(saved,"restored"));check(Pref.display(configReal.State,"Ticket")==7,"explicit new 7 after re-import")
configReal.Set(Pref.key("Gold Egg"),7,true);configReal.Set(Pref.enabledKey("Gold Egg"),Pref.Inherit,true)
check(Pref.display(configReal.State,"Gold Egg")==7 and Levels.display(configReal.State,"Gold Egg")==0,"explicit new value on legacy-off row")
configReal.Set(Pref.enabledKey("Gold Egg"),Pref.Disabled,true)
local disabled= configReal.Export(true)
check(files.LoadConfig("legacy"));check(Pref.display(configReal.State,"Gold Egg")==1,"old profile still starts at one")
check(files.ImportJSON(disabled,"draft-off"));check(Pref.display(configReal.State,"Gold Egg")==0 and Pref.get(configReal.State,"Gold Egg")==7 and Levels.get(configReal.State,"Gold Egg")==8,"explicit draft off and new value survived profile switch")
configReal.Set(Pref.key("Ticket"),50,true);configReal.Set(Pref.enabledKey("Ticket"),Pref.Disabled,true)
local reset=configReal.Export(true);local decodedReset=serde.decode("json",reset)
check(decodedReset[Pref.key("Ticket")]==50 and decodedReset[Pref.enabledKey("Ticket")]==2 and decodedReset[Levels.key("Ticket")]==7,"reset numeric and disabled explicit durable")
check(files.LoadConfig("empty"));check(files.ImportJSON(reset,"reset-again"))
check(Pref.display(configReal.State,"Ticket")==0 and Pref.get(configReal.State,"Ticket")==50 and Levels.display(configReal.State,"Ticket")==7,"reset survives import without resurrecting 70")
configReal.Set(Pref.enabledKey("Ticket"),1,true)
check(Pref.display(configReal.State,"Ticket")==50 and Levels.display(configReal.State,"Ticket")==7)
check(files.ImportJSON('{"priority_token_level_ticket":999,"priority_token_level_sticker":-3}',"invalid"))
check(Levels.display(configReal.State,"Ticket")==10 and Levels.display(configReal.State,"Sticker")==1,"legacy clamp preserved")
check(Pref.display(configReal.State,"Ticket")==100 and Pref.display(configReal.State,"Sticker")==10)
print("Token level UI/config checks: "..n.." passed")

configReal.Set(Levels.liveKey("Ticket"),7,true)
configReal.Set(Levels.liveKey("Sticker"),0,true)
local live=configReal.Export(true)
check(files.ImportJSON(live,"live"))
check(Levels.score(configReal.State,"Ticket")==7 and Levels.score(configReal.State,"Sticker")==0)
check(Levels.rank({}, "Ticket", {Ticket=true})==101)
print("PASS active profile scale and special zero")