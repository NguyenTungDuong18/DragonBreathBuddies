--!strict
-- Rules: phần tính thuần của combat client (ngắm, đệm phím, nội suy quái, trần rung/khựng/chớp).
-- Không đụng service nào nên chạy được trong tests/clientcombat.luau.
local Rules = {}

Rules.AIM_RANGE = 60 -- tầm ngắm xa nhất (chiêu xa nhất của hợp đồng là 60)
Rules.ASSIST_BASE = 2.5 -- hút nhẹ: nới bán kính quái thêm chừng này (stud) ...
Rules.ASSIST_PER_STUD = 0.06 -- ... và thêm theo khoảng cách, vì xa thì khó ngắm hơn
Rules.STICKY = 0.65 -- khóa theo hướng nhìn: điểm của mục tiêu đang giữ nhân hệ số này
Rules.STICKY_STUD = 1.5 -- ngắm bằng tia: quái khác phải lệch tia ít hơn mục tiêu đang giữ chừng này (stud) mới được đổi
Rules.FRONT_COS = 0.26 -- cảm ứng, tay cầm: khóa quái trong nón khoảng 75 độ trước mặt
Rules.BUFFER = 0.2 -- đệm phím (giây)
Rules.INTERP_DELAY = 0.12 -- quái hiện trễ chừng này so với gói mới nhất để chuyển động mượt
Rules.SHAKE_MAX = 0.45 -- biên độ rung camera tối đa (stud)
Rules.SHAKE_TIME = 0.3 -- rung từ đầy tới hết không quá chừng này (giây)
Rules.HITSTOP = 0.05
Rules.HITSTOP_BUDGET = 0.3 -- tổng thời gian khựng trong 1 giây
Rules.HITSTOP_GAP = 0.15 -- hai lần khựng cách nhau ít nhất
Rules.FLASH_PER_SECOND = 3

export type Cand = { id: string, position: Vector3, radius: number }

-- Ngắm bằng tia (chuột, tâm màn hình). assist = false thì chỉ trúng khi tia chạm đúng quái.
function Rules.pickByRay(cands: { Cand }, origin: Vector3, dir: Vector3, range: number, assist: boolean, current: string?): string?
	local best: string? = nil
	local bestScore = math.huge
	for _, c in cands do
		local v = c.position - origin
		local t = v:Dot(dir)
		if t > 0 and t <= range then
			local perp = (v - dir * t).Magnitude
			local allow = c.radius + (if assist then Rules.ASSIST_BASE + Rules.ASSIST_PER_STUD * t else 0)
			if perp <= allow then
				local score = perp + t * 0.02
				if c.id == current then
					score -= Rules.STICKY_STUD
				end
				if score < bestScore then
					best, bestScore = c.id, score
				end
			end
		end
	end
	return best
end

-- Tự khóa quái gần nhất phía trước (điện thoại, tay cầm)
function Rules.pickFront(cands: { Cand }, origin: Vector3, look: Vector3, range: number, current: string?): string?
	local flatLook = Vector3.new(look.X, 0, look.Z)
	flatLook = if flatLook.Magnitude > 1e-3 then flatLook.Unit else Vector3.new(0, 0, -1)
	local best: string? = nil
	local bestScore = math.huge
	for _, c in cands do
		local v = Vector3.new(c.position.X - origin.X, 0, c.position.Z - origin.Z)
		local d = v.Magnitude
		if d <= range then
			local cos = if d > 1e-3 then v.Unit:Dot(flatLook) else 1
			if cos >= Rules.FRONT_COS then
				local score = d * (1 + (1 - cos))
				if c.id == current then
					score *= Rules.STICKY
				end
				if score < bestScore then
					best, bestScore = c.id, score
				end
			end
		end
	end
	return best
end

-- Mục tiêu của Hợp Hơi: con đang nhắm nếu trong tầm, không thì con gần nhất ở MỌI hướng (tính tới mép thân). nil = đừng tung.
export type Foe = { id: string, kind: string, alive: boolean, ground: Vector3, radius: number }
function Rules.fusionTarget(list: { Foe }, origin: Vector3, range: number, current: string?): string?
	local best: string? = nil
	local bestD = range
	for _, foe in list do
		if foe.alive and foe.kind ~= "ReTroi" then -- rễ đang trói người: phun hơi là đủ
			local dx, dz = foe.ground.X - origin.X, foe.ground.Z - origin.Z
			local d = math.sqrt(dx * dx + dz * dz) - foe.radius
			if d <= range and foe.id == current then
				return current
			elseif d <= bestD then
				best, bestD = foe.id, d
			end
		end
	end
	return best
