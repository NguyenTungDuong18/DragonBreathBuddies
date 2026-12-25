--!strict
-- Breath: hơi thở của rồng, dựng từ hạt và dải sáng mềm: mồi (hít vào, sáng miệng), phun, chạm, hết hơi (khói miệng).
--   Breath.start(element, getMouth, getTarget, quality, reduced, getScale?) -> { Stop }
-- Hạt mang vận tốc lúc rời miệng nên quay đầu là luồng uốn theo như vòi nước. Miệng đang bay thì hạt mang theo cả vận tốc của miệng.
-- getScale: độ to của luồng, 1 là thường (Cộng Hưởng 1,7), đổi giữa chừng được.
-- Stop() ngừng phun; hạt đang bay tan nốt, phun đủ lâu thì miệng còn nhả khói một lúc.
local Workspace = game:GetService("Workspace")

local Common = require(script.Parent.Common)
local Kit = require(script.Parent.Skill.Kit)
local Soft = require(script.Parent.Soft)

local Breath = {}

export type Handle = { Stop: (self: Handle) -> () }

local up = Vector3.yAxis
local sin, cos, min, max, tau = math.sin, math.cos, math.min, math.max, math.pi * 2
local smooth = Kit.smooth
local INHALE = 0.15
local TIRED = 0.9 -- khói miệng sau khi hết hơi

-- mỗi giây ở mức Cao: core lõi sáng, body thân, bit tàn hoặc mảnh, smoke khói viền. wide: độ loe (độ). reach: giây từ miệng tới đích
type Look = { reach: number, wide: number, core: number, body: number, bit: number, smoke: number, heart: number, light: Color3, hot: Color3, veil: Color3 }
local hex = Color3.fromHex
local LOOK: { [string]: Look } = {
	Fire = { reach = 0.42, wide = 8, core = 42, body = 72, bit = 18, smoke = 7, heart = 0.4, light = hex("FF9A3C"), hot = hex("FFE7A6"), veil = hex("FF7A24") },
	Ice = { reach = 0.46, wide = 10, core = 20, body = 58, bit = 24, smoke = 9, heart = 0.72, light = hex("9FDDFF"), hot = hex("EAFBFF"), veil = hex("7CC8F4") },
	Storm = { reach = 0.36, wide = 6, core = 16, body = 44, bit = 20, smoke = 4, heart = 0.86, light = hex("C9B0FF"), hot = hex("FFFBE0"), veil = hex("8E6BE8") },
	Wind = { reach = 0.44, wide = 10, core = 8, body = 46, bit = 12, smoke = 7, heart = 0.86, light = hex("BFF5E2"), hot = hex("F0FFF9"), veil = hex("8FDCC4") },
}

local LINGER = { Fire = "FireLick", Ice = "IceSmoke", Storm = "StormArc", Wind = "Roll" } :: { [string]: string }

local REACH = 26 -- luồng luôn dài hết tầm trúng, khoảng một thân rồng Trưởng thành
local random = Random.new()
local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude
-- điểm luồng đập vào đất, đá, cây (quái không cản tia: cú trúng quái do HitFx lo)
local function wallAt(mouth: Vector3, target: Vector3): (Vector3?, Vector3)
	local ignore: { Instance } = { Common.getFolder(), Soft.host() }
	for _, player in game:GetService("Players"):GetPlayers() do
		if player.Character then
			table.insert(ignore, player.Character)
		end
	end
	rayParams.FilterDescendantsInstances = ignore
	local hit = Workspace:Raycast(mouth, (target - mouth) * 1.1, rayParams)
	if hit then
		return hit.Position, hit.Normal
	end
	return nil, up
end

-- Luồng to theo rồng nhanh hơn tỉ lệ thật: Bé 0,7 -> 0,8; Thiếu niên 1 -> 1,3; Trưởng thành 1,5 -> 2,2. Đầu luồng rộng nhất vẫn nằm trong nón trúng (18 độ).
local function girth(scale: number): number
	return min(1.3 * scale ^ 1.3, 3)
