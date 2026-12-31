-- A bulk reset clears checked choices, including search-hidden entries.
-- Inverse/Allowed Fields lists represent unchecked items in a blacklist.
local M={}
local all={
 guidingfieldsbl=true,follow_fields_bl=true,badges_bl=true,sprouts_fields_bl=true,sprouts_rarity_bl=true,
 puffs_fields_bl=true,puffs_priority_fields=true,roboparty_mobs_bl=true,quest_claim=true,
 planters_nectar_fields_bl=true,gummy_beacon_fields_bl=true,boosters_fields_bl=true,winds_fields_bl=true,
 hide_particles_bl=true,duped_tokens_wl=true,priority_tokens=true,
}
local confirmAll={boosters_allowed=true,quest_allowed_planters=true,planters_nectar_allowed_planters=true,
 planters_rewards_swirled_p=true,planters_rewards_caustic_p=true}
-- Used only for deciding whether restoring a previous selection requires confirmation.
function M.policy(id)
 if all[id] or string.sub(id,1,15)=="memorymatch_bl_" then return "all" end
 if confirmAll[id] then return "confirm_all" end
 return "none"
end
function M.copy(value)
 local result={}
 if type(value)=="table" then for key,selected in value do if type(key)=="string" and selected==true then result[key]=true end end end
 return result
end
function M.equal(a,b)
 a,b=M.copy(a),M.copy(b)
 for k in a do if not b[k] then return false end end
 for k in b do if not a[k] then return false end end
 return true
end
function M.reset(_id,choices,blacklist,current)
 if not blacklist then return {} end
 -- Preserve existing exclusions which aren't in the currently available list.
 local result=M.copy(current)
 for _,name in choices do if type(name)=="string" then result[name]=true end end
 return result
end
function M.newHistory()
 local previous
 return {
  Record=function(current,nextValue) if M.equal(current,nextValue) then return false end;previous=M.copy(current);return true end,
  Peek=function()return if previous then M.copy(previous) else nil end,
  Undo=function()local v=previous;previous=nil;return if v then M.copy(v) else nil end,
  Clear=function()previous=nil end,
 }
end
return M
