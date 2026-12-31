local fs=require("@lune/fs")
local luau=require("@lune/luau")
local n=0;local function check(x,msg)assert(x,msg);n+=1 end
local function read(p)return fs.readFile(p)end
local Selection=luau.load(read("src/library/features/multi_selection.luau"))()
local choices={"Rose Field","Clover Field","Bamboo Field"}
for _,id in {"guidingfieldsbl","follow_fields_bl","badges_bl","sprouts_fields_bl","sprouts_rarity_bl","puffs_fields_bl","puffs_priority_fields","roboparty_mobs_bl","quest_claim","planters_nectar_fields_bl","gummy_beacon_fields_bl","boosters_fields_bl","winds_fields_bl","hide_particles_bl","duped_tokens_wl","priority_tokens","memorymatch_bl_Basic"} do
 check(Selection.policy(id)=="all",id);check(Selection.equal(Selection.reset(id,choices,false,{}),{[choices[1]]=true,[choices[2]]=true,[choices[3]]=true}));check(next(Selection.reset(id,choices,true,{x=true}))==nil)
end
for _,id in {"boosters_allowed","quest_allowed_planters","planters_nectar_allowed_planters","planters_rewards_swirled_p","planters_rewards_caustic_p"} do check(Selection.policy(id)=="confirm_all");check(Selection.reset(id,choices,false,{})[choices[3]])end
for _,id in {"printer_eggs","discard_stickers","stacker_stickers","stingers_wl","starsaw_wl","convert_allowed_instants","condenser_nectars","rbc_buy_drives","quest_rj_bee_bl","unknown_future"} do check(Selection.policy(id)=="none",id);check(next(Selection.reset(id,choices,false,{X=true}))==nil);local v=Selection.reset(id,choices,true,{X=true});check(v[choices[1]] and v[choices[3]] and v.X)end
local h=Selection.newHistory();local a={A=true};check(h.Record(a,{B=true}));a.A=nil;check(h.Peek().A);check(not h.Record({B=true},{B=true}));local prev=h.Undo();check(prev.A and not h.Peek());h.Record({}, {A=true});h.Clear();check(not h.Undo())
-- Mock Roblox instances sufficiently to run the real dropdown and shared toolbar.
local function sig()local s={f={}};function s:Connect(fn)table.insert(self.f,fn);return{}end;function s:Once(fn)self:Connect(fn)end;function s:fire(...)for _,fn in table.clone(self.f)do fn(...)end end;return s end
local function dim(xsc,xoff,ysc,yoff)return {X={Scale=xsc,Offset=xoff},Y={Scale=ysc,Offset=yoff}}end
local U={new=dim,fromOffset=function(x,y)return dim(0,x,0,y)end,fromScale=function(x,y)return dim(x,0,y,0)end};local V={new=function(x,y)return {X=x,Y=y}end}
local E={Font={GothamBold=1,GothamMedium=2},TextXAlignment={Left=1},AutomaticSize={X=1},ScrollingDirection={Y=1}};local Col={fromRGB=function(...)return {...}end}
local Methods={};local mt={};local function new(class)
 local t={p={Name=class,ClassName=class,Visible=true,Size=U.fromOffset(20,20),CanvasPosition=V.new(0,0),Text=""},children={},events={}}
 return setmetatable(t,mt)
end
mt.__index=function(t,k) if Methods[k] then return Methods[k] end;if t.p[k]~=nil then return t.p[k] end;for _,c in t.children do if c.Name==k then return c end end;if k=="Activated" or k=="Destroying" or k=="FocusLost" or k=="MouseEnter" or k=="MouseLeave" then t.events[k]=t.events[k] or sig();return t.events[k] end end
mt.__newindex=function(t,k,v)if k=="Parent" then local old=t.p.Parent;if old then local i=table.find(old.children,t);if i then table.remove(old.children,i)end end;if v then table.insert(v.children,t)end end;t.p[k]=v;if t.events[k] then t.events[k]:fire()end end
function Methods:Clone()local c=new(self.ClassName);for k,v in self.p do if k~="Parent" then c.p[k]=v end end;for _,ch in self.children do ch:Clone().Parent=c end;return c end
function Methods:Destroy()self.Destroying:fire();for _,c in table.clone(self.children)do c:Destroy()end;self.Parent=nil end
function Methods:FindFirstChildOfClass(kind)for _,ch in self.children do if ch.ClassName==kind then return ch end end end
function Methods:GetPropertyChangedSignal(k)self.events[k]=self.events[k] or sig();return self.events[k]end
function Methods:IsFocused()return false end;function Methods:ReleaseFocus()end
local utils={ObjectColor={},ObjectLightColor={},Indicator="icon",Tween08={},LayoutTween={},AddCorner=function()end,AddPadding=function()end,AddListLayout=function()end,BindMainColor=function()end}
local confirmations=0;local function confirmFactory()local armed=false;return function()confirmations+=1;if armed then armed=false;return true end;armed=true;return false end end
local I={new=new};local configEvents={};local config={GetEvents=function(id)configEvents[id]=configEvents[id] or {};return configEvents[id]end}
local services={TweenService={Create=function(_,instance,_,props)return {Play=function()for k,v in props do instance[k]=v end end}end}}
local multi=luau.load("local require,Instance,UDim2,Enum,Color3=...\n"..read("src/library/elements/multi_actions.luau"))(function(k)return ({["@s/library/features/multi_selection"]=Selection,["@s/library/utils"]=utils,["@s/library/features/confirm"]=confirmFactory})[k] end,I,U,E,Col)
local dropdown=luau.load("local require,Instance,UDim2,Vector2,Enum,Color3=...\n"..read("src/library/elements/dropdown.luau"))(function(k)return assert(({["@s/types"]={},["@s/core/config"]=config,["@s/services"]=services,["@s/library/show_if"]={Bind=function()end},["@s/library/utils"]=utils,["@s/library/elements/multi_actions"]=multi})[k],k)end,I,U,V,E,Col)
local parent=new("Frame");local values={};local writes=0
local function create(id,list,initial,options)
 values[id]=initial
 return dropdown(parent,id,id,list,initial,function(k,v)writes+=1;values[k]=v;local f=configEvents[k].Update;if f then f(v)end end,options)
