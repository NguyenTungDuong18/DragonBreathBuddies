--!strict
--!native
--!optimize 2
-- Hình của 6 cặp Hợp Hơi (Lốc Lửa có module riêng FireTornado). Mỗi cặp một bóng dáng khác hẳn:
--   SteamSpring cột nước nóng phun thẳng, PlasmaCannon tia bắn dồn vào một điểm, CrystalRain giáo pha lê rơi,
--   AuroraSnow màn cực quang trên cao, ThunderSpout vòi rồng đi theo hướng nhìn, Resonance vòng khí bung ra.
-- t = 0 là lúc server bắt đầu gây sát thương; bán kính và số giây khớp FusionService.ROLES.
local AuraChoreo = require(script.Parent.Parent.AuraChoreo)
local Kit = require(script.Parent.Kit)

local PTS = AuraChoreo.points
local PX, PY, PZ, NX, NY, NZ = PTS[1], PTS[2], PTS[3], PTS[4], PTS[5], PTS[6]
local smooth, span, hash, outCubic = Kit.smooth, Kit.span, Kit.hash, Kit.outCubic
local sin, cos, pi, tau, floor = math.sin, math.cos, math.pi, math.pi * 2, math.floor
local min, max = math.min :: (...number) -> number, math.max :: (...number) -> number
local UP = Vector3.yAxis
local FLAT_A, FLAT_B = Vector3.xAxis, -Vector3.zAxis

-- ground: điểm rơi trên đất; size: 1,4 khi Song Hợp; look: hướng nhìn hiện tại của người tung
export type Cast = { ground: Vector3, size: number, look: () -> Vector3 }
type Def = { meshes: { string }, start: (scene: Kit.Scene, cast: Cast) -> (number) -> boolean }
local Fusion: { [string]: Def } = {}

local PLAIN, STORM = { 1, 1, 1 }, { 0.95, 0.85, 1 } -- PLAIN: giữ màu gốc của mesh

-- một dải 14 xương đứng, xoắn quanh trục: từ đất lên cao height, bán kính r0 dưới, r1 trên
local function column(scene: Kit.Scene, slot: string, mesh: string, base: Vector3, height: number, r0: number, r1: number, a0: number, twist: number, tr: number, tint: { number }?, size: number?)
	for j = 1, 14 do
		local h = 1 - (j - 1) / 13 -- xương 1 ở đỉnh
		local a = a0 + twist * h
		local r = r0 + (r1 - r0) * h ^ 1.5
		local radial = Vector3.new(cos(a), 0, sin(a))
		local q = base + radial * r + UP * (height * h)
		PX[j], PY[j], PZ[j] = q.X, q.Y, q.Z
		NX[j], NY[j], NZ[j] = radial.X, 0, radial.Z
	end
	scene.strand(slot, mesh, 14, tr, tint, size)
end

