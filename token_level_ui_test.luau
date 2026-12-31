local fs=require("@lune/fs")
local luau=require("@lune/luau")
local function read(p) return fs.readFile(p) end
local Levels=luau.load(read("src/utils/token_levels.luau"))()
local Duped=luau.load(read("src/utils/constants/priority/duped.luau"))()
local Tokens=luau.load(read("src/utils/constants/priority/tokens.luau"))()
local n=0;local function check(x,msg) assert(x,msg);n+=1 end
local defaults={};local keys={};local count=0
local builder={Tab=function(_,_,x)return x end,Folder=function(_,x)return x end,Slider=function(_,id,min,max,default) check(not keys[id],"duplicate config key"); keys[id]=true; defaults[id]=default;count+=1;check(min==1 and max==10);return {} end,Dropdown=function(_,id,_,default) defaults[id]=default;return {} end}
luau.load("local require=...\n"..read("src/ui_modals/schema/priority_tokens.luau"))(function(k)
 if k=="@s/ui_schema/builder" then return builder elseif k=="@s/utils/constants/priority/duped" then return Duped elseif k=="@s/utils/constants/priority/tokens" then return Tokens elseif k=="@s/utils/token_levels" then return Levels else error(k) end end)
check(count==65,"every listed name plus Sticker and Token Link is configured")
-- Legacy profile contains boolean choices only, numeric defaults must not override those choices.
local state=table.clone(defaults);state.priority_tokens={Ticket=true,["Mythic Egg"]=true}
check(Levels.display(state,"Ticket")==5);check(Levels.display(state,"Sticker")==10);check(Levels.display(state,"Token Link")==10);check(Levels.display(state,"Gold Egg")==0)
check(Levels.get({[Levels.key("Ticket")]=99},"Ticket")==10);check(Levels.get({[Levels.key("Ticket")]=-5},"Ticket")==1);check(Levels.get({[Levels.key("Ticket")]=0/0},"Ticket")==5);check(Levels.get({[Levels.key("Ticket")]=math.huge},"Ticket")==5);check(Levels.get({[Levels.key("Ticket")]="bad"},"Ticket")==5)
local listeners,updates,sliders,buttons,modal={}, {}, {}, {},nil
local function signal() local s={handlers={}}; function s:Connect(f) table.insert(self.handlers,f) end;function s:Once(f) self:Connect(f) end;function s:fire(...) for _,f in self.handlers do f(...) end end;return s end
local config={State=state}
config.Subscribe=function(id,fn) listeners[id]=listeners[id] or {};table.insert(listeners[id],fn);return function() local i=table.find(listeners[id],fn);if i then table.remove(listeners[id],i) end end end
config.GetUpdateEvent=function(id) return updates[id] end
config.Set=function(id,value) state[id]=value;for _,fn in listeners[id] or {} do fn(value) end end
local fakeInstance={new=function() return {} end}
local fakeUDim={new=function(...) return {...} end,fromOffset=function(...)return {...}end}
local fakeVector={new=function(...)return {...}end}
local function req(k)
 if k=="@s/types" then return {} elseif k=="@s/core/config" then return config elseif k=="@s/utils/token_levels" then return Levels elseif k=="@s/library/show_if" then return {SetVisible=function(row,b) row.Visible=b end} elseif k=="@s/library/utils" then return {AddListLayout=function() return {} end} elseif k=="@s/library/elements/multi_actions" then return function(_,_,_,_,set) return {Commit=function(v)set(v)end,External=function()end} end elseif k=="@s/library/elements/button" then return function(row,title) local s={Activated=signal()};buttons[row.Parent.group..title]=s;return s end elseif k=="@s/library/elements/modal" then return function() local d=signal();modal={Instance={Destroying=d,Destroy=function()d:fire()end},Box={TextBox={Text="",GetPropertyChangedSignal=function()return signal()end}}};return modal end elseif k=="@s/library/elements/folder" then return function(_,title) return {Instance={},Box={group=title}} end elseif k=="@s/library/elements/slider" then return function(_,name,id,min,max,initial,onChange) local s={Title={},value=initial,min=min,max=max};function s:change(v) onChange(id,v) end;updates[id]=function(v)s.value=v end;sliders[name]=s;return s end elseif k=="@s/library/elements/label" then return function() end elseif k=="@s/utils/constants/priority/duped" then return Duped elseif k=="@s/utils/constants/priority/tokens" then return Tokens else error(k) end
