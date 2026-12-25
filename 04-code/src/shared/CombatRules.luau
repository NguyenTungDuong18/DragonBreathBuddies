--!strict
-- CombatRules: sát thương, chênh cấp, khắc hệ, ngưỡng thưởng, hình học trúng đòn. Thuần logic, server và client dùng chung.
-- Hình học tính trên mặt phẳng XZ (độ cao do nơi gọi kiểm). yaw 0 nhìn về -Z như Roblox.
local CombatRules = {}

export type Rules = {
	LevelDealt: number,
	LevelTaken: number,
	ElementAdvantage: number,
	XpFloor: number,
	XpStep: number,
	Beats: { [string]: string },
}
export type BreathRules = { Tick: number, Burst: number, Rest: number, MinRest: number }
export type Gap = { angle: number, width: number }
export type Contrib = { by: { [number]: number } }

-- Chênh cấp: quái cao hơn d cấp thì mình gây x0.92^d và nhận x1.08^d; quái thấp hơn thì nhận ít đi (tối đa còn 30%)
function CombatRules.levelDealt(mobLevel: number, playerLevel: number, rules: Rules): number
	local d = mobLevel - playerLevel
	return if d > 0 then math.max(0.1, rules.LevelDealt ^ d) else 1
end

function CombatRules.levelTaken(mobLevel: number, playerLevel: number, rules: Rules): number
	local d = mobLevel - playerLevel
	return if d > 0 then math.min(4, rules.LevelTaken ^ d) else math.max(0.3, rules.LevelDealt ^ -d)
end

-- Đánh quái thấp hơn mình 10 cấp chỉ còn 30% kinh nghiệm
function CombatRules.xpFactor(mobLevel: number, playerLevel: number, rules: Rules): number
	return math.clamp(1 - rules.XpStep * math.max(0, playerLevel - mobLevel), rules.XpFloor, 1)
end

-- Lửa hơn Gió, Gió hơn Sét, Sét hơn Băng, Băng hơn Lửa. Hệ thua nhận 1/1.25
function CombatRules.elementFactor(attacker: string?, defender: string?, rules: Rules): number
	if not attacker or not defender then
		return 1
	elseif rules.Beats[attacker] == defender then
		return rules.ElementAdvantage
	elseif rules.Beats[defender] == attacker then
		return 1 / rules.ElementAdvantage
	end
	return 1
end

-- Số của quái ở cấp bất kỳ: bảng ghi số cấp 1, mỗi cấp nhân growth
function CombatRules.atLevel(base: number, level: number, growth: number): number
	return base * growth ^ (level - 1)
end

-- Sát thương một lần trúng: sức x hệ số x chênh cấp x khắc hệ
function CombatRules.damage(power: number, coef: number, level: number, mobLevel: number, attacker: string?, defender: string?, rules: Rules): number
	return power * coef * CombatRules.levelDealt(mobLevel, level, rules) * CombatRules.elementFactor(attacker, defender, rules)
end

-- Lúc được phun lại. Tính theo số nhịp đã ra chứ không theo giây giữ nút, nên bấm nhả liên tục không được lợi.
function CombatRules.breathReadyAt(startedAt: number, stoppedAt: number, ticks: number, b: BreathRules): number
	local used = math.min(ticks * b.Tick, b.Burst)
	return math.max(stoppedAt, startedAt + used) + math.max(b.MinRest, b.Rest * used / b.Burst)
end

-- Đóng góp tính theo máu thật bị trừ (nơi gọi đã cắt phần đánh thừa). Máu hồi lại thì trừ tương ứng.
function CombatRules.newContrib(): Contrib
	return { by = {} }
end

function CombatRules.credit(c: Contrib, userId: number, amount: number)
	if amount > 0 then
		c.by[userId] = (c.by[userId] or 0) + amount
	end
end

function CombatRules.heal(c: Contrib, amount: number)
	local total = 0
	for _, v in c.by do
		total += v
	end
	if total <= 0 or amount <= 0 then
		return
	end
	local keep = math.max(0, total - amount) / total
	for userId, v in c.by do
		c.by[userId] = v * keep
	end