Fusion.SteamSpring = {
	meshes = { "VfxAuMist", "VfxAuMistS", "VfxAuFlame", "VfxAuSigilFire" },
	start = function(scene: Kit.Scene, cast: Cast)
		local g, k = cast.ground, cast.size
		local R = 14 * k
		local cols = if scene.detail >= 3 then 6 elseif scene.detail == 2 then 4 else 2
		local rings = if scene.detail >= 3 then 8 elseif scene.detail == 2 then 5 else 2
		local burst = false
		return function(t: number): boolean
			local alive = smooth(t, 0, 0.08) * (1 - smooth(t, 1.7, 2.1))
			local rise = outCubic(min(1, t / 0.22))
			-- cột nước nóng phun thẳng, bập bùng theo nhịp hồi máu
			local height = 20 * k * rise * (1 + 0.07 * sin(t * tau / 0.3))
			for i = 1, cols do
				column(scene, "col" .. i, "VfxAuMist", g, height, 1.4 * k, 4.8 * k, i * tau / cols + 5 * t, 4.4, 1 - 0.7 * alive, PLAIN, 1.2)
			end
			for i = 1, min(2, cols) do -- lửa ở chân cột
				column(scene, "heat" .. i, "VfxAuFlame", g, 7 * k * rise, 2.6 * k, 1.5 * k, i * pi - 6 * t, 2.5, 1 - 0.8 * alive, PLAIN)
			end
			scene.disc("sig", "VfxAuSigilFire", g, FLAT_A, FLAT_B, R * rise, 0.8 * t, 1 - 0.6 * alive, PLAIN)
			-- hơi tràn ra sát đất tới đúng mép vùng hồi máu
			for i = 1, rings do
				local a = i * tau / rings + 0.3 * t
				local d = Vector3.new(cos(a), 0, sin(a))
				for j = 1, 8 do
					local s = (j - 1) / 7
					local q = g + d * (R * outCubic(min(1, t / 0.5)) * (1 - 0.45 * s)) + UP * (0.3 + 1.2 * sin(pi * s))
					PX[j], PY[j], PZ[j] = q.X, q.Y, q.Z
					NX[j], NY[j], NZ[j] = -d.Z, 0, d.X
				end
				scene.strand("roll" .. i, "VfxAuMistS", 8, 1 - 0.45 * alive, PLAIN)
			end
			if not burst then
				burst = true
				scene.puff(g + UP * 2, UP, 14, 26, 60)
			end
			if t < 1.7 then
				scene.puff(g + UP * height * 0.8, UP, 1, 12, 75)
				scene.spark(g + UP, UP, 1.5, 40, 12)
			end
			scene.glow(g + UP * 4, alive)
			return t < 2.1
		end
	end,
}

Fusion.PlasmaCannon = {
	meshes = { "VfxAuFlame", "VfxAuZig", "VfxBolt", "VfxAuSigilFire", "VfxAuDrums", "VfxDrumCore" },
	start = function(scene: Kit.Scene, cast: Cast)
		local target = cast.ground + UP * 3
		local k = cast.size
		return function(t: number): boolean
			local m = scene.mouth()
			local d = target - m
			local len = max(1, d.Magnitude)
			local dir = d / len
			local right, up = Kit.basis(dir)
			local alive = smooth(t, 0, 0.05) * (1 - smooth(t, 1.2, 1.4))
			local head = min(1, t / 0.08)
			-- lõi: một tia điện to gần thẳng; vỏ: dải lửa bó sát; ngoài: sét xoắn
			for i = 1, 10 do
				local s = 1 - (i - 1) / 9
				local jag = 0.35 * k * sin(i * 2.4 + floor(t / 0.05) * 1.7) * min(1, 6 * s, 6 * (1 - s))
				local q = m + dir * (len * head * s) + right * jag + up * jag * 0.6
				PX[i], PY[i], PZ[i] = q.X, q.Y, q.Z
			end
			Kit.chain(10, 0.2, 1, 0.1)
			if alive > 0.3 then -- mesh có viền mực: bật tắt gọn, không làm mờ
				scene.skin("core", "VfxBolt", PX[5], PY[5], PZ[5], 3 * k, 0, 1, 1, 1, 10)
			end
			for n = 1, if scene.detail >= 2 then 4 else 2 do
				local zig = n > 2
				for j = 1, 14 do
					local s = 1 - (j - 1) / 13
					local a = n * pi + (if zig then -9 else 14) * t + s * (if zig then 9 else 5)
					local radial = right * cos(a) + up * sin(a)
					local q = m + dir * (len * head * s) + radial * ((if zig then 1.5 else 0.5) * k * min(1, 5 * s + 0.2))
					PX[j], PY[j], PZ[j] = q.X, q.Y, q.Z
					NX[j], NY[j], NZ[j] = radial.X, radial.Y, radial.Z
				end
				scene.strand("s" .. n, if zig then "VfxAuZig" else "VfxAuFlame", 14, 1 - 0.85 * alive, if zig then STORM else PLAIN)
			end
			scene.disc("ma", "VfxAuSigilFire", m + dir * 1.5, right, up, 3.4 * k, 6 * t, 1 - 0.85 * alive, PLAIN)
			scene.disc("mb", "VfxAuDrums", m + dir * 0.4, right, up, 4.6 * k, 0, 1 - 0.8 * alive, STORM)
			scene.put("hit", "VfxDrumCore", 0, cast.ground.X, cast.ground.Y, cast.ground.Z, 0, 0, 5 * t, 1.4 * k, 1.4 * k, 1.4 * k, 1 - alive, 1, 1, 1)
			if alive > 0.5 then
				scene.spark(target, -dir, 5, 34, 70)
				scene.puff(target, UP, 0.8, 9, 80)
			end
			scene.glow(target, alive)
			return t < 1.4
		end
	end,
}

