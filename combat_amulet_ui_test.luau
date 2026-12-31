-- Isolated GUI mock and real, data-only comparator. Does not launch Atlas or Roblox.
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local Compare = require("./src/features/combat_amulet_compare").Compare
local checks = 0
local function check(ok, message)
	assert(ok, message)
	checks += 1
end
local function signal()
	local callbacks = {}
	local s = {}
	function s:Connect(fn)
		table.insert(callbacks, fn)
		return { Disconnect = function()
			local i = table.find(callbacks, fn)
			if i then table.remove(callbacks, i) end
		end }
	end
	function s:Once(fn)
		local conn
		conn = self:Connect(function(...)
			conn.Disconnect()
			fn(...)
		end)
		return conn
	end
	function s:fire(...)
		for _, fn in table.clone(callbacks) do fn(...) end
	end
	return s
end

local methods = {}
local meta = {}
local function make(class)
	return setmetatable({props={ClassName=class, Name=class, Text=""}, children={}, signals={}, dead=false},meta)
end
function meta.__index(t,k)
	if methods[k] then return methods[k] end
	if t.props[k] ~= nil then return t.props[k] end
	for _, c in t.children do if c.Name == k then return c end end
	if k == "Activated" or k == "Destroying" then
		t.signals[k] = t.signals[k] or signal()
		return t.signals[k]
	end
	return nil
end
function meta.__newindex(t,k,v)
	if k == "Parent" then
		local prior = t.props.Parent
		if prior then
			local i = table.find(prior.children,t)
			if i then table.remove(prior.children,i) end
		end
		if v then table.insert(v.children,t) end
	end
	t.props[k] = v
	if t.signals[k] then t.signals[k]:fire() end
end
function methods:GetPropertyChangedSignal(k)
	self.signals[k] = self.signals[k] or signal()
	return self.signals[k]
end
function methods:Destroy()
	if self.dead then return end
	self.Destroying:fire()
	self.dead = true
	for _, c in table.clone(self.children) do c:Destroy() end
	self.Parent = nil
end

