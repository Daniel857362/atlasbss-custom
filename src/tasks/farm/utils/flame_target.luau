-- Keep a good, still-live flame cluster rather than chasing each changing grid
-- centroid. Scope cached positions to one humanoid and field; never hold an
-- invalid/unsafe target. Preserve the existing count/distance objective.
local Target = { Hold = 0.60, Range = 15 }
local RANGE_SQ = Target.Range*Target.Range
local owner, field, anchor, anchorCount, holdUntil
local function clear() owner,field,anchor,anchorCount,holdUntil=nil,nil,nil,nil,nil end
local function coverage(allowed,x,z)
	local count,dist=0,0
	for pos in allowed do
		local dx,dz=pos.X-x,pos.Z-z
		local d=dx*dx+dz*dz
		if d<=RANGE_SQ then count+=1;dist+=d end
	end
	return count,dist
end
function Target.pick(state, context, allowed, smooth, now, checkRange, hit)
	local root, fieldPos, size=state.Root.Position,state.FieldPosition,state.FieldSize
	if not next(allowed) then clear();return nil end
	if not smooth then clear() elseif owner~=state.Humanoid or field~=state.FieldName then
		clear();owner,field=state.Humanoid,state.FieldName
	end
	local hx,hz=size.X*0.5,size.Z*0.5
	local function safe(pos)
		return math.abs(pos.X-fieldPos.X)<=hx and math.abs(pos.Z-fieldPos.Z)<=hz
			and (not smooth or checkRange(pos,context.Origin,context.Range))
			and not (context.Avoid and hit(context.Avoid,root,Vector3.new(pos.X,root.Y,pos.Z)))
	end
	local currentCount=coverage(allowed,root.X,root.Z)
	if smooth and anchor and holdUntil and now<holdUntil and safe(anchor) then
		local count=coverage(allowed,anchor.X,anchor.Z)
		if count>0 and count>=math.max(1,anchorCount-1) then
			-- Already within equivalent coverage: no physical target change.
			if safe(root) and currentCount>=count then return nil end
			return anchor
		end
	end
	local best,bestCount,bestDist,bestTravel=nil,0,nil,nil
	for x=fieldPos.X-hx,fieldPos.X+hx,3 do
		for z=fieldPos.Z-hz,fieldPos.Z+hz,3 do
			local count,dist=coverage(allowed,x,z)
			local dx,dz=x-root.X,z-root.Z
			local travel=dx*dx+dz*dz
			if count>0 and (count>bestCount or count==bestCount and (not bestDist or dist<bestDist or (dist==bestDist and smooth and travel<bestTravel))) then
				local pos=Vector3.new(x,0,z)
				if safe(pos) then best,bestCount,bestDist,bestTravel=pos,count,dist,travel end
			end
		end
	end
	if not best then clear();return nil end
	if not smooth then return best end
	-- If the previous safe cluster covers almost as much, keep it; re-evaluate
	-- after Hold instead of moving a few studs on every particle spawn.
	if anchor and safe(anchor) then
		local previousCount=coverage(allowed,anchor.X,anchor.Z)
		if previousCount>0 and previousCount>=bestCount-1 then best,bestCount=anchor,previousCount end
	end
	anchor,anchorCount,holdUntil=best,bestCount,now+Target.Hold
	if safe(root) and currentCount>=bestCount then return nil end
	return best
end
function Target.liveCoverage(bucket, goal, field, now, fieldOf, context, checkRange)
	for pos,data in bucket do
		if data.End>now and checkRange(pos,context.Origin,context.Range) then
			local dx,dz=pos.X-goal.X,pos.Z-goal.Z
			if dx*dx+dz*dz<=RANGE_SQ and fieldOf(pos,data,bucket,pos)==field then return true end
		end
	end
	return false
end
return Target