end
local open=luau.load("local require,Instance,UDim2,Vector2,Enum=...\n"..read("src/ui_modals/priority_tokens.luau"))(req,fakeInstance,fakeUDim,fakeVector,{FillDirection={Horizontal=1}})
open({});check(sliders.Ticket.min==0 and sliders.Ticket.max==10 and sliders.Ticket.value==5);check(sliders.Sticker.min==1 and sliders.Sticker.value==10);check(sliders["Token Link"].min==1 and sliders["Token Link"].max==10 and sliders["Token Link"].value==10);sliders["Token Link"]:change(2);check(state[Levels.key("Token Link")]==2 and sliders["Token Link"].value==2)
sliders.Ticket:change(10);check(state[Levels.key("Ticket")]==10 and state.priority_tokens.Ticket and sliders.Ticket.value==10)
sliders["Mythic Egg"]:change(7);check(state[Levels.key("Mythic Egg")]==7 and sliders["Mythic Egg"].value==7)
sliders.Ticket:change(0);check(not state.priority_tokens.Ticket and state[Levels.key("Ticket")]==10 and sliders.Ticket.value==0)
buttons["LootEnable All"].Activated:fire();check(state.priority_tokens.Ticket and sliders.Ticket.value==10 and sliders["Mythic Egg"].value==7)
buttons["LootDisable All"].Activated:fire();check(not state.priority_tokens.Ticket and sliders.Ticket.value==0)
buttons["LootReset"].Activated:fire();check(state.priority_tokens.Ticket and sliders.Ticket.value==5 and state[Levels.key("Mythic Egg")]==5)
sliders.Sticker:change(3);check(sliders.Sticker.value==3 and state[Levels.key("Sticker")]==3)
-- Verify saved numeric state can reconstruct the view after close / reopen.
config.Set(Levels.key("Ticket"),9);check(sliders.Ticket.value==9);open({});for _,list in listeners do check(#list==0,"modal subscriptions cleaned") end
open({});check(sliders.Ticket.value==9 and sliders.Sticker.value==3 and sliders["Token Link"].value==2);open({});for _,list in listeners do check(#list==0) end
-- Actual config generation/export/import (mock only Roblox service and scheduler).
local serde=require("@lune/serde")
local services={HttpService={JSONEncode=function(_,v)return serde.encode("json",v)end,JSONDecode=function(_,v)return serde.decode("json",v)end}}
local cstate={ActiveConfig="old"};local ctask={spawn=function(fn,...)fn(...)end}
local configReal=luau.load("local require,task=...\n"..read("src/core/config.luau"))(function(k) if k=="@s/types" then return {} elseif k=="@s/state" then return cstate elseif k=="@s/services" then return services end;error(k) end,ctask)
local builderReal=luau.load("local require=...\n"..read("src/ui_schema/builder.luau"))(function()return{}end)
local schemaReal=luau.load("local require=...\n"..read("src/ui_modals/schema/priority_tokens.luau"))(function(k) if k=="@s/ui_schema/builder" then return builderReal elseif k=="@s/utils/constants/priority/duped" then return Duped elseif k=="@s/utils/constants/priority/tokens" then return Tokens elseif k=="@s/utils/token_levels" then return Levels end;error(k) end)
configReal.GenerateDefaults({schemaReal});check(configReal.Defaults[Levels.key("Ticket")]==5 and configReal.Defaults[Levels.key("Sticker")]==10)
local files=luau.load("local require,task=...\n"..read("src/features/config/files.luau"))(function(k) if k=="@s/state" then return cstate elseif k=="@s/core/config" then return configReal elseif k=="@s/features/config/autoload" then return {} elseif k=="@s/movement/field" then return {FieldNames={}} elseif k=="@s/services" then return services end;error(k) end,ctask)
check(files.ImportJSON('{"priority_tokens":{"Ticket":true}}',"legacy"));check(Levels.display(configReal.State,"Ticket")==5);check(Levels.display(configReal.State,"Gold Egg")==0)
configReal.Set(Levels.key("Ticket"),9,true);configReal.Set(Levels.key("Sticker"),2,true);configReal.Set(Levels.key("Token Link"),4,true);local saved=configReal.Export(true);local decoded=serde.decode("json",saved);check(decoded[Levels.key("Ticket")]==9 and decoded[Levels.key("Sticker")]==2 and decoded[Levels.key("Token Link")]==4 and decoded.priority_tokens.Ticket)
check(files.ImportJSON('{}',"other"));check(Levels.display(configReal.State,"Ticket")==5 and Levels.display(configReal.State,"Sticker")==10)
check(files.ImportJSON(saved,"restored"));check(Levels.display(configReal.State,"Ticket")==9 and Levels.display(configReal.State,"Sticker")==2 and Levels.display(configReal.State,"Token Link")==4 and Levels.display(configReal.State,"Gold Egg")==0)
check(files.ImportJSON('{"priority_token_level_ticket":999,"priority_token_level_sticker":-3}',"invalid"));check(Levels.display(configReal.State,"Ticket")==10 and Levels.display(configReal.State,"Sticker")==1)
print("Token level UI/config checks: "..n.." passed")