local gui = { Screen=make("ScreenGui"), Main=make("Frame"), SetTitle=function() end, SetMobileToggle=function() end }
local created = {}
local function createModal(parent, main, title, size)
	check(parent==gui.Screen and main==gui.Main,"existing modal factory used")
	local frame=make("Frame")
	frame.Title=title
	frame.Parent=parent
	local box=make("ScrollingFrame")
	box.Parent=frame
	make("TextBox").Parent=box
	table.insert(created,{Instance=frame, Box=box})
	return created[#created]
end
local deps = {
	["@s/features/combat_amulet_compare"] = { Compare=function(rows) return Compare(rows) end },
	["@s/library/elements/modal"]=createModal,
	["@s/library/utils"]={ObjectColor={},AddCorner=function()end,AddPadding=function()end},
}
local calls, last, failCompare=0,nil,false
deps["@s/features/combat_amulet_compare"].Compare=function(rows)
	calls += 1
	last=rows
	if failCompare then error("synthetic comparator failure") end
	return Compare(rows)
end
local function req(k) return assert(deps[k],k) end
local function ctor(...) return {...} end
local E={Font={GothamBold="Bold",GothamMedium="Medium"},TextXAlignment={Left="Left"},TextYAlignment={Center="Center"}}
local editor=luau.load("local require,Instance,Vector2,UDim2,Enum,Color3=...\n"..fs.readFile("src/ui_modals/combat_amulet.luau"))(
	req,{new=make},{new=ctor},{new=ctor,fromOffset=ctor},E,{new=ctor,fromRGB=ctor}
)

-- Verify actual modal registry export, not just grep.
local other = function() end
local function modalReq(k)
	if k=="@s/ui_modals/combat_amulet" then return editor end
	if k=="@s/ui_modals/settings" then return function() return other end end
	return other
end
local modals=luau.load("local require=...\n"..fs.readFile("src/ui_modals/init.luau"))(modalReq)
check(modals.CombatAmulet==editor,"actual registry exports manual editor")

local actions={}
local config = {
	State = {},
	OnChange=function(id,cb) check(not actions[id], "one action registration"); actions[id]=cb end,
	Set=function() error("unexpected config write") end,
}
local actionDeps={["@s/types"]={},["@s/ui_modals"]=modals,["@s/core/config"]=config}
luau.load("local require=...\n"..fs.readFile("src/ui_config_actions/library.luau"))(function(k)return assert(actionDeps[k],k)end)(gui)
for _, suffix in {"kb","snail","ant"} do
	check(type(actions["amulet_"..suffix.."_open"])=="function","three existing actions bound")
	check(actions["amulet_"..suffix]==nil and actions["amulet_"..suffix.."_old"]==nil,"auto behavior untouched")
end

local function open(kind)
	actions["amulet_"..kind.."_open"]()
	return created[#created]
end
local function click(parent,id) parent[id].Activated:fire() end
local function enter(row,name,unit,old,new)
	row.name.Text=name;row.unit.Text=unit;row.current.Text=old;row.candidate.Text=new
end
local function has(b,fragment)
	return string.find(b.Result.Text,fragment,1,true) ~= nil
end

local kb=open("kb")
check(kb.Instance.Title=="King Beetle Amulet (Manual)","King Beetle title")
check(not kb.Box.TextBox,"search removed")
local b=kb.Box
click(b,"Compare")
check(calls==0 and has(b,"Confirm"),"manual completeness opt-in")
enter(b.Stat1,"Attack","%","0","2,5")
click(b,"ConfirmComplete");click(b,"Compare")
check(calls==0 and has(b,"Incomplete"),"direction explicitly required")
click(b.Stat1,"Preference")
click(b,"Compare")
check(calls==0 and has(b,"Confirm"),"editing clears confirmation")
click(b,"ConfirmComplete");click(b,"Compare")
check(calls==1 and last[1].current==0 and last[1].candidate==2.5 and last[1].unit=="%" and last[1].prefer=="higher","zero, comma, unit, explicit direction passed to pure comparator")
check(has(b,"Candidate is better"),"candidate outcome")
check(b.Stat1.StatVerdict.Text=="Candidate preferred on this stat","per-stat verdict")
click(b.Stat1,"Preference");click(b,"ConfirmComplete");click(b,"Compare")
check(has(b,"Current amulet is better"),"lower direction")
click(b.Stat1,"Preference")
click(b.Stat1,"Preference") -- nil, then higher
b.Stat1.candidate.Text="bad";click(b,"ConfirmComplete");local oldCalls=calls;click(b,"Compare")
check(calls==oldCalls and has(b,"Incomplete"),"malformed numeric input does not compare")
b.Stat1.candidate.Text="0x10";click(b,"ConfirmComplete");click(b,"Compare")
check(calls==oldCalls and has(b,"Incomplete"),"hex input rejected")
b.Stat1.candidate.Text="2,5"
click(b,"AddStat")
enter(b.Stat2,"Speed","","2","1")
click(b.Stat2,"Preference")
click(b,"ConfirmComplete");click(b,"Compare")
check(has(b,"Mixed advantages"),"real tradeoff outcome")
check(b.Stat2.StatVerdict.Text=="Current preferred on this stat","second stat verdict")
b.Stat2.name.Text="attack";click(b,"ConfirmComplete");click(b,"Compare")
check(has(b,"Incomplete") and b.Stat1.StatVerdict.Text=="","duplicate name rejected by real comparator")
b.Stat2.name.Text="Speed"
click(b.Stat2,"Remove")
check(not b.Stat2,"remove row")
click(b,"ConfirmComplete");failCompare=true;click(b,"Compare");failCompare=false
check(has(b,"Incomplete"),"comparator exception safe")
local stale=b.Stat1.Preference
local staleCompare=b.Compare
local shell=open("snail")
check(kb.Instance.dead and #gui.Screen.children==1 and shell.Instance.Title=="Shell Amulet (Manual)","switch types replaces modal")
check(shell.Box.Stat1.name.Text=="","Shell draft separate")
enter(shell.Box.Stat1,"Health","%","4","4")
click(shell.Box.Stat1,"Preference");click(shell.Box,"ConfirmComplete");click(shell.Box,"Compare")
check(has(shell.Box,"equal"),"equal outcome")
local oldCount=calls
staleCompare.Activated:fire()
stale.Activated:fire()
check(calls==oldCount,"destroyed UI callbacks cannot compare or edit")
local ant=open("ant")
check(shell.Instance.dead and ant.Instance.Title=="Ant Amulet (Manual)" and ant.Box.Stat1.name.Text=="","Ant draft separate")
enter(ant.Box.Stat1,"Pollen","","3","5")
click(ant.Box.Stat1,"Preference")
for i=1,10 do click(ant.Box,"AddStat") end
check(ant.Box.Stat8~=nil and ant.Box.Stat9==nil and ant.Box.AddStat.Text=="8 stat limit reached","rows bounded")
click(ant.Box.Stat3,"Remove")
check(ant.Box.Stat7~=nil and ant.Box.Stat8==nil,"renumbering after remove")
local again=open("kb")
check(ant.Instance.dead and again.Box.Stat1.name.Text=="Attack" and again.Box.Stat1.candidate.Text=="2,5","King Beetle session draft retained independently")
click(again.Box,"Compare")
check(has(again.Box,"Confirm"),"confirmation not kept across opens")
open("kb")
check(again.Instance.dead and #gui.Screen.children==0,"same action closes without duplicates")
local shell2=open("snail")
check(shell2.Box.Stat1.name.Text=="Health","Shell draft independently retained")
shell2.Instance:Destroy()
local shell3=open("snail")
check(not shell3.Instance.dead and #gui.Screen.children==1,"external close permits reopen")
shell3.Instance:Destroy()
local ant2=open("ant")
check(ant2.Box.Stat1.name.Text=="Pollen" and ant2.Box.Stat7~=nil,"Ant session draft and row count retained")
ant2.Instance:Destroy()
local total=#created
editor(gui,"cog")
check(#created==total and #gui.Screen.children==0,"unrelated amulet not opened")
print("Combat amulet manual UI checks:",checks)
