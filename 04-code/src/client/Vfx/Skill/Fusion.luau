--!strict
--!native
--!optimize 2
-- Hình của 6 cặp Hợp Hơi (Lốc Lửa có module riêng FireTornado). Mỗi cặp một bóng dáng khác hẳn:
--   SteamSpring cột nước nóng phun thẳng, PlasmaCannon tia bắn dồn vào một điểm, CrystalRain giáo pha lê rơi,
--   AuroraSnow màn cực quang trên cao, ThunderSpout vòi rồng đi theo hướng nhìn, Resonance vòng khí bung ra.
-- t = 0 là lúc server bắt đầu gây sát thương; bán kính và số giây khớp FusionService.ROLES.
local Kit = require(script.Parent.Kit)

local smooth, span, hash, outCubic = Kit.smooth, Kit.span, Kit.hash, Kit.outCubic
local sin, cos, tau, floor = math.sin, math.cos, math.pi * 2, math.floor
local min, max = math.min :: (...number) -> number, math.max :: (...number) -> number
local UP = Vector3.yAxis
local hex = Color3.fromHex
local WHITE, STEAM, EMBER, COLD, VIOLET, GOLD, PALE = Color3.new(1, 1, 1), hex("E8F4F8"), hex("FF9A4A"), hex("BFEAFF"), hex("A07CFF"), hex("FFE88A"), hex("EAFFF6")

-- ground: điểm rơi trên đất; size: 1,4 khi Song Hợp; look: hướng nhìn hiện tại của người tung
export type Cast = { ground: Vector3, size: number, look: () -> Vector3 }
type Def = { meshes: { string }, start: (scene: Kit.Scene, cast: Cast) -> (number) -> boolean }
local Fusion: { [string]: Def } = {}

local function ringPoint(scene: Kit.Scene, center: Vector3, r: number): (Vector3, Vector3)
	local a = scene.rng:NextNumber() * tau
	local out = Vector3.new(cos(a), 0, sin(a))
	return center + out * r, out
end

Fusion.SteamSpring = {
	meshes = {},
	start = function(scene: Kit.Scene, cast: Cast)
		local g, k = cast.ground, cast.size
		local R = 14 * k
		local burst = false
		return function(t: number): boolean
			local dt = scene.dt
			local alive = smooth(t, 0, 0.08) * (1 - smooth(t, 1.7, 2.1))
			local rise = outCubic(min(1, t / 0.22))
			local pulse = 1 + 0.12 * sin(t * tau / 0.3) -- bập bùng theo nhịp hồi máu
			if not burst then
				burst = true
				scene.burst(g, R * 0.8)
				for i = 1, 14 do
					local a = i / 14 * tau
					local out = Vector3.new(cos(a), 0.1, sin(a))
					scene.emit("IceSmoke", g + out * 2 + UP, out, 2, R * 2.6, 10, 1.2 * k)
				end
			end
			-- cột nước nóng: lõi trắng phụt thẳng, hơi nước cuộn ra hai bên, rơi thành màn sương
			for _ = 1, 3 do
				local p = ringPoint(scene, g, 1.3 * k * scene.rng:NextNumber())
				scene.emit("IceBody", p + UP * 0.6, UP, 40 * dt * alive * pulse, 52 * k, 5, 0.85 * k)
				scene.emit("IceSmoke", p + UP * 13 * k * scene.rng:NextNumber(), UP, 20 * dt * alive, 26 * k, 26, 0.95 * k)
			end
			scene.emit("IceBit", g + UP * 16 * k * rise, UP, 14 * dt * alive, 12, 80, 0.7)
			-- lửa ở chân cột
			local at, out = ringPoint(scene, g, 2.6 * k)
			scene.emit("FireBody", at + UP * 0.6, UP - out * 0.3, 46 * dt * alive, 13, 14, 0.75 * k)
			scene.emit("FireLick", at + UP * 1, UP, 20 * dt * alive, 4, 14, 1.1 * k)
			scene.flow("jet", g, g + UP * 20 * k * rise * pulse, 3 * k, 6.4 * k, 0.75 * alive, STEAM, t * 5)
			-- hơi tràn sát đất tới đúng mép vùng hồi máu
			for _ = 1, 2 do
				local p, o = ringPoint(scene, g + UP * 0.8, R * (0.25 + 0.6 * scene.rng:NextNumber()) * rise)
				scene.emit("IceSmoke", p, o, 20 * dt * alive, 9, 14, 0.8 * k)
			end
			scene.flat("sig", "Drum", g + UP * 0.06, R * rise, 0.8 * t, 0.6 * alive, EMBER)
			scene.glow(g + UP * 4, 1.2 * alive, 34)
			return t < 2.1
		end
	end,
}

