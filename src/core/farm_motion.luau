-- One bounded motion gate for replaceable ordinary field goals; other tasks
-- keep their existing timing. No extra task/thread or input controller.
local Motion = { SwitchInterval = 0.30 }
local paused = require("@s/features/manual_pause")
local routine = { set_field=true, follow=true, field_boost=true, field_winds=true, guiding=true, planter_field=true }
local ordinary = { token=true, leaves=true, flower=true, clouds=true, fuzz_bombs=true, bubbles=true, flames=true, xflame=true }
local owner, field, lastGoal, lastBucket, lastID, lastKind, switchedAt, stopped
local wakeOwner, wakeField, wakeAt
local function clear()
	owner, field, lastGoal, lastBucket, lastID, lastKind, switchedAt, stopped = nil,nil,nil,nil,nil,nil,nil,nil
end
local function routineOwner(state)
	return state.Task1 and routine[state.Task1.Name] == true
end
function Motion.routine(state, config, context, allowXFlame)
	return state.Active and config.autofarm and not config.stop_everything and state.Humanoid and state.Humanoid.Health > 0
		and routineOwner(state) and context.FarmSource == state.Task1.Name and not paused()
		and not context.Cancelled and not context.Cancelled2 and not context.NoField and not context.NoFarm
		and not context.Avoid and not context.BossGuard and (allowXFlame or not context.XFlame) and not context.Precise
		and not context.ComboField and not context.Gumdrops and not context.ActiveQuest and not context.RbcAdaptive
		and not context.RbcConvert and not context.LootOnly and not context.LootTreats and not context.Passive
		and not context.SkipConvert and not context.FieldRetry and not context.IgnorePrio and not context.IgnoreTokenLink
		and not context.IgnorePrioBuff
end
function Motion.allow(state, config, context, goal, bucket, id, collect, now)
	local kind = state.Task2 and state.Task2.Name
	-- X-Flame's exact Precise or buff target is urgent, not a cluster goal.
	if not Motion.routine(state,config,context,(kind=="flames" or kind=="xflame") and bucket==nil) or not ordinary[kind] or collect or (kind=="xflame" and bucket~=nil) then
		clear(); return true,0,false
	end
	if owner~=state.Humanoid or field~=state.FieldName then
		clear(); owner,field=state.Humanoid,state.FieldName
	end
	local same=false
	if lastGoal and kind==lastKind then
		if bucket~=nil and id~=nil then same=bucket==lastBucket and id==lastID
		elseif lastBucket==nil then
			local dx,dz=goal.X-lastGoal.X,goal.Z-lastGoal.Z
			same=dx*dx+dz*dz<=1
		end
	end
	if same then stopped=false;return true,0,false end
	local remaining=if switchedAt then Motion.SwitchInterval-(now-switchedAt) else 0
	if remaining>0 then
		local stop=not stopped;stopped=true
		return false,remaining,stop
	end
	lastGoal,lastBucket,lastID,lastKind,switchedAt,stopped=goal,bucket,id,kind,now,false
	return true,0,false
end
-- Coalesce routine environmental wakeups across different effects. A real
-- passive activation, urgent/safety event, or non-farming job follows old rules.
function Motion.canWake(state, config, manager, context, name, actualField, now)
	if not routineOwner(state) then return true end
	if not Motion.routine(state,config,context) or actualField~=state.FieldName or not actualField then return false end
	local current=state.Task2
	local priority=manager.Priorities[name]
	if not current or not ordinary[current.Name] or not priority or priority >= (context.Priority or current.Priority) then return false end
	if wakeOwner~=state.Humanoid or wakeField~=actualField then
		wakeOwner,wakeField,wakeAt=state.Humanoid,actualField,nil
	end
	if wakeAt and now-wakeAt<Motion.SwitchInterval then return false end
	wakeAt=now;return true
end
-- Only wake a real fire-farming job; facing fire alone and an inactive
-- Scorching option do not repeatedly interrupt lower-priority movement.
function Motion.flameJob(config, serverTime, getBuffInfo)
	if config.scorching then
		local _, score=getBuffInfo("Scorching Star Aura")
		local cap=config.scorching_score or 0
		if score and (cap==0 or score<=cap) then return "xflame" end
	end
	if config.flames then
		local started=getBuffInfo("Flame Heat")
		if started and serverTime-started>4 then return "flames" end
	end
	return nil
end
function Motion.bubbleEnabled(config, getBuffInfo)
	return config.bubbles or (config.pop_star and (getBuffInfo("Pop Star Aura") or getBuffInfo("Tidal Surge")))
end
return Motion