--!strict
--!native
--!optimize 2
-- Chiêu Băng. Giáo Băng: mảnh pha lê bay vào hợp thành giáo xuyên thẳng. Vườn Băng: hoa băng nhiều cánh nở thành sóng từ tâm ra, khóa chân quái rồi vỡ.
local AuraChoreo = require(script.Parent.Parent.AuraChoreo)
local Kit = require(script.Parent.Kit)

local PTS = AuraChoreo.points
local PX, PY, PZ, NX, NY, NZ = PTS[1], PTS[2], PTS[3], PTS[4], PTS[5], PTS[6]
local smooth, span, hash, outCubic = Kit.smooth, Kit.span, Kit.hash, Kit.outCubic
local sin, cos, tau, min, max = math.sin, math.cos, math.pi * 2, math.min, math.max

local Ice = {}
local FLAT_A, FLAT_B = Vector3.xAxis, -Vector3.zAxis
local ICE_PLAIN = { 0.88, 0.96, 1 }
local SATELLITES = { [0] = 0, 0, 2, 3 }

Ice.IceLance = {
	element = "Ice",
	meshes = { "VfxShard", "VfxAuMist", "VfxFlake" },
	start = function(scene: Kit.Scene, P: { [string]: number })
		local ctx = scene.ctx
		local origin = ctx.origin
		local dir = Kit.aimFrom(origin, ctx.aim, P.range)
		local right, up = Kit.basis(dir)
		local gather, fly = P.windup or 0.18, P.range / P.speed
		local w = P.width * 0.5
		local hits: { { number } } = {}
		for _, p in scene.targets() do
			local along = (p - origin):Dot(dir)
			if along > 0 and along < P.range + 4 then
				table.insert(hits, { along, p.X, p.Y, p.Z, -1 })
			end
		end
		local ended = false
		local tEnd = gather + fly + 0.5

		return function(t: number): boolean
			if t >= tEnd then
				return false
			end
			local lt = t - gather
			if lt < 0 then
				-- tụ: bốn mảnh pha lê từ bốn phía bay vào xếp thẳng hàng
				local k = outCubic(t / gather)
				local m = scene.mouth() + dir * 2.2
				for i = 1, 4 do
					local a = i * tau / 4 + 0.6
					local at = m + (right * cos(a) + up * sin(a)) * (4.5 * (1 - k)) - dir * (i - 2.5) * 1.1 * k
					scene.solid("g" .. i, "VfxShard", at, dir, up, a, w, w, w * 1.6, 1 - smooth(t / gather, 0, 0.3) * (1 - smooth(t / gather, 0.85, 1)))
				end
				scene.glow(m, k * 0.6)
				return true
			end
			local d = min(P.range, 2.2 + P.speed * lt)
			local pos = origin + dir * d
			local vis = 1 - smooth(lt, fly, fly + 0.1)
			scene.solid("spear", "VfxShard", pos, dir, up, lt * 5, w * 1.5, w * 1.5, w * 2.8, if vis > 0.5 then 0 else 1)
			-- vệt sương nằm lại dọc đường giáo bay, gốc tan dần theo mũi
			local rear = d * 0.75 * smooth(lt, 0.1, fly + 0.35)
			for j = 1, 14 do
				local s = (j - 1) / 13
				local a = 2.2 * lt
				local q = pos - dir * (1.5 + s * max(2, d - rear)) + up * (0.5 * s) + (right * cos(a) + up * sin(a)) * (0.5 * s * sin(9 * lt - s * 6))
				PX[j], PY[j], PZ[j] = q.X, q.Y, q.Z
				local n = right * cos(a * 1.7) + up * sin(a * 1.7)
				NX[j], NY[j], NZ[j] = n.X, n.Y, n.Z
			end
			scene.strand("mist", "VfxAuMist", 14, 0.25 + 0.75 * smooth(lt, fly, fly + 0.4))
			for k = 1, SATELLITES[scene.detail] do
				local a = 12 * lt + k * tau / 3
				local at = pos - dir * (1.8 + k * 0.7) + (right * cos(a) + up * sin(a)) * 1.7
				scene.solid("sat" .. k, "VfxShard", at, dir, up, a, w * 0.35, w * 0.35, w * 0.7, 1 - vis * 0.9)
			end
			scene.spark(pos - dir * 1.2, -dir, 2, 6, 40)
			scene.puff(pos - dir * 3, -dir, 0.4, 3, 45)
			for h, hit in hits do
				local p = Vector3.new(hit[2], hit[3], hit[4])
				if hit[5] < 0 and d >= hit[1] then
					hit[5] = lt
					scene.spark(p, up, 7, 18, 65)
					scene.puff(p, up, 3, 5, 60)
				end
				local age = lt - hit[5]
				if hit[5] >= 0 and age < 0.45 then
					local a = 1 - span(age, 0.1, 0.45)
					scene.put("flake" .. h, "VfxFlake", 1, p.X, p.Y + 1.5, p.Z, 1.5, age * 5, 0, 1.6, 1.6, 1.6, 1 - a * smooth(age, 0, 0.06), 1, 1, 1)
				end
			end
			if lt >= fly and not ended then
				ended = true
				scene.spark(pos, dir, 22, 20, 80)
				scene.puff(pos, dir, 4, 6, 70)
			end
			scene.glow(pos, 0.5 * vis)
			return true
		end
	end,
}

