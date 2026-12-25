--!strict
--!native
--!optimize 2
-- Chiêu Băng. Giáo Băng: sương kết thành ngọn giáo pha lê xuyên thẳng, vỡ vụn. Vườn Băng: mặt đất đóng băng, cụm tinh thể trồi thành sóng rồi vỡ.
local Kit = require(script.Parent.Kit)

local smooth, span, hash, outCubic = Kit.smooth, Kit.span, Kit.hash, Kit.outCubic
local sin, cos, tau, min, max = math.sin, math.cos, math.pi * 2, math.min, math.max
local UP = Vector3.yAxis
local hex = Color3.fromHex
local COLD, WHITE = hex("BFEAFF"), Color3.new(1, 1, 1)
local CLEAR = 0.12 -- băng hơi trong

local Ice = {}

Ice.IceLance = {
	element = "Ice",
	meshes = { "VfxCrystal" },
	start = function(scene: Kit.Scene, P: { [string]: number })
		local ctx = scene.ctx
		local origin = ctx.origin
		local dir = Kit.aimFrom(origin, ctx.aim, P.range)
		local right, up = Kit.basis(dir)
		local gather, fly = P.windup or 0.18, P.range / P.speed
		local w = P.width * 0.6
		local hits = scene.hits(origin, dir, P.range + 4)
		local ended = false
		local tEnd = gather + fly + 0.45

		return function(t: number): boolean
			if t >= tEnd then
				return false
			end
			local dt = scene.dt
			local lt = t - gather
			if lt < 0 then -- tụ: hơi lạnh hút vào, mảnh pha lê xếp thành giáo
				local k = outCubic(t / gather)
				local m = scene.mouth() + dir * 2.4
				for i = 1, 3 do
					local a = i * tau / 3 + 5 * t
					local out = right * cos(a) + up * sin(a)
					scene.solid("g" .. i, "VfxCrystal", m + out * (3.6 * (1 - k) + 0.25), dir, up, a, w * 0.6, w * 0.6, w * 0.7, CLEAR)
					scene.puff(m + out * 3, -out, 26 * dt, 12, 10, 0.4)
				end
				scene.core(m, dir, 50 * dt, 1, 180, 1.2 * k)
				scene.glow(m, 0.8 * k)
				return true
			end
			local d = min(P.range, 2.4 + P.speed * lt)
			local pos = origin + dir * d
			local flying = lt < fly
			if flying then
				scene.solid("spear", "VfxCrystal", pos, dir, up, lt * 7, w, w, w * 1.25, 0.05)
				for k = 1, 2 do
					local a = 14 * lt + k * tau / 2
					scene.solid("sat" .. k, "VfxCrystal", pos - dir * (2.2 + k * 0.6) + (right * cos(a) + up * sin(a)) * 1.3, dir, up, a, w * 0.34, w * 0.34, w * 0.5, CLEAR)
				end
				local back = pos - dir * (P.speed * dt * 0.5 + 1.4)
				for _ = 1, 3 do
					scene.body(back - dir * P.speed * dt * scene.rng:NextNumber(), -dir, 60 * dt, 6, 50, 0.8)
				end
				scene.puff(back, UP, 40 * dt, 3, 90, 0.7)
				scene.spark(back, -dir, 60 * dt, 10, 50, 0.8)
				scene.emit("IceGlint", back, -dir, 60 * dt, 6, 90)
				for _ = 1, 2 do -- băng tự sáng từ trong lòng: trong rừng tối vẫn đọc ra ngọn giáo
					scene.emit("IceHalo", pos + dir * (3.6 * scene.rng:NextNumber() - 2), dir, 60 * dt, P.speed * 0.9, 2, 0.6)
				end
				scene.core(pos, dir, 80 * dt, P.speed * 0.85, 3, 1.6)
			end
			-- vệt lạnh nằm lại dọc đường bay
			local fade = 1 - smooth(lt, fly * 0.7, fly + 0.4)
			scene.flow("wake", pos - dir * 1.2, origin + dir * (d * 0.8 * smooth(lt, 0.08, fly + 0.3)), 3.4, 1.6, 0.65 * fade, COLD, t * 3)
			scene.strike(hits, d, function(p)
				scene.body(p, dir, 6, 14, 70, 0.75)
				scene.spark(p, dir + UP * 0.6, 14, 24, 55)
				scene.emit("IceGlint", p, UP, 8, 9, 180)
			end)
			if not flying and not ended then -- giáo vỡ
				ended = true
				scene.spark(pos, dir + UP * 0.3, 44, 30, 75, 1.6)
				scene.body(pos, dir, 12, 17, 90, 1.1)
				scene.puff(pos, UP, 6, 6, 90, 0.9)
				if scene.flash() then
					scene.soft.emit("IceFlash", pos, dir, 1, 0.1, 0, 0.9, true)
				end
			end
			scene.glow(pos, 0.9 * fade)
			return true
		end
	end,
}

-- cụm băng theo độ chi tiết: { bán kính vòng / R, số cụm, cỡ }
local BEDS: { [number]: { { number } } } = {
	[0] = { { 0.5, 3, 0.8 } },
	{ { 0.5, 4, 0.85 } },
	{ { 0.38, 2, 0.6 }, { 0.8, 6, 0.95 } },
	{ { 0.34, 3, 0.6 }, { 0.6, 4, 0.8 }, { 0.88, 8, 1.05 } },
}
local FEET = { [0] = 2, 4, 6, 8 } -- số quái có băng bám chân
local SHATTER = 0.38