Fusion.CrystalRain = {
	meshes = { "VfxShard", "VfxAuZigS", "VfxAuSigilIce" },
	start = function(scene: Kit.Scene, cast: Cast)
		local g, k = cast.ground, cast.size
		local R = 20 * k
		local per = if scene.detail >= 3 then 3 elseif scene.detail == 2 then 2 else 1
		-- mỗi 0,3 giây một loạt giáo cắm xuống: trúng mục tiêu trước, còn lại rải đều
		local spots: { { number } } = {}
		local aims = scene.targets()
		for wave = 0, 4 do
			for i = 1, per do
				local p = aims[(wave * per + i - 1) % max(1, #aims) + 1]
				local a = (wave * per + i) * 2.39996 + scene.seed
				local r = R * (0.2 + 0.7 * hash(wave, i + 3))
				local at = if p and i == 1 then Vector3.new(p.X, g.Y, p.Z) else g + Vector3.new(cos(a) * r, 0, sin(a) * r)
				table.insert(spots, { at.X, at.Y, at.Z, wave * 0.3 + (i - 1) * 0.05, a, 0 })
			end
		end
		return function(t: number): boolean
			local alive = smooth(t, 0, 0.1) * (1 - smooth(t, 1.6, 2))
			scene.disc("sig", "VfxAuSigilIce", g, FLAT_A, FLAT_B, R, 0.4 * t, 1 - 0.55 * alive)
			for i, s in spots do
				local lt = t - s[4] + 0.16 -- rơi 0,16 giây, cắm đất đúng nhịp sát thương
				local base = Vector3.new(s[1], s[2], s[3])
				if lt > 0 and lt < 0.75 then
					local fall = max(0, 1 - lt / 0.16)
					local lean = Vector3.new(cos(s[5]) * 0.18, -1, sin(s[5]) * 0.18).Unit
					scene.solid("c" .. i, "VfxShard", base - lean * (3 + 30 * fall ^ 1.2), lean, Vector3.xAxis, s[5], 3.2 * k, 3.2 * k, 4 * k, 0)
				end
				if lt >= 0.16 and s[6] == 0 then
					s[6] = 1
					scene.spark(base + UP, UP, 9, 26, 60)
				elseif lt >= 0.75 and s[6] == 1 then -- vỡ thành mảnh sáng
					s[6] = 2
					scene.spark(base + UP * 3, UP, 7, 16, 90)
				end
				local z = lt - 0.16
				if z > 0 and z < 0.14 and i % per == 0 then -- sét theo giáo giáng xuống
					for j = 1, 8 do
						local h = 1 - (j - 1) / 7
						local q = base + Vector3.new(1.6 * (hash(i, j) - 0.5), 22 * h, 1.6 * (hash(j, i) - 0.5))
						PX[j], PY[j], PZ[j] = q.X, q.Y, q.Z
						NX[j], NY[j], NZ[j] = 0, 0, 1
					end
					scene.strand("z" .. i, "VfxAuZigS", 8, z / 0.14, PLAIN)
				end
			end
			scene.glow(g + UP * 5, alive)
			return t < 2
		end
	end,
}

Fusion.AuroraSnow = {
	meshes = { "VfxAuMist", "VfxAuSigilIce", "VfxFlake" },
	start = function(scene: Kit.Scene, cast: Cast)
		local g, k = cast.ground, cast.size
		local R = 24 * k
		local curtains = if scene.detail >= 3 then 6 elseif scene.detail == 2 then 4 else 2
		local flakes = if scene.detail >= 3 then 10 elseif scene.detail == 2 then 6 else 2
		local HUES = { { 0.45, 1.1, 0.7 }, { 0.6, 0.85, 1 }, { 1.05, 0.65, 1.05 } } -- lục, lam, tím
		return function(t: number): boolean
			local alive = smooth(t, 0, 0.25) * (1 - smooth(t, 1.9, 2.4))
			scene.disc("sig", "VfxAuSigilIce", g, FLAT_A, FLAT_B, R * outCubic(min(1, t / 0.4)), 0.25 * t, 1 - 0.6 * alive)
			-- màn cực quang: dải đứng uốn lượn vòng quanh vùng, treo trên đầu nên không che quái
			for i = 1, curtains do
				local rad = R * (0.45 + 0.4 * (i % 2))
				for j = 1, 14 do
					local s = (j - 1) / 13
					local a = i * tau / curtains + (s - 0.5) * 1.5 + 0.35 * t
					local r = rad + 2.4 * sin(2.6 * t + s * 7 + i)
					local q = g + Vector3.new(cos(a) * r, (11 + 2.5 * (i % 3)) * k + 0.9 * sin(3 * t + s * 5) - 5 * (1 - smooth(t, 0, 0.35)), sin(a) * r)
					PX[j], PY[j], PZ[j] = q.X, q.Y, q.Z
					NX[j], NY[j], NZ[j] = cos(a), 0, sin(a) -- mặt dải dựng đứng
				end
				AuraChoreo.strandBones(14)
				local hue = HUES[i % 3 + 1]
				scene.skin("cur" .. i, "VfxAuMist", PX[7], PY[7], PZ[7], 2.6 * k, 1 - 0.6 * alive, hue[1], hue[2], hue[3], 14)
			end
			for i = 1, flakes do
				local u = (t * 0.45 + i / flakes) % 1
				local a, r = i * 2.4 + 0.5 * t, R * (0.2 + 0.7 * hash(i, 2))
				if alive > 0.4 then
					scene.solid("fl" .. i, "VfxFlake", g + Vector3.new(cos(a) * r, 11 * (1 - u) + 0.5, sin(a) * r), Vector3.new(sin(2 * t + i), 0.6, cos(2 * t + i)), UP, 3 * t + i, 1.3, 1.3, 1.3, 0)
				end
			end
			if t < 1.9 then
				local a, r = scene.rng:NextNumber() * tau, R * scene.rng:NextNumber() ^ 0.5
				scene.spark(g + Vector3.new(cos(a) * r, 11, sin(a) * r), -UP, 2, 12, 20)
			end
			scene.glow(g + UP * 8, 0.8 * alive)
			return t < 2.4
		end
	end,
}

Fusion.ThunderSpout = {
	meshes = { "VfxAuSilk", "VfxAuZig", "VfxAuSigilWind", "VfxDrumCore" },
	start = function(scene: Kit.Scene, cast: Cast)
		local at, k = cast.ground, cast.size
		local R = 11 * k
		local strands = if scene.detail >= 3 then 6 elseif scene.detail == 2 then 4 else 2
		local look = cast.look()
		return function(t: number): boolean
			look = look:Lerp(cast.look(), min(1, 5 * scene.dt))
			at += look * (12 * scene.dt) -- cùng tốc độ với server
			local alive = smooth(t, 0, 0.15) * (1 - smooth(t, 2.35, 2.75))
			local grow = outCubic(min(1, t / 0.35))
			local lean = look * 2.2 -- đỉnh vòi nghiêng về sau vì đang lao tới
			for i = 1, strands do
				for j = 1, 14 do
					local h = 1 - (j - 1) / 13
					local a = 9 * t + h * 5.4 + i * tau / strands
					local r = (1.4 + (R * 0.62 - 1.4) * h ^ 1.6) * (1 + 0.08 * sin(9 * t - 6 * h + i))
					local radial = Vector3.new(cos(a), 0, sin(a))
					local q = at - lean * (h * h) + radial * r + UP * (22 * k * grow * h + 0.2)
					PX[j], PY[j], PZ[j] = q.X, q.Y, q.Z
					NX[j], NY[j], NZ[j] = radial.X, 0, radial.Z
				end
				scene.strand("w" .. i, "VfxAuSilk", 14, 1 - 0.72 * alive, if i % 2 == 0 then { 1.1, 0.6, 1.1 } else { 0.7, 0.85, 1 }, 1.5) -- gió xen tím sét
			end
			-- sét chạy dọc lõi vòi
			for i = 1, if scene.detail >= 2 then 2 else 1 do
				local epoch = floor(t / 0.09 + i * 0.5)
				for j = 1, 14 do
					local h = 1 - (j - 1) / 13
					local q = at - lean * (h * h) + UP * (21 * k * grow * h) + Vector3.new(hash(j, epoch) - 0.5, 0, hash(epoch, j) - 0.5) * (1.5 + 3.5 * h)
					PX[j], PY[j], PZ[j] = q.X, q.Y, q.Z
					NX[j], NY[j], NZ[j] = 0, 0, 1
				end
				scene.strand("z" .. i, "VfxAuZig", 14, 1 - 0.9 * alive, PLAIN, 1.6)
			end
			scene.disc("sig", "VfxAuSigilWind", at, FLAT_A, FLAT_B, R * grow, -2.4 * t, 1 - 0.65 * alive)
			scene.put("drum", "VfxDrumCore", 0, at.X, at.Y + 0.1, at.Z, 0, 0, 5 * t, k, k, k, 1 - alive, 0.95, 0.8, 1)
			if t < 2.35 then
				local a = 11 * t
				scene.spark(at + Vector3.new(cos(a), 0.2, sin(a)) * 3, Vector3.new(-sin(a), 0.9, cos(a)), 2, 24, 15)
				scene.puff(at + Vector3.new(cos(a), 0.2, sin(a)) * 4, UP, 0.5, 6, 60)
			end
			scene.glow(at + UP * 6, alive)
			return t < 2.75
		end
	end,
}

Fusion.Resonance = {
	meshes = { "VfxAuFlame", "VfxAuSilk", "VfxAuMist", "VfxAuZig", "VfxDrumCore", "VfxDrumDots" },
	start = function(scene: Kit.Scene, cast: Cast)
		local g, k = cast.ground, cast.size
		local R = 14 * k
		local rays = if scene.detail >= 3 then 10 elseif scene.detail == 2 then 7 else 4
		local veil = AuraChoreo.VEIL[scene.element]
		local burst = false
		return function(t: number): boolean
			-- hai vòng khí cùng hệ nối nhau bung ra: vòng sau vọng lại vòng trước
			for ring = 0, if scene.detail >= 2 then 1 else 0 do
				local lt = t - ring * 0.18
				local out = outCubic(span(lt, 0, 0.35))
				local tail = smooth(lt, 0.15, 0.6)
				if lt > 0 and tail < 0.98 then
					for i = 1, rays do
						local a0 = i * tau / rays + ring * pi / rays
						for j = 1, 14 do
							local s = 1 - (j - 1) / 13
							local u = tail + (out - tail) * s
							local a = a0 + 0.9 * u
							local d = Vector3.new(cos(a), 0, sin(a))
							local q = g + d * (R * u) + UP * (0.5 + (4 - 2 * ring) * sin(pi * min(1, u)))
							PX[j], PY[j], PZ[j] = q.X, q.Y, q.Z
							NX[j], NY[j], NZ[j] = -d.Z, 0, d.X
						end
						scene.strand("r" .. ring .. "_" .. i, veil, 14, 0.15 + 0.85 * smooth(lt, 0.25, 0.6))
					end
				end
			end
			local fade = 1 - smooth(t, 0.4, 0.8)
			scene.put("c", "VfxDrumCore", 0, g.X, g.Y, g.Z, 0, 0, 4 * t, 1.4 * k, 1.4 * k, 1.4 * k, 1 - fade, 1, 1, 1)
			scene.put("d", "VfxDrumDots", 0, g.X, g.Y + 0.03, g.Z, 0, 0, -3 * t, 1.4 * k, 1.4 * k, 1.4 * k, 1 - fade, 1, 1, 1)
			if not burst then
				burst = true
				scene.spark(g + UP, UP, 34, 40, 75)
				scene.puff(g + UP, UP, 8, 12, 80)
			end
			scene.glow(g + UP * 3, fade)
			return t < 0.85
		end
	end,
}

return Fusion