-- Hoa băng VfxIceBloom: 5 cánh, mỗi cánh một xương ở gốc. Cánh 1 đứng giữa, bốn cánh sau xòe quanh.
local PETAL_TILT = { 0.08, 0.46, 0.55, 0.78, 0.86 }
local PETAL_TURN = { 0, 0.3, 3.5, 1.9, 5.1 }
local PETAL_LONG = { 4.4, 3.3, 2.9, 2.3, 2.0 }
-- grow: 0 còn dưới đất, 1 đã nở. shatter: số giây kể từ lúc vỡ (0 = chưa)
local function bloom(scene: Kit.Scene, slot: string, base: Vector3, turn: number, size: number, grow: number, shatter: number, tr: number)
	local B = Kit.bones
	for i = 1, 5 do
		local a = turn + PETAL_TURN[i]
		local out = Vector3.new(cos(a), 0, sin(a))
		local side = Vector3.new(-out.Z, 0, out.X)
		local tilt = PETAL_TILT[i] * min(1.1, grow) + shatter * (3 + i) -- nụ khép, vừa trồi vừa xòe
		local up = Vector3.yAxis * cos(tilt) + out * sin(tilt)
		local back = side:Cross(up)
		local at = base + up * (PETAL_LONG[i] * size * (grow - 1)) + out * (0.22 * size * grow + shatter * (5 + i)) + Vector3.yAxis * (shatter * 7 - 34 * shatter * shatter)
		local o = (i - 1) * 12
		B[o + 1], B[o + 2], B[o + 3] = at.X, at.Y, at.Z
		B[o + 4], B[o + 5], B[o + 6] = side.X, up.X, back.X
		B[o + 7], B[o + 8], B[o + 9] = side.Y, up.Y, back.Y
		B[o + 10], B[o + 11], B[o + 12] = side.Z, up.Z, back.Z
	end
	scene.skin(slot, "VfxIceBloom", base.X, base.Y + 1.5, base.Z, size, tr, 0.88, 0.96, 1, 5)
end

-- cụm hoa theo chất lượng: { bán kính vòng / R, số cụm, cỡ }
local BEDS: { [number]: { { number } } } = {
	[0] = { { 0.5, 3, 1 } },
	{ { 0.5, 4, 1 } },
	{ { 0.4, 2, 0.8 }, { 0.78, 5, 1.1 } },
	{ { 0.38, 3, 0.8 }, { 0.8, 6, 1.2 } },
}
local FEET = { [0] = 2, 4, 6, 8 } -- số quái có băng bám chân
local SHATTER = 0.38