end

-- Đẩy nhẹ người ra khỏi tâm thân boss để không đứng lọt giữa sáu chân. Trả về quãng dời (x, z) của khung này;
-- mép thì gần 0, giữa tâm thì mạnh gần bằng tốc độ đi bộ nên vẫn chen ngang qua được.
function Rules.pushOut(x: number, z: number, cx: number, cz: number, radius: number, dt: number): (number, number)
	local dx, dz = x - cx, z - cz
	local d = math.sqrt(dx * dx + dz * dz)
	if d >= radius then
		return 0, 0
	elseif d < 1e-3 then
		dx, dz, d = 0, 1, 1
	end
	local step = math.min(radius - d, 14 * dt * math.min(1, (radius - d) / 3))
	return dx / d * step, dz / d * step
end

-- Con gần nhất ở mọi hướng (vừa lướt qua lưng quái thì vẫn đánh tiếp được nó)
function Rules.pickClosest(cands: { Cand }, origin: Vector3, range: number): string?
	local best: string?, bestDistance = nil, range
	for _, c in cands do
		local d = (Vector3.new(c.position.X, origin.Y, c.position.Z) - origin).Magnitude
		if d <= bestDistance then
			best, bestDistance = c.id, d
		end
	end
	return best
end

-- Đệm phím: bấm chiêu khi còn chút hồi thì giữ lại, tới lúc sẵn sàng thì ra ngay
function Rules.bufferPress(pending: { [string]: number }, action: string, now: number)
	pending[action] = now + Rules.BUFFER
end

-- true = bắn ngay bây giờ
function Rules.bufferStep(pending: { [string]: number }, action: string, now: number, ready: boolean): boolean
	local deadline = pending[action]
	if not deadline then
		return false
	end
	if now > deadline then
		pending[action] = nil
		return false
	end
	if ready then
		pending[action] = nil
		return true
	end
	return false
end

-- Nội suy quái: samples xếp theo thời gian tăng dần
export type Sample = { t: number, x: number, y: number, z: number, yaw: number }