Fusion.PlasmaCannon = {
	meshes = {},
	start = function(scene: Kit.Scene, cast: Cast)
		local target = cast.ground + UP * 3
		local k = cast.size
		local burst = false
		return function(t: number): boolean
			local dt = scene.dt
			local m = scene.mouth()
			local d = target - m
			local len = max(1, d.Magnitude)
			local dir = d / len
			local right, up = Kit.basis(dir)
			local alive = smooth(t, 0, 0.05) * (1 - smooth(t, 1.2, 1.4))
			local tip = m + d * min(1, t / 0.08)
			local throb = 1 + 0.14 * sin(38 * t)
			-- lõi trắng đặc, vỏ lửa chảy xiết, ngoài cùng là sét quấn
			scene.flow("core", m, tip, 2.4 * k * throb, 3.4 * k * throb, alive, WHITE, t * 9)
			scene.flow("core2", m, tip, 1.5 * k, 2.2 * k, alive, hex("FFF3C0"), t * 13)
			scene.flow("shell", m, tip, 4 * k, 7 * k * throb, 0.75 * alive, EMBER, t * 6)
			for i = 1, 3 do
				scene.bolt("arc" .. i, m, tip, (4.4 + i) * k, 0.8 * alive, i * 7, 0, if i == 2 then VIOLET else GOLD)
			end
			for _ = 1, 3 do
				local u = scene.rng:NextNumber()
				local a = scene.rng:NextNumber() * tau
				local side = right * cos(a) + up * sin(a)
				scene.emit("FireBody", m + d * u + side * 0.8 * k, dir + side * 0.1, 34 * dt * alive, 46, 8, 0.65 * k)
				scene.emit("StormArc", m + d * u + side * 1.6 * k, dir, 16 * dt * alive, 2, 180, 1.1 * k)
			end
			scene.emit("StormCore", m + dir, dir, 60 * dt * alive, 4, 60, 2.2 * k)
			-- chỗ trúng: cầu lửa sôi, tia lửa phun ngược, đất cháy
			if t > 0.06 and not burst then
				burst = true
				scene.burst(cast.ground, 11 * k)
				scene.emit("FireBody", target, UP, 14, 26, 90, 1.5 * k)
			end
			if t > 0.06 then
				scene.emit("FireBody", target, UP - dir, 60 * dt * alive, 22, 75, 1.25 * k)
				scene.emit("FireBit", target, UP - dir * 0.6, 120 * dt * alive, 48, 60, 1.8)
				scene.emit("StormArc", target, UP, 30 * dt * alive, 4, 180, 1.8 * k)
				scene.emit("FireSmoke", target + UP * 2, UP, 14 * dt * alive, 14, 50, 1.4 * k)
			end
			scene.flat("scorch", "Scorch", cast.ground + UP * 0.02, 9 * k * smooth(t, 0.06, 0.4), 1, 0.95 * (1 - smooth(t, 1.1, 1.4)), WHITE, 0.25)
			scene.flat("drum", "Drum", cast.ground + UP * 0.07, 11 * k, 3 * t, 0.6 * alive, GOLD)
			scene.glow(target, 1.9 * alive * throb, 40)
			return t < 1.4
		end
	end,
}