Ice.IceGarden = {
	element = "Ice",
	meshes = { "VfxIceBloom", "VfxIceFoot", "VfxAuSigilIce", "VfxFlake" },
	start = function(scene: Kit.Scene, P: { [string]: number })
		local ctx = scene.ctx
		local center = Vector3.new(ctx.origin.X, (Kit.ground(ctx.origin)), ctx.origin.Z)
		local R, delay = P.radius, P.delay
		local tBreak = delay + P.freezeTime
		local tEnd = tBreak + SHATTER
		local seed = scene.seed
		type Bud = { at: Vector3, turn: number, size: number, from: number }
		local buds: { Bud } = {}
		for ring, bed in BEDS[scene.detail] do
			for i = 1, bed[2] do
				local a = (i + 0.35 * hash(i, ring)) / bed[2] * tau + ring * 0.8 + seed
				local r = bed[1] * R * (0.92 + 0.16 * hash(i, ring + 5))
				local spot = center + Vector3.new(cos(a) * r, 0, sin(a) * r)
				local y = Kit.ground(spot + Vector3.new(0, 2, 0), 2)
				local camera = workspace.CurrentCamera
				local near = camera ~= nil and (camera.CFrame.Position - spot).Magnitude < 15 -- cụm sát ống kính thì nhỏ lại, không choán màn hình
				-- sóng chạy từ tâm ra, cụm ngoài cùng nở xong đúng lúc đóng băng
				table.insert(buds, { at = Vector3.new(spot.X, y - 0.25, spot.Z), turn = a, size = bed[3] * (if near then 0.5 elseif i % 2 == 0 then 0.85 else 1.1), from = r / R * (delay - 0.13) })
			end
		end
		local feet: { Vector3 } = {}
		local frozen, broken, popOk = false, false, false

		return function(t: number): boolean
			if t >= tEnd then
				return false
			end
			local shatter = max(0, t - tBreak)
			local melt = smooth(shatter, 0, SHATTER)
			scene.disc("ground", "VfxAuSigilIce", center + Vector3.new(0, 0.1, 0), FLAT_A, FLAT_B, R * (0.15 + 0.85 * outCubic(span(t, 0, delay))), t * 0.7, 1 - 0.7 * smooth(t, 0, 0.12) * (1 - melt))
			for i, bud in buds do
				local grow = Kit.spring(t - bud.from, 13, 17) -- trồi vọt quá một chút rồi đứng lại
				if grow > 0.02 then
					bloom(scene, "b" .. i, bud.at, bud.turn, bud.size, grow, shatter, smooth(shatter, 0.2, SHATTER))
				end
			end
			if t >= delay and not frozen then
				frozen = true
				for _, p in scene.targets() do
					if #feet < FEET[scene.detail] and Vector3.new(p.X - center.X, 0, p.Z - center.Z).Magnitude <= R + 1 then
						table.insert(feet, Vector3.new(p.X, (Kit.ground(p)), p.Z))
					end
				end
				for k = 1, 10 do
					local a = k / 10 * tau + seed
					scene.spark(center + Vector3.new(0, 0.8, 0), Vector3.new(cos(a), 0.12, sin(a)), 3, R * 1.6, 8)
				end
				popOk = scene.flash()
			end
			if popOk and t < delay + 0.12 then
				scene.put("pop", "VfxFlake", 1, center.X, center.Y + 2.5, center.Z, 3, t * 9, 0, 3, 3, 3, 0.1, 1, 1, 1)
			end
			-- lớp băng mỏng khóa chân quái: trồi lên lúc đóng băng, vỡ thì chìm xuống
			for i, at in feet do
				local y = 1.1 * (smooth(t, delay, delay + 0.12) - 1 - smooth(shatter, 0, 0.16))
				scene.solid("ice" .. i, "VfxIceFoot", at + Vector3.new(0, y, 0), Vector3.new(cos(i * 2.4), 0, sin(i * 2.4)), Vector3.yAxis, 0, 1, 1, 1, 0, ICE_PLAIN)
			end
			if shatter > 0 and not broken then
				broken = true
				for _, bud in buds do
					scene.spark(bud.at + Vector3.new(0, 2, 0), Vector3.yAxis, 5, 15, 75)
				end
				for _, at in feet do
					scene.spark(at + Vector3.new(0, 0.6, 0), Vector3.yAxis, 4, 12, 80)
				end
			elseif frozen and not broken then
				local a, r = scene.rng:NextNumber() * tau, scene.rng:NextNumber() * R
				scene.spark(center + Vector3.new(cos(a) * r, 1.5 + scene.rng:NextNumber() * 3, sin(a) * r), Vector3.yAxis, 0.35, 2.5, 40)
			end
			scene.glow(center + Vector3.new(0, 3, 0), 0.5 * smooth(t, 0, delay) * (1 - melt))
			return true
		end
	end,
}

return Ice
