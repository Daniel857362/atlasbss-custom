-- A bounded local queue for confirmed personal kill events. Windy's field-change
-- loot keeps its existing tracker, but both use the same global collector.
local Control = require("@s/features/windy_control")
local Core = require("@s/features/mob_timer_core")
local Tokens = require("@s/utils/constants/priority/tokens")
local M = { queue = {}, namedLoot = {} }
for _, list in {Tokens.Loot, Tokens.Treats} do
	for _, token in list do M.namedLoot[token.Name] = true end
end
local seen, recent = {}, {}
local function flatDistance(a,b)
	local dx,dz=a.X-b.X,a.Z-b.Z
	return math.sqrt(dx*dx+dz*dz)
end
local function validField(field, fields)
	return type(field)=="string" and fields[field]~=nil
end
local function chooseField(data, state, items, find)
	local known = type(data.Spawner)=="string" and Core.Spawners[data.Spawner]
	if known and validField(known.field, items.Field) then return known.field, nil end
	local mob = data.MonsterType
	local field = if mob:find("Coconut Crab",1,true) then "Coconut Field"
		elseif mob:find("Stump Snail",1,true) then "Stump Field"
		elseif mob:find("Mondo Chick",1,true) then "Mountain Top Field"
		elseif mob:find("Vicious Bee",1,true) and items.Vicious then items.Vicious.Field else nil
	if validField(field, items.Field) then return field, nil end
	-- No reliable spawner location: limit to the player's observed local area.
	local root = state.Root
	if not root then return nil end
	local actual = find(root.Position) or "None"
	if validField(actual,items.Field) then return actual,root.Position end
	return nil
end
function M.Current(now)
	while M.queue[1] and M.queue[1].deadline<=now do table.remove(M.queue,1) end
	return M.queue[1]
end
function M.Remove(session)
	local i=table.find(M.queue,session)
	if i then table.remove(M.queue,i) end
end
function M.Reset()
	table.clear(M.queue);table.clear(seen);table.clear(recent)
end
function M.Observe(data, state, items, settings, find, now, serverNow)
	if type(data)~="table" or data.Action~="Kill" or type(data.MonsterType)~="string" or data.MonsterType=="" then return false end
	if data.Amount~=nil and (type(data.Amount)~="number" or data.Amount~=data.Amount or data.Amount<1 or data.Amount>100) then return false end
	-- The existing Windy listener opens the observed fight's old field. Avoid
	-- manufacturing a second session regardless of listener delivery order.
	local isWindy=data.MonsterType=="Windy Bee" or data.MonsterType=="Wild Windy Bee"
	if isWindy and settings.windy and (Control.loot or (Control.last and now-Control.last.at<15)) then return false end
	local field,origin=chooseField(data,state,items,find)
	if not field then return false end
	local key=tostring(data.Spawner or data.MonsterType)..":"..field
	local timestamp=data.KillTime
	if timestamp~=nil then
		if not Core.ValidKill(timestamp,serverNow) or serverNow-timestamp>15 or (seen[key] and timestamp<=seen[key]) then return false end
		seen[key]=timestamp
	else
		if recent[key] and now-recent[key]<0.75 then return false end
		recent[key]=now
	end
	M.Current(now)
	-- Merge nearby simultaneous kills without extending a session indefinitely.
	for _,session in M.queue do
		if session.field==field and now<session.admitUntil and ((not session.origin and not origin) or (session.origin and origin and flatDistance(session.origin,origin)<=15)) then
			session.admitUntil=math.min(session.start+6,math.max(session.admitUntil,now+3))
			Control.Capture(session,items.Field,items.TokensIdMap,now)
			return true
		end
	end
	if #M.queue>=8 then return false end
	local session=Control.NewLoot(field,now,data.MonsterType,origin,if origin then 35 else nil)
	session.namedLoot=M.namedLoot
	session.deadline = now + (if field=="None" then 15 else 25)
	Control.Capture(session,items.Field,items.TokensIdMap,now)
	table.insert(M.queue,session)
	return true
end
return M