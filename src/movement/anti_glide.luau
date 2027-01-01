-- Dampen only residual ground motion. Never accelerate toward the target.
return function(h, root, dt)
	if
		not h
		or not root
		or not root.Parent
		or root.Anchored
		or h.Health <= 0
		or h.WalkSpeed < 24
		or h.Jump
		or h.Sit
		or h.PlatformStand
		or h.FloorMaterial == Enum.Material.Air
		or h:GetState() ~= Enum.HumanoidStateType.Running
	then
		return
	end
	local v = root.AssemblyLinearVelocity
	local speed2 = v.X * v.X + v.Z * v.Z
	if speed2 < 0.01 or speed2 > (h.WalkSpeed * 1.35) ^ 2 or math.abs(v.Y) > 6 then
		return
	end
	local dir = h.MoveDirection
	local forward = math.max(0, v.X * dir.X + v.Z * dir.Z)
	local dx, dz = v.X - forward * dir.X, v.Z - forward * dir.Z
	if dx * dx + dz * dz < 0.01 then
		return
	end
	local damping = 1 - math.exp(-45 * dt)
	root.AssemblyLinearVelocity = Vector3.new(v.X - dx * damping, v.Y, v.Z - dz * damping)
end
