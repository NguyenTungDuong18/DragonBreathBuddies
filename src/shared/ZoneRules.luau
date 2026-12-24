--!strict
-- ZoneRules: ranh giới thế giới và các vùng còn khóa. Client dùng để đẩy nhẹ, server dùng để kiểm tra.
local ZoneRules = {}

export type Zone = { id: string, price: number, minX: number, maxX: number, minZ: number, maxZ: number }
export type Unlocked = (zoneId: string) -> boolean

-- Vùng khóa chứa điểm này, nil nếu được phép vào. margin > 0 mở rộng vùng ra ngoài.
function ZoneRules.lockedAt(x: number, z: number, zones: { Zone }, unlocked: Unlocked, margin: number): Zone?
	for _, zone in zones do
		if
			zone.price > 0
			and x > zone.minX - margin
			and x < zone.maxX + margin
			and z > zone.minZ - margin
			and z < zone.maxZ + margin
			and not unlocked(zone.id)
		then
			return zone
		end
	end
	return nil
end

-- Đi lùi dần về giữa thế giới cho tới khi ra khỏi vùng khóa
function ZoneRules.exitPoint(x: number, z: number, zones: { Zone }, unlocked: Unlocked): (number, number)
	for step = 1, 40 do
		local k = 1 - step * 0.025
		if not ZoneRules.lockedAt(x * k, z * k, zones, unlocked, 12) then
			return x * k, z * k
		end
	end
	return 0, 0
end

-- Vận tốc (vx, vz) sau khi bị tường mây và mép thế giới cản lại.
-- Càng gần tường thì phần vận tốc hướng vào tường càng nhỏ, nên cảm giác như chạm vào gối mềm.
function ZoneRules.steer(
	x: number,
	z: number,
	vx: number,
	vz: number,
	zones: { Zone },
	unlocked: Unlocked,
	radius: number
): (number, number, Zone?)
	local soft = 30
	local touched: Zone? = nil
	for _, zone in zones do
		if zone.price > 0 and not unlocked(zone.id) then
			-- Điểm gần nhất trên hộp, rồi hướng từ hộp tới người chơi
			local nearX, nearZ = math.clamp(x, zone.minX, zone.maxX), math.clamp(z, zone.minZ, zone.maxZ)
			local dx, dz = x - nearX, z - nearZ
			local distance = math.sqrt(dx * dx + dz * dz)
			if distance < 1e-3 then -- đã lọt vào trong: đẩy ra cạnh gần nhất
				local left, right, back, front = x - zone.minX, zone.maxX - x, z - zone.minZ, zone.maxZ - z
				local nearest = math.min(left, right, back, front)
				dx = if nearest == left then -1 elseif nearest == right then 1 else 0
				dz = if dx ~= 0 then 0 elseif nearest == back then -1 else 1
				distance = 1
				local out = vx * dx + vz * dz
				vx += dx * (25 - out)
				vz += dz * (25 - out)
				touched = zone
			elseif distance < soft then
				dx, dz = dx / distance, dz / distance
				local into = -(vx * dx + vz * dz)
				local allowed = 45 * math.max(0, distance - 6) / soft
				if into > allowed then
					vx += dx * (into - allowed)
					vz += dz * (into - allowed)
				end
				if distance < 20 then
					touched = zone
				end
			end
		end
	end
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
	return vx, vz, touched
end

return ZoneRules
