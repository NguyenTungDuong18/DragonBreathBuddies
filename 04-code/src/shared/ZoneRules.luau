--!strict
-- ZoneRules: mép thế giới. Client dùng để đẩy nhẹ người đang bay về phía trong.
local ZoneRules = {}

-- Vận tốc (vx, vz) sau khi bị mép thế giới cản lại.
-- Càng gần mép thì phần vận tốc hướng ra ngoài càng nhỏ, nên cảm giác như chạm vào gối mềm.
function ZoneRules.steer(x: number, z: number, vx: number, vz: number, radius: number): (number, number)
	local soft = 30
	local r = math.sqrt(x * x + z * z)
	if r > radius - soft then
		local dx, dz = x / r, z / r
		local out = vx * dx + vz * dz
		local allowed = 45 * (radius - r) / soft -- âm khi đã ra ngoài: bị kéo ngược vào
		if out > allowed then
			vx -= dx * (out - allowed)
			vz -= dz * (out - allowed)
		end
	end
	return vx, vz
end

return ZoneRules