Ice.IceGarden = {
	element = "Ice",
	meshes = { "VfxIceCluster" },
	start = function(scene: Kit.Scene, P: { [string]: number })
		local ctx = scene.ctx
		local center = Vector3.new(ctx.origin.X, (Kit.ground(ctx.origin)), ctx.origin.Z)
		local R, delay = P.radius, P.delay
		local tBreak = delay + P.freezeTime
		local tEnd = tBreak + SHATTER
		local seed = scene.seed
		type Bud = { at: Vector3, lean: Vector3, turn: number, size: number, from: number, risen: boolean }
		local buds: { Bud } = {}
		for ring, bed in BEDS[scene.detail] do
			for i = 1, bed[2] do
				local a = (i + 0.4 * hash(i, ring)) / bed[2] * tau + ring * 0.8 + seed
				local r = bed[1] * R * (0.92 + 0.16 * hash(i, ring + 5))
				local out = Vector3.new(cos(a), 0, sin(a))
				local spot = center + out * r
				local y = Kit.ground(spot + UP * 2, 2)
				local camera = workspace.CurrentCamera
				local near = camera ~= nil and (camera.CFrame.Position - spot).Magnitude < 15 -- cụm sát ống kính thì nhỏ lại, không choán màn hình
				-- sóng chạy từ tâm ra, cụm ngoài cùng trồi xong đúng lúc đóng băng
				table.insert(buds, { at = Vector3.new(spot.X, y, spot.Z), lean = (UP + out * 0.3).Unit, turn = a * 3, size = bed[3] * (if near then 0.45 else 0.75 + 0.5 * hash(i, ring + 9)), from = r / R * (delay - 0.13), risen = false })
			end
		end
		local feet: { Vector3 } = {}
		local frozen, broken = false, false

		return function(t: number): boolean
			if t >= tEnd then
				return false
			end
			local dt = scene.dt
			local shatter = max(0, t - tBreak)
			local alive = smooth(t, 0, 0.12) * (1 - smooth(shatter, 0, SHATTER))
			local spread = outCubic(span(t, 0, delay))
			-- mặt đất đóng băng lan ra, hoa văn trống in mờ dưới lớp băng
			scene.flat("ice", "Frost", center + UP * 0.03, R * (0.12 + 0.98 * spread), seed, 0.9 * alive, WHITE, 0.12)
			scene.flat("drum", "Drum", center + UP * 0.07, R * 0.8 * spread, 0.25 * t, 0.3 * alive, COLD)
			if t < delay then -- sóng lạnh chạy sát đất
				for _ = 1, 3 do
					local a = scene.rng:NextNumber() * tau
					local out = Vector3.new(cos(a), 0, sin(a))
					scene.body(center + out * R * spread * 0.8 + UP * 0.8, out, 60 * dt, 18, 20, 0.9)
				end
			end
			for i, bud in buds do
				local grow = Kit.spring(t - bud.from, 15, 19) -- trồi vọt quá một chút rồi đứng lại
				if grow > 0.02 and shatter == 0 then
					local tall = 6 * bud.size
					scene.solid("b" .. i, "VfxIceCluster", bud.at - bud.lean * (tall * (1 - grow) + 0.2), Vector3.new(cos(bud.turn), 0, sin(bud.turn)), bud.lean, 0, bud.size, bud.size, bud.size, 0.05)
					if not bud.risen then
						bud.risen = true
						scene.spark(bud.at + UP * 0.5, bud.lean, 5, 20, 40)
						scene.puff(bud.at + UP * 0.5, UP, 2, 7, 70, 0.7 * bud.size)
					end
				end
			end
			if t >= delay and not frozen then
				frozen = true
				for _, p in scene.targets() do
					if #feet < FEET[scene.detail] and Vector3.new(p.X - center.X, 0, p.Z - center.Z).Magnitude <= R + 1 then
						table.insert(feet, Vector3.new(p.X, (Kit.ground(p)), p.Z))
					end
				end
				scene.burst(center, R)
				for k = 1, 10 do
					local a = k / 10 * tau + seed
					scene.spark(center + UP * 0.8, Vector3.new(cos(a), 0.18, sin(a)), 3, R * 2, 8)
				end
			end
			-- băng khóa chân quái
			for i, at in feet do
				if shatter == 0 then
					local rise = smooth(t, delay, delay + 0.12)
					for k = 1, 3 do
						local a = k * tau / 3 + i
						local out = Vector3.new(cos(a), 0, sin(a))
						scene.solid("f" .. i .. "_" .. k, "VfxIceCluster", at + out * 1.1 - UP * (1.6 * (1 - rise) + 0.1), out, (UP + out * 0.35).Unit, 0, 0.36, 0.3, 0.36, 0.05)
					end
				end
			end
			if shatter > 0 and not broken then
				broken = true
				for _, bud in buds do
					scene.spark(bud.at + UP * 2 * bud.size, UP, 9, 22, 75, 1.3)
					scene.puff(bud.at + UP * 1.4, UP, 2, 6, 80, bud.size)
				end
				for _, at in feet do
					scene.spark(at + UP * 0.8, UP, 7, 16, 80)
				end
			elseif frozen and not broken then -- sương là là, bụi băng lấp lánh
				local a, r = scene.rng:NextNumber() * tau, scene.rng:NextNumber() ^ 0.5 * R
				local at = center + Vector3.new(cos(a) * r, 0.8, sin(a) * r)
				scene.emit("IceGlint", at + UP * 3 * scene.rng:NextNumber(), UP, 40 * dt, 1.5, 90)
				scene.puff(at, Vector3.new(-sin(a), 0.1, cos(a)), 9 * dt, 3, 20, 0.8)
			end
			scene.glow(center + UP * 3, 0.9 * alive * smooth(t, 0, delay), 30)
			return true
		end
	end,
}

return Ice