end
local function getButton(row,text)for _,c in row.children do if c.Text==text then return c end end;error("button missing: "..text)end
local list={"Rose Field","Clover Field","Bamboo Field","Dandelion Field","Spider Field","Pine Tree Forest","Pepper Patch","Coconut Field","Stump Field"}
local d=create("puffs_priority_fields",list,{[list[1]]=true},{Multiple=true});d.TextButton.Activated:fire();local panel=d.Frame;local row=panel.Frame
check(row.Visible and panel.ScrollingFrame.Position.Y.Offset==56,"toolbar after search and before list")
panel.TextBox.Text="Rose";check(panel.ScrollingFrame.children[2].Visible==false,"search hides nonmatching")
getButton(row,"Reset All").Activated:fire();check(Selection.equal(values.puffs_priority_fields,Selection.reset("puffs_priority_fields",list,false,{})),"reset all includes search-hidden choices")
check(d.TextButton.Frame.TextLabel.Text=="9/9");getButton(row,"Undo").Activated:fire();check(Selection.equal(values.puffs_priority_fields,{[list[1]]=true}),"undo restores previous map")
check(#row.children==1 and getButton(row,"Reset All"),"single button returns to reset")
local button=getButton(row,"Reset All");button.Activated:fire();check(button.Text=="Undo" and #row.children==1,"same button changes label")
button.Activated:fire();check(button.Text=="Reset All" and values.puffs_priority_fields[list[1]],"repeat cycle restores prior choices")
local opt=panel.ScrollingFrame.children[1];opt.Activated:fire();check(not values.puffs_priority_fields[list[1]] and button.Text=="Reset All","manual selection leaves reset available")
button.Activated:fire();check(button.Text=="Undo");opt.Activated:fire();check(button.Text=="Reset All","individual edit invalidates bulk undo")
-- A profile update invalidates local undo history, and closing an open dropdown does too.
getButton(row,"Reset All").Activated:fire();configEvents.puffs_priority_fields.Update({[list[2]]=true});check(getButton(row,"Reset All")~=nil,"external update clears undo")
d.TextButton.Activated:fire();check(not row.Visible and getButton(row,"Reset All")~=nil,"close clears undo");d:Destroy();check(not configEvents.puffs_priority_fields.Update and not configEvents.puffs_priority_fields.DropdownClose)
local bl=create("boosters_fields_bl",choices,{[choices[1]]=true},{Multiple=true,Blacklist=true});bl.TextButton.Activated:fire();getButton(bl.Frame.Frame,"Reset All").Activated:fire();check(next(values.boosters_fields_bl)==nil and bl.TextButton.Frame.TextLabel.Text=="3/3","blacklist reset means every choice allowed")
local risk=create("boosters_allowed",{"Field Dice","Glitter"},{},{Multiple=true});risk.TextButton.Activated:fire();local r=getButton(risk.Frame.Frame,"Reset All");r.Activated:fire();check(next(values.boosters_allowed)==nil,"first click requests confirmation");r.Activated:fire();check(values.boosters_allowed.Glitter and values.boosters_allowed["Field Dice"] and r.Text=="Undo","confirmed reset includes all boosters");r.Activated:fire();check(r.Text=="Undo","first unsafe undo press keeps label");r.Activated:fire();check(r.Text=="Reset All" and next(values.boosters_allowed)==nil,"confirmed undo returns to reset")
local safe=create("printer_eggs",{"Basic Egg","Mythic Egg"},{["Basic Egg"]=true},{Multiple=true});safe.TextButton.Activated:fire();getButton(safe.Frame.Frame,"Clear All").Activated:fire();check(next(values.printer_eggs)==nil,"safe reset clears irreversible consumables")
local su=getButton(safe.Frame.Frame,"Undo");su.Activated:fire();check(next(values.printer_eggs)==nil,"sensitive undo also requires confirm");su.Activated:fire();check(values.printer_eggs["Basic Egg"] and not values.printer_eggs["Mythic Egg"],"confirmed undo restores only actual prior choices");check(su.Text=="Clear All","safe clear label returns")
local dyn={"Rose Field"};local dd=create("guidingfieldsbl",nil,{},{Multiple=true,Values=function()return dyn end});dd.TextButton.Activated:fire();dd.TextButton.Activated:fire();dyn={"Rose Field","Clover Field"};dd.TextButton.Activated:fire();getButton(dd.Frame.Frame,"Reset All").Activated:fire();check(values.guidingfieldsbl["Clover Field"],"dynamic list refresh reflected in Reset All")
local full=create("quest_claim",choices,Selection.reset("quest_claim",choices,false,{}),{Multiple=true});full.TextButton.Activated:fire();local f=getButton(full.Frame.Frame,"Reset All");local prevWrites=writes;f.Activated:fire();check(f.Text=="Reset All" and writes==prevWrites,"no-op reset does not arm undo")
local single=create("field",choices,choices[1],{});single.TextButton.Activated:fire();check(single.Frame.Frame==nil,"single choice unchanged")
print("Multiselect reset / undo checks:",n)