Fusion.CrystalRain = {
	meshes = { "VfxCrystal" },
	start = function(scene: Kit.Scene, cast: Cast)
		local g, k = cast.ground, cast.size
		local R = 20 * k
		local per = if scene.detail >= 3 then 4 elseif scene.detail == 2 then 3 else 1
		-- mỗi 0,3 giây một loạt giáo cắm xuống: trúng mục tiêu trước, còn lại rải đều
		type Spot = { at: Vector3, from: number, turn: number, state: number, zap: boolean }
		local spots: { Spot } = {}
		local aims = scene.targets()
		for wave = 0, 4 do
			for i = 1, per do
				local p = aims[(wave * per + i - 1) % max(1, #aims) + 1]
				local a = (wave * per + i) * 2.39996 + scene.seed
				local r = R * (0.2 + 0.7 * hash(wave, i + 3))
				local at = if p and i == 1 then Vector3.new(p.X, g.Y, p.Z) else g + Vector3.new(cos(a) * r, 0, sin(a) * r)
				table.insert(spots, { at = at, from = wave * 0.3 + (i - 1) * 0.05, turn = a, state = 0, zap = i == 1 })
			end
		end
		return function(t: number): boolean
			local dt = scene.dt
			local alive = smooth(t, 0, 0.1) * (1 - smooth(t, 1.6, 2))
			scene.flat("ice", "Frost", g + UP * 0.03, R * outCubic(min(1, t / 0.5)), scene.seed, 0.6 * alive, WHITE, 0.12)
			scene.flat("sig", "Drum", g + UP * 0.07, R * 0.9, 0.4 * t, 0.4 * alive, COLD)
			-- mây giông lạnh trên cao
			local p = ringPoint(scene, g + UP * 26 * k, R * 0.7 * scene.rng:NextNumber() ^ 0.5)
			scene.emit("StormSmoke", p, UP, 30 * dt * alive, 3, 90, 2.4 * k)
			for i, s in spots do
				local lt = t - s.from + 0.16 -- rơi 0,16 giây, cắm đất đúng nhịp sát thương
				if lt > 0 and lt < 0.75 then
					local fall = max(0, 1 - lt / 0.16)
					local lean = Vector3.new(cos(s.turn) * 0.18, -1, sin(s.turn) * 0.18).Unit
					local at = s.at - lean * (2.4 * k + 30 * fall ^ 1.2)
					scene.solid("c" .. i, "VfxCrystal", at, lean, Vector3.xAxis, s.turn, 2.1 * k, 2.1 * k, 2.3 * k, 0.05)
					if fall > 0 then
						scene.flow("fall" .. i, at, at - lean * 14, 2.6 * k, 0.8 * k, 0.8, COLD, t * 6)
						scene.emit("IceCore", at, lean, 60 * dt, 30, 4, 1.8 * k)
					end
				end
				if lt >= 0.16 and s.state == 0 then
					s.state = 1
					scene.emit("IceBit", s.at + UP, UP, 14, 30, 60, 1.3)
					scene.emit("IceSmoke", s.at + UP * 0.6, UP, 4, 13, 85, 0.9 * k)
					scene.soft.emit("IceGroundRing", s.at + UP * 0.25, UP, 1, 0.1, 0, 6 * k, true)
				elseif lt >= 0.75 and s.state == 1 then -- vỡ thành mảnh sáng
					s.state = 2
					scene.emit("IceBit", s.at + UP * 3, UP, 16, 20, 90, 1.4)
					scene.emit("IceBody", s.at + UP * 3, UP, 3, 7, 90, 0.7 * k)
				end
				local z = lt - 0.16
				if s.zap and z > 0 and z < 0.16 then -- sét theo giáo giáng xuống
					scene.bolt("z" .. i, s.at + UP * 26 * k, s.at, 6 * k, 1 - z / 0.16, i, 0, VIOLET)
				end
			end
			scene.glow(g + UP * 5, 1.1 * alive, 40)
			return t < 2
		end
	end,
}

Fusion.AuroraSnow = {
	meshes = {},
	start = function(scene: Kit.Scene, cast: Cast)
		local g, k = cast.ground, cast.size
		local R = 24 * k
		local curtains = if scene.detail >= 3 then 9 elseif scene.detail == 2 then 6 else 3
		local HUES = { hex("6CFFB4"), hex("6CC8FF"), hex("C77CFF") } -- lục, lam, tím
		return function(t: number): boolean
			local dt = scene.dt
			local alive = smooth(t, 0, 0.25) * (1 - smooth(t, 1.9, 2.4))
			scene.flat("ice", "Frost", g + UP * 0.03, R * outCubic(min(1, t / 0.4)), scene.seed, 0.55 * alive, WHITE, 0.12)
			scene.flat("sig", "Drum", g + UP * 0.07, R * 0.9, 0.25 * t, 0.35 * alive, COLD)
			-- màn cực quang: dải sáng dựng đứng, chân sáng ngọn tan, treo trên đầu nên không che quái
			for i = 1, curtains do
				local a = i * tau / curtains + 0.3 * t
				local r = R * (0.42 + 0.4 * (i % 2)) + 2 * sin(1.7 * t + i)
				local foot = g + Vector3.new(cos(a) * r, (9 + 2 * (i % 3) + 0.9 * sin(2.3 * t + i)) * k, sin(a) * r)
				local lean = Vector3.new(sin(a + t), 0, -cos(a + t)) * 2
				local hue = HUES[i % 3 + 1]
				for layer = 0, 1 do
					scene.soft.beam("cur" .. i .. layer, foot, foot + UP * (13 + 4 * layer) * k + lean, { tex = "Stream", w0 = (11 + 5 * layer) * k, w1 = (13 + 6 * layer) * k, clear = 1 - (0.42 - 0.14 * layer) * alive * scene.fade, color = if layer == 0 then hue else HUES[(i + 1) % 3 + 1],
						bright = 1, repeats = 60, offset = 0.05 * t + i * 0.21, soft0 = layer == 1, soft1 = true })
				end
			end
			for _ = 1, 3 do -- tuyết và bụi sáng rơi, gió cuốn ngang
				local p, out = ringPoint(scene, g + UP * (4 + 9 * scene.rng:NextNumber()) * k, R * scene.rng:NextNumber() ^ 0.5)
				scene.emit("IceGlint", p, Vector3.new(-out.Z, -0.5, out.X), 46 * dt * alive, 9, 20, 1.6)
				scene.emit("IceBody", p - UP * 3, Vector3.new(-out.Z, -0.1, out.X), 9 * dt * alive, 12, 14, 0.9 * k)
			end
			local p, out = ringPoint(scene, g + UP * 0.8, R * 0.8)
			scene.emit("IceSmoke", p, Vector3.new(-out.Z, 0, out.X), 24 * dt * alive, 10, 14, 1.1 * k)
			scene.soft.light(g + UP * 9, 1.5 * alive * scene.fade, HUES[1]:Lerp(HUES[2], 0.5 + 0.5 * sin(2 * t)), 46)
			return t < 2.4
		end
	end,
}

Fusion.ThunderSpout = {
	meshes = {},
	start = function(scene: Kit.Scene, cast: Cast)
		local at, k = cast.ground, cast.size
		local R = 11 * k
		local look = cast.look()
		return function(t: number): boolean
			local dt = scene.dt
			look = look:Lerp(cast.look(), min(1, 5 * dt))
			at += look * (12 * dt) -- cùng tốc độ với server
			local alive = smooth(t, 0, 0.15) * (1 - smooth(t, 2.35, 2.75))
			local grow = outCubic(min(1, t / 0.35))
			local lean = look * -2.6 -- đỉnh vòi nghiêng về sau vì đang lao tới
			local H = 24 * k * grow
			scene.funnel(at, H, 1.8 * k, R * 0.85, alive, t, lean, if floor(t * 3) % 2 == 0 then VIOLET else PALE)
			-- mây giông tím ở miệng vòi, bụi cuốn dưới chân
			local p, out = ringPoint(scene, at, R * 0.6)
			scene.emit("StormSmoke", p + UP * H + lean, Vector3.new(-out.Z, 0.15, out.X), 44 * dt * alive, 14, 20, 1.7 * k)
			scene.emit("StormBody", at + out * R * 0.3 + UP * H * scene.rng:NextNumber(), Vector3.new(-out.Z, 0.4, out.X), 60 * dt * alive, 15, 12, 1.6 * k)
			scene.emit("Dust", at + out * R * 0.7 + UP * 0.6, Vector3.new(-out.Z, 0.2, out.X) - out * 0.3, 22 * dt * alive, 20, 16, 1.1 * k)
			scene.emit("WindBit", p + UP * 2, Vector3.new(-out.Z, 0.7, out.X), 14 * dt * alive, 24, 16, 1.2)
			-- sét chạy dọc lõi vòi và tóe xuống đất
			scene.bolt("z1", at + UP * H + lean, at, 6 * k, alive, 3)
			scene.bolt("z2", at + UP * H + lean, at + out * 0, 4.5 * k, 0.7 * alive, 11, 0, VIOLET)
			scene.emit("StormArc", at + out * R * 0.5 * scene.rng:NextNumber() + UP * 1.2, UP, 30 * dt * alive, 3, 180, 1.3 * k)
			scene.flat("swirl", "Swirl", at + UP * 0.05, R * 1.25 * grow, -4.5 * t, 0.65 * alive, VIOLET, 0.6)
			scene.flat("drum", "Drum", at + UP * 0.09, R * 0.8 * grow, 2 * t, 0.5 * alive, GOLD)
			scene.glow(at + UP * 6, (1.2 + 0.5 * hash(floor(t * 14), 2)) * alive, 36)
			return t < 2.75
		end
	end,
}

Fusion.Resonance = {
	meshes = {},
	start = function(scene: Kit.Scene, cast: Cast)
		local g, k = cast.ground, cast.size
		local R = 14 * k
		local waves = 0
		return function(t: number): boolean
			-- hai vòng khí cùng hệ nối nhau bung ra: vòng sau vọng lại vòng trước
			while waves < 2 and t >= waves * 0.18 do
				waves += 1
				local n = if scene.detail >= 2 then 18 else 8
				for i = 1, n do
					local a = (i + 0.5 * waves) * tau / n
					local out = Vector3.new(cos(a), 0.1 + 0.16 * waves, sin(a))
					scene.body(g + out * 2 + UP * 1.1, out, 3, R * (4 - waves * 0.6), 10, (1.3 - 0.2 * waves) * k)
					scene.spark(g + out * 2 + UP, out, 2, R * 4, 14, 1.4)
				end
				scene.soft.emit(scene.element .. "GroundRing", g + UP * 0.3 * waves, UP, 1, 0.1, 0, R * (1.05 + 0.2 * waves), true)
				if waves == 1 then
					scene.burst(g, R)
					scene.core(g + UP * 2.4, UP, 5, 8, 180, 3.4 * k)
					scene.puff(g + UP * 2, UP, 9, 15, 80, 1.4 * k)
				end
			end
			local fade = 1 - smooth(t, 0.4, 0.8)
			scene.flat("drum", "Drum", g + UP * 0.07, R * outCubic(span(t, 0, 0.35)), 1.4 * t, 0.8 * fade)
			scene.pillar("sky", g, 20 * k * outCubic(span(t, 0, 0.2)) + 2, 3 * k * (1 - 0.5 * smooth(t, 0.2, 0.8)), fade, scene.palette)
			scene.glow(g + UP * 3, 1.8 * fade, 36)
			return t < 0.85
		end
	end,
}

return Fusion