function Rules.pushSample(samples: { Sample }, s: Sample)
	local last = samples[#samples]
	if last and s.t <= last.t then
		return
	end
	table.insert(samples, s)
	if #samples > 6 then
		table.remove(samples, 1)
	end
end

local function lerpYaw(a: number, b: number, u: number): number
	local d = (b - a + math.pi) % (2 * math.pi) - math.pi
	return a + d * u
end

-- Trả về x, y, z, yaw tại thời điểm t (cần ít nhất một mẫu). Trước mẫu đầu thì giữ mẫu đầu, sau mẫu cuối thì giữ mẫu cuối.
function Rules.sample(samples: { Sample }, t: number): (number, number, number, number)
	local n = #samples
	if n == 0 then
		return 0, 0, 0, 0 -- người gọi phải kiểm tra có mẫu trước
	end
	local first, last = samples[1], samples[n]
	if t <= first.t then
		return first.x, first.y, first.z, first.yaw
	end
	if t >= last.t then
		return last.x, last.y, last.z, last.yaw
	end
	for i = 2, n do
		local b = samples[i]
		if t <= b.t then
			local a = samples[i - 1]
			local u = (t - a.t) / (b.t - a.t)
			return a.x + (b.x - a.x) * u, a.y + (b.y - a.y) * u, a.z + (b.z - a.z) * u, lerpYaw(a.yaw, b.yaw, u)
		end
	end
	return last.x, last.y, last.z, last.yaw
end

-- Nghiêng theo dốc: h = độ cao tại chỗ, hx = cách `step` stud theo phải, hz = cách `step` stud về phía trước. Trả về (pitch, roll) radian, có chặn.
function Rules.slopeTilt(h: number, hx: number, hz: number, step: number): (number, number)
	local pitch = math.clamp(math.atan2(hz - h, step), -0.5, 0.5)
	local roll = math.clamp(-math.atan2(hx - h, step), -0.5, 0.5)
	return pitch, roll
end

-- Rung camera. trauma 0..1, giảm tuyến tính về 0 trong SHAKE_TIME giây
function Rules.shakeAdd(trauma: number, amount: number): number
	return math.min(1, trauma + amount)
end

function Rules.shakeDecay(trauma: number, dt: number): number
	return math.max(0, trauma - dt / Rules.SHAKE_TIME)
end

function Rules.shakeAmplitude(trauma: number): number
	return Rules.SHAKE_MAX * trauma * trauma
end

-- Khựng: trả về số giây được khựng (0 nếu chưa được). state = { last, windowStart, spent }
export type HitstopState = { last: number, windowStart: number, spent: number }

function Rules.hitstop(state: HitstopState, now: number, want: number): number
	if now - state.windowStart >= 1 then
		state.windowStart, state.spent = now, 0
	end
	if now - state.last < Rules.HITSTOP_GAP then
		return 0
	end
	local seconds = math.min(want, Rules.HITSTOP, Rules.HITSTOP_BUDGET - state.spent)
	if seconds <= 0 then
		return 0
	end
	state.last = now
	state.spent += seconds
	return seconds
end

-- Trần số lần trong một cửa sổ 1 giây (chớp quái, nhịp viền đỏ). Còn chỗ thì ghi lại và trả true.
function Rules.rateAllowed(history: { number }, now: number, maxCount: number): boolean
	local i = 1
	while i <= #history do
		if now - history[i] >= 1 then
			table.remove(history, i)
		else
			i += 1
		end
	end
	if #history >= maxCount then
		return false
	end
	table.insert(history, now)
	return true
end

-- Số sát thương gộp nhịp: cùng quái, cùng loại, trong `window` giây KỂ TỪ LẦN ĐẦU thì cộng dồn (không kéo dài mãi khi phun liên tục)
export type Number = { amount: number, at: number, strong: boolean, kind: string }

function Rules.mergeNumber(old: Number?, now: number, amount: number, strong: boolean, kind: string, window: number): (Number, boolean)
	if old and old.kind == kind and now - old.at <= window then
		return { amount = old.amount + amount, at = old.at, strong = old.strong or strong, kind = kind }, true
	end
	return { amount = amount, at = now, strong = strong, kind = kind }, false
end

-- Một điểm có nằm trong vùng đòn của quái không (cùng hình học với vệt đỏ, bán kính người 1 stud)
function Rules.inShape(act: { shape: string, origin: Vector3, yaw: number, range: number, radius: number, angle: number }, p: Vector3): boolean
	local vx, vz = p.X - act.origin.X, p.Z - act.origin.Z
	local d = math.sqrt(vx * vx + vz * vz)
	local fx, fz = -math.sin(act.yaw), -math.cos(act.yaw)
	if act.shape == "Circle" then
		return d <= math.max(act.radius, 0) + 1
	elseif act.shape == "Cone" then
		return d <= act.range + 1 and (d < 1 or (vx * fx + vz * fz) / d >= math.cos(math.rad(act.angle / 2)))
	elseif act.shape == "Line" then
		local along = vx * fx + vz * fz
		return along >= -1 and along <= act.range + 1 and math.abs(vx * fz - vz * fx) <= act.radius / 2 + 1
	end
	return d <= act.range + 1 -- Ring: vòng lan qua hết vùng
end

-- Đoán trúng của một chiêu: quái nào trúng và sau bao nhiêu giây, để chớp, khựng, tiếng nổ đúng lúc hình chạm quái.
-- data là một dòng của Balance/Skills. Server vẫn quyết định sát thương; đoán sai chỉ thừa một nhịp giật.
export type SkillHit = { id: string, delay: number }

function Rules.skillHits(data: any, origin: Vector3, point: Vector3, cands: { Cand }, targetId: string?): { SkillHit }
	local list: { SkillHit } = {}
	local windup = data.windup or 0
	local flat = Vector3.new(point.X - origin.X, 0, point.Z - origin.Z)
	local reach = math.min(flat.Magnitude, data.range)
	local dir = if flat.Magnitude > 0.05 then flat.Unit else Vector3.new(0, 0, -1)
	local limit = data.maxTargets or 1
	local center, radius, delay = nil :: Vector3?, 0, 0
	if data.kind == "Ball" then
		center, radius, delay = origin + dir * reach, data.radius, windup + reach / data.speed
	elseif data.kind == "Vortex" then
		center, radius, delay = origin + dir * reach, data.radius, 0.1
	elseif data.kind == "Burst" then
		center, radius, delay = origin, data.radius, data.delay
	elseif data.kind == "Step" then
		center, radius, delay = origin + dir * reach, data.radius, data.delay
	end
	for _, c in cands do
		local v = Vector3.new(c.position.X - origin.X, 0, c.position.Z - origin.Z)
		if center then
			local d = Vector3.new(c.position.X - center.X, 0, c.position.Z - center.Z).Magnitude
			if d <= radius + c.radius then
				table.insert(list, { id = c.id, delay = delay })
			end
		elseif data.kind == "Beam" then
			local along = v:Dot(dir)
			if along >= 0 and along <= data.range + c.radius and (v - dir * along).Magnitude <= data.width / 2 + c.radius then
				table.insert(list, { id = c.id, delay = windup + along / data.speed })
			end
		elseif c.id == targetId then
			table.insert(list, { id = c.id, delay = windup }) -- Chain: chỉ đoán con đầu, các bước nhảy chờ server
		end
	end
	table.sort(list, function(a: SkillHit, b: SkillHit)
		return a.delay < b.delay
	end)
	while #list > limit do
		table.remove(list)
	end
	local first = #list
	for pass = 1, (data.count or 1) - 1 do -- Phong Đao: ba nhát nối nhau
		for i = 1, first do
			table.insert(list, { id = list[i].id, delay = list[i].delay + pass * data.gap })
		end
	end
	return list
end

-- Cột cho số mới của một con quái: cột trống gần giữa nhất, để các số không đè nhau. used = các cột đang có số.
function Rules.numberLane(used: { [number]: boolean }): number
	for _, lane in { 0, 1, -1, 2, -2, 3, -3 } do
		if not used[lane] then
			return lane
		end
	end
	return 0
end

-- Tách hình quái cho khỏi dính nhau, dính người. Trả về độ lệch XZ cần thêm cho con ở (x, z); tổng lệch không quá `most`
-- để thân quái không rời khỏi vùng trúng thật của server.
export type Blob = { x: number, z: number, radius: number, id: string }

function Rules.separate(me: Blob, others: { Blob }, most: number): (number, number)
	local px, pz = 0, 0
	for _, other in others do
		if other.id ~= me.id then
			local dx, dz = me.x - other.x, me.z - other.z
			local d = math.sqrt(dx * dx + dz * dz)
			local want = me.radius + other.radius
			if d < want then
				if d < 0.05 then -- trùng khít: tách theo hướng riêng của từng con, không rung qua lại
					local a = #me.id * 1.7 + (string.byte(me.id, -1) or 0) * 2.4
					dx, dz, d = math.cos(a), math.sin(a), 1
				end
				-- người, rồng đứng yên (id rỗng) thì quái nhường hết; hai quái thì mỗi con nhường một nửa
				local give = (want - d) * (if other.id == "" then 1 else 0.5) / d
				px += dx * give
				pz += dz * give
			end
		end
	end
	local length = math.sqrt(px * px + pz * pz)
	if length > most then
		px, pz = px / length * most, pz / length * most
	end
	return px, pz
end

-- Cỡ chữ số sát thương theo độ nặng
function Rules.numberSize(strong: boolean, kind: string, amount: number): number
	local size = if kind == "Burn" then 22 elseif kind == "Breath" then 32 else 48
	if strong then
		size += 10
	end
	return size + math.min(8, math.floor(math.log(math.max(amount, 1), 10) * 3))
end

-- Viền đỏ: độ đậm theo máu (chỉ khi dưới 25%), nhịp thở chậm dưới 1 lần mỗi giây
function Rules.lowHealthAlpha(ratio: number, clock: number, calm: boolean): number
	if ratio >= 0.25 or ratio <= 0 then
		return 0
	end
	local base = 0.22 + (0.25 - ratio) * 0.8
	if calm then
		return base
	end
	return base * (0.75 + 0.25 * math.sin(clock * 5)) -- chu kỳ khoảng 1,25 giây
end

return Rules
