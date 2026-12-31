local function update(bucket, data, enabled, bounce, delay, clock, server, path)
	if data.Caught then
		bucket[data.Caught] = nil
		return nil
	end
	local id = data.Bounce or data.ID
	if not id then
		return nil
	end
	if not enabled then
		bucket[id] = nil
		return nil
	end
	local t = clock + ((data.StartTime or server) - server)
	local flight, icon, first
	local radius = (data.Size or path.BALL_DIAMETER) * 0.5
	local ground = data.GroundBounces or 0
	local walls = data.Walls
	local wallCount = data.WallBounces
	if data.Bounce then
		local old = bucket[id]
		if not old or not data.Pos or not data.Velocity or not data.Gravity then
			return nil
		end
		flight = path.MakeFrom(data.Pos, data.Velocity, data.Gravity, data.FloorY or old.FloorY, data.TopY or old.TopY)
		icon = old.Icon
		first = math.min(old.FirstBounce or t, t)
		radius = old.Radius
		walls = walls or old.Walls
		if wallCount == 0 then
			walls = nil
		end
	elseif data.Start and data.Goal and data.Icon then
		flight = path.Make(
			data.Start,
			data.Goal,
			data.FloorY or data.Start.Y - 3,
			data.TopY,
			data.PeakHeight,
			data.FlightTime
		)
		icon = data.Icon
	else
		return nil
	end
	local start = t
	local segments = {}
	for i = 1, 16 do
		local turn, age = path.NextTurn(flight, radius, walls, ground > 0)
		local finish = start + (if turn then age else flight.TimeEnd)
		local point = path.PositionAt(flight, if turn then age else flight.TimeFloor)
		table.insert(segments, { Until = finish, Pos = point })
		if not turn or age <= 0 then
			break
		end
		first = first or finish
		local pos, vel
		if turn == "Land" then
			local _, p, v = path.Rebound(flight, radius)
			pos, vel = p, v
			ground -= 1
		else
			pos, vel = path.Reflect(flight, age, walls, radius)
			if wallCount then
				wallCount -= 1
				if wallCount <= 0 then
					walls = nil
				end
			end
		end
		flight = path.MakeFrom(pos, vel, flight.Gravity, flight.FloorY, flight.TopY)
		start = finish
	end
	local ready = t
	if bounce then
		if first then
			ready = first + delay
		elseif data.MayBounce then
			ready = math.huge
		end
	end
	local expires = segments[#segments].Until
	local entry = {
		Icon = icon,
		Pos = segments[1].Pos,
		End = expires + 1,
		Expires = expires,
		Ready = ready,
		FirstBounce = first,
		Segments = segments,
		Radius = radius,
		Walls = data.Walls or walls,
		FloorY = flight.FloorY,
		TopY = flight.TopY,
	}
	bucket[id] = entry
	return id, entry
end
return update