end

-- Người đủ ngưỡng, nhiều nhất trước, tối đa maxPeople. Đủ ngưỡng thì nhận TRỌN thưởng.
function CombatRules.qualified(c: Contrib, hpMax: number, threshold: number, maxPeople: number): { number }
	local list: { number } = {}
	for userId, v in c.by do
		if v >= threshold * hpMax - 1e-6 then
			table.insert(list, userId)
		end
	end
	table.sort(list, function(a, b)
		return c.by[a] > c.by[b] or (c.by[a] == c.by[b] and a < b)
	end)
	while #list > maxPeople do
		table.remove(list)
	end
	return list
end

-- Hướng ngắm từ client: loại số hỏng (NaN, vô cực), quá xa, hoặc trùng gốc. Trả về hướng đơn vị hoặc nil.
function CombatRules.aimDirection(ox: number, oy: number, oz: number, ax: number, ay: number, az: number, maxDistance: number): (number?, number?, number?)
	for _, v in { ox, oy, oz, ax, ay, az } do
		if type(v) ~= "number" or v ~= v or math.abs(v) > 1e7 then
			return nil, nil, nil
		end
	end
	local dx, dy, dz = ax - ox, ay - oy, az - oz
	local length = math.sqrt(dx * dx + dy * dy + dz * dz)
	if length < 0.05 or length > maxDistance then
		return nil, nil, nil
	end
	return dx / length, dy / length, dz / length
end

function CombatRules.dirOfYaw(yaw: number): (number, number)
	return -math.sin(yaw), -math.cos(yaw)
end

function CombatRules.yawOf(dx: number, dz: number): number
	return math.atan2(-dx, -dz)
end

-- Tròn: tâm c, bán kính r. pr là bán kính mục tiêu.
function CombatRules.circleHit(cx: number, cz: number, r: number, px: number, pz: number, pr: number): boolean
	local dx, dz = px - cx, pz - cz
	return dx * dx + dz * dz <= (r + pr) * (r + pr)
end

-- Nón: góc mở halfAngle (độ) mỗi bên. (dx, dz) là hướng đơn vị.
function CombatRules.coneHit(ox: number, oz: number, dx: number, dz: number, range: number, halfAngle: number, px: number, pz: number, pr: number): boolean
	local vx, vz = px - ox, pz - oz
	local d = math.sqrt(vx * vx + vz * vz)
	if d > range + pr then
		return false
	elseif d <= pr then
		return true
	end
	local cos = math.clamp((vx * dx + vz * dz) / d, -1, 1)
	local widen = math.deg(math.asin(math.min(1, pr / d))) -- mục tiêu to thì nón rộng thêm
	return math.deg(math.acos(cos)) <= halfAngle + widen
end

-- Vạch: từ gốc đi length theo hướng, rộng width.
function CombatRules.lineHit(ox: number, oz: number, dx: number, dz: number, length: number, width: number, px: number, pz: number, pr: number): boolean
	local vx, vz = px - ox, pz - oz
	local along = vx * dx + vz * dz
	local side = math.abs(vx * dz - vz * dx)
	return along >= -pr and along <= length + pr and side <= width / 2 + pr
end

-- Vòng có khe: phần vòng giữa bán kính outer - thickness và outer; gaps là các khe (độ, so với hướng yaw) không trúng.
function CombatRules.ringHit(cx: number, cz: number, yaw: number, outer: number, thickness: number, gaps: { Gap }?, px: number, pz: number, pr: number): boolean
	local vx, vz = px - cx, pz - cz
	local d = math.sqrt(vx * vx + vz * vz)
	if d - pr > outer or d + pr < outer - thickness then
		return false
	end
	if gaps then
		local fx, fz = CombatRules.dirOfYaw(yaw)
		local angle = math.deg(math.atan2(fx * vz - fz * vx, fx * vx + fz * vz))
		for _, gap in gaps do
			local diff = math.abs((angle - gap.angle + 180) % 360 - 180)
			if diff <= gap.width / 2 then
				return false
			end
		end
	end
	return true
end

return CombatRules