end

function Breath.start(element: string, getMouth: () -> CFrame, getTarget: () -> Vector3, quality: string, reduced: boolean, getScale: (() -> number)?): Handle
	local kind = if LOOK[element] then element else "Fire"
	local look = LOOK[kind]
	local level = Kit.LEVEL[quality] or Kit.LEVEL.Medium
	local soft = Soft.open(level.fx * Kit.particles(), reduced == true, true)
	local detail = level.detail
	local seed = random:NextNumber(0, 50)

	local t, blown = 0, 0
	local stopAt: number? = nil
	local mouth, target, face = Vector3.zero, Vector3.zero, -Vector3.zAxis
	local drift = Vector3.zero -- vận tốc của miệng
	local known = false
	local scale = 1
	local wall: Vector3? = nil
	local normal, looked = up, -1
	local roared = false
	local low, floorAt = false, -1 -- miệng gần mặt đất

	Common.run(function(dt: number): boolean
		dt = min(dt, 0.1)
		t += dt
		-- rồng có thể bị huỷ giữa chừng: khi đó tự dừng, hạt đang bay tan nốt
		local ok = pcall(function()
			local cf, to = getMouth(), getTarget()
			if known then
				drift = drift:Lerp((cf.Position - mouth) / max(dt, 1e-3), 0.3)
				drift = if drift.Magnitude > 90 then drift.Unit * 90 else drift
			end
			mouth, target, face = cf.Position, to, cf.LookVector
			scale = girth(if getScale then getScale() else 1)
			known = true
		end)
		if not ok and not stopAt then
			stopAt = t
		end
		if not known then
			return stopAt == nil
		end
		-- quái sát miệng hay ngay dưới chân: luồng vẫn thổi dài qua nó, không co lại thành một cục
		if t - floorAt > 0.2 then
			floorAt = t
			low = mouth.Y - Kit.ground(mouth, 99) < 14
		end
		local path = target - mouth
		if path.Magnitude < REACH then
			path = (if path.Magnitude > 0.1 then path.Unit else face) * REACH
		end
		local flat = Vector3.new(path.X, 0, path.Z).Magnitude
		if low and path.Y < -0.35 * flat then
			path = Vector3.new(path.X, -0.35 * flat, path.Z).Unit * path.Magnitude
		end
		target = mouth + path
		local dist = max(1, path.Magnitude)
		local dir = path / dist
		local right, over = Kit.basis(dir)
		local function around(angle: number, r: number): Vector3
			return (right * cos(angle) + over * sin(angle)) * r
		end

		if stopAt then
			-- hết hơi: khói miệng bốc lên, nhạt dần
			local s = t - stopAt
			if s < TIRED and blown > 0.5 then
				local fade = 1 - s / TIRED
				soft.emit(kind .. "Smoke", mouth + face * 0.5, face * 0.6 + up, 20 * dt * fade, 5, 24, 0.42 * scale)
				soft.emit(kind .. "Bit", mouth + face * 0.4, face + up * 0.6, 12 * dt * fade * fade, 6, 40, 0.8)
				soft.light(mouth, 0.5 * fade * fade, look.light, 10)
			end
			soft.finish()
			return s < TIRED
		end

		if t < INHALE then
			-- mồi: khí chung quanh bị hút vào, miệng sáng dần
			local k = t / INHALE
			for i = 1, if detail >= 2 then 3 else 1 do
				local a = random:NextNumber(0, tau)
				local from = mouth + around(a, 2.6 * scale) + dir * 2.4 * scale
				soft.emit(kind .. "Bit", from, mouth - from, 60 * dt, 3.4 / INHALE, 5, 0.8)
			end
			soft.emit(kind .. "Core", mouth + dir * 0.3, dir, (30 + 40 * k) * dt, 1, 20, (0.5 + 0.7 * k) * scale)
			soft.light(mouth + dir, 2 * k, look.light, 20)
			soft.finish()
			return true
		end

		-- phun: áp lực dập dình nhẹ theo nhịp cổ họng
		blown += dt
		if not roared then -- bật hơi: vòng khí và chùm tia tóe ở miệng
			roared = true
			soft.emit(kind .. "Shock", mouth + dir * scale, dir, 1, 0.1, 0, 1.9 * scale, true)
			soft.emit(kind .. "Bit", mouth + dir, dir, 14, 34, 55, 1.3)
			soft.emit(kind .. "Smoke", mouth + dir, dir, 3, 16, 60, 0.45 * scale)
		end
		local press = 1 + 0.2 * sin(17 * t + seed) + 0.1 * sin(31 * t)
		local rush = smooth(blown, 0, 0.12)
		if t - looked > 0.1 then
			looked = t
			wall, normal = wallAt(mouth, target)
		end
		local far = if wall then (wall - mouth):Dot(dir) else dist
		far = max(2, far)
		local reach = look.reach * (0.75 + 0.25 * min(1.3, far / 24))
		local speed = far / reach * 1.5 -- bù phần Drag ăn mất
		local throw = dir * speed + drift
		local fast = throw.Magnitude
		local vent = mouth + dir * 0.5
		-- thân: cụm to dần, chồng nhiều lớp
		soft.emit(kind .. "Body", vent + around(random:NextNumber(0, tau), 0.25 * scale), throw, look.body * dt * press, fast, look.wide, (0.95 + 0.14 * press) * scale * (if kind == "Wind" then 1.2 else 1))
		if detail >= 2 then
			soft.emit(kind .. "Rim", vent + dir, throw, look.body * 0.4 * dt, fast * 0.95, look.wide * 1.2, 1.1 * scale)
			soft.emit(kind .. "Smoke", vent + dir * far * random:NextNumber(0.35, 0.9) + over * scale, throw * 0.3 + up * 6, look.smoke * dt, fast * 0.32, 26, 0.9 * scale)
		end
		-- lõi: sáng, nhanh, hẹp
		soft.emit(kind .. "Core", vent, throw, look.core * dt * press, fast * 1.05, 2.5, 0.95 * scale)
		soft.emit(kind .. "Bit", vent, throw, look.bit * dt, fast * 0.95, look.wide * 1.7, 0.8 + 0.4 * scale)

		if kind == "Fire" then
			if detail >= 1 then -- lưỡi lửa bong khỏi thân, bốc lên
				soft.emit("FireLick", vent + dir * far * random:NextNumber(0.35, 0.95), throw * 0.4 + up * 6, 20 * dt, fast * 0.35, 25, 0.9 * scale)
			end
		elseif kind == "Storm" then
			-- luồng điện: nhiều nhánh tách rồi nhập, mỗi 1/20 giây đổi dáng một lần
			local beat = math.floor(t * 20)
			local tip = vent + dir * far * rush
			for i = 1, if detail >= 2 then 3 else 1 do
				local h1, h2, h3 = Kit.hash(beat, i), Kit.hash(beat + 7, i * 3), Kit.hash(beat, i + 20)
				local swing = (if i == 1 then 0.8 else 2.6) * scale
				soft.beam("bolt" .. i, vent, tip + around(h2 * tau, 1.3 * (i - 1)), {
					tex = "Bolt", w0 = (if i == 1 then 2 else 1.1) * scale, w1 = (if i == 1 then 5.2 else 3.2) * scale, clear = if i == 1 then 0.02 else 0.2 + 0.4 * h3,
					color = if i == 1 then look.hot else look.veil, bright = 1.8, repeats = 26, offset = h1,
					bow0 = dir * far / 3 + around(h1 * tau, swing), bow1 = dir * far / 3 + around(h3 * tau, swing),
				})
			end
			for _ = 1, if detail >= 2 then 2 else 1 do
				local u = random:NextNumber(0.1, 1)
				soft.emit("StormArc", vent + dir * far * u + around(random:NextNumber(0, tau), 1.4 * u), dir, 26 * dt, 1, 180, (0.6 + 0.7 * u) * scale)
			end
		elseif kind == "Wind" then
			-- ống xoáy: vệt gió nằm ngang luồng, vừa bay vừa quay
			soft.emit("WindGust", vent, throw, 60 * dt, fast, 3, 1.15 * scale)
			if detail >= 2 then
				local a = 15 * t + seed
				soft.emit("WindBit", vent + dir * 2 + around(a, 1.6), throw + around(a + 1.6, fast * 0.3), 16 * dt, fast * 0.9, 6, scale)
			end
		elseif detail >= 1 then
			soft.emit("IceGlint", vent + dir * far * random:NextNumber(0.2, 1), throw * 0.5, 34 * dt, fast * 0.4, 30, scale)
		end
		-- dải sáng nối liền trong lòng luồng: áp lực, không đứt quãng
		soft.beam("heart", vent, vent + dir * far * (0.7 * rush), {
			tex = "Stream", w0 = 0.9 * scale, w1 = (if kind == "Storm" then 2.4 else 3.4) * scale, clear = look.heart, color = look.hot, bright = 1.1, repeats = 14, offset = -t * 4.2, soft1 = true, z = 0.4,
		})
		-- vệt áp lực xoắn quanh vỏ luồng: nhìn từ sau lưng rồng vẫn thấy luồng đang lao đi
		for i = 1, if detail < 3 then 0 elseif kind == "Storm" then 2 else 4 do
			local a = i * tau / 4 + 3 * t + seed
			soft.beam("rush" .. i, vent + around(a, 0.5 * scale), vent + dir * far * rush + around(a + 1.1, 2.3 * scale), {
				tex = "Stream", w0 = 0.4 * scale, w1 = 1.6 * scale, clear = 0.35, color = if i % 2 == 0 then look.hot else look.veil, glow = 0.7, bright = 1.1, repeats = 18, offset = i * 0.27 - t * 6, soft0 = true, soft1 = true, z = 1.5,
			})
		end
		if detail >= 2 then
			soft.beam("veil", vent, vent + dir * far * rush, {
				tex = "Stream", w0 = 1.3 * scale, w1 = 7 * scale, clear = 0.5 + look.heart * 0.42, color = look.veil, bright = 0.9, repeats = 20, offset = -t * 2.9 + 0.4, soft1 = true,
			})
		end
		-- đầu luồng bung ra khi đập vào đất, đá
		if wall and blown > reach * 0.8 then
			local at = wall + normal * 0.6
			local splash = (dir - normal * dir:Dot(normal) * 1.6)
			soft.emit(kind .. "Body", at, splash, 26 * dt, 16, 60, 1.05 * scale)
			soft.emit(kind .. "Bit", at, splash + normal * 0.5, 30 * dt, 26, 60, 0.8 + 0.4 * scale)
			if detail >= 2 then
				soft.emit("Dust", at, normal, 5 * dt, 9, 70, 0.7 * scale)
			end
			-- dư âm nằm lại chỗ bị phun: lửa còn cháy, sương còn bò, điện còn nhảy
			if normal.Y > 0.5 and detail >= 1 then
				local r = 2.2 * scale * random:NextNumber() ^ 0.5
				soft.emit(LINGER[kind], wall + Vector3.new(cos(9 * t) * r, 0.9, sin(9 * t) * r), up, 14 * dt, 1.5, 20, 0.7 * scale)
			end
		end
		soft.light(vent + dir * far * 0.45, (4 + 0.5 * sin(23 * t) + 0.3 * sin(41 * t)) * rush, look.light, 26 + 6 * scale)
		soft.finish()
		return true
	end, function()
		soft.close()
	end)

	local handle = {}
	function handle.Stop(_self: Handle)
		stopAt = stopAt or t
	end
	return handle :: Handle
end

-- vòi hạt dựng sẵn lúc vào game
function Breath.warm(element: string)
	if LOOK[element] then
		Soft.warm({ element .. "Core", element .. "Body", element .. "Bit", element .. "Smoke" })
	end
end

return Breath
