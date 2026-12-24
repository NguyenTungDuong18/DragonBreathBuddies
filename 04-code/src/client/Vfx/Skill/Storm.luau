--!strict
--!native
--!optimize 2
-- Chiêu Sét. Tia Xích: sét gấp khúc nối thật giữa các mục tiêu, mỗi mục tiêu bị khóa bằng hai vòng. Sấm Bước: dịch chuyển, để lại bóng trống hội, nổ hai đầu.
local AuraChoreo = require(script.Parent.Parent.AuraChoreo)
local Kit = require(script.Parent.Kit)

local PTS = AuraChoreo.points
local PX, PY, PZ, NX, NY, NZ = PTS[1], PTS[2], PTS[3], PTS[4], PTS[5], PTS[6]
local smooth, span, hash, outCubic = Kit.smooth, Kit.span, Kit.hash, Kit.outCubic
local sin, cos, pi, tau, min, floor = math.sin, math.cos, math.pi, math.pi * 2, math.min, math.floor

local Storm = {}

-- tia sét gấp khúc từ a tới b (b là đầu bay): các khớp trượt êm sang dáng mới mỗi ~0,07 giây, không tắt bật nên không chớp
local function bolt(scene: Kit.Scene, slot: string, mesh: string, n: number, a: Vector3, b: Vector3, amp: number, id: number, t: number, tr: number, soft: boolean, bow: number)
	local axis = b - a
	local len = axis.Magnitude
	if len < 0.2 then
		return
	end
	local f = axis / len
	local side, lift = Kit.basis(f)
	local clock = t / 0.07 + id * 0.37
	local epoch = floor(clock)
	local mix = clock - epoch
	mix = mix * mix * (3 - 2 * mix)
	for i = 1, n do
		local s = (i - 1) / (n - 1) -- 0 ở đầu bay
		local edge = min(1, 5 * s + 0.2, 5 * (1 - s) + 0.2)
		local n0, n1 = hash(i + id * 13, epoch), hash(i + id * 13, epoch + 1)
		local r = amp * edge * (0.4 + 0.9 * (n0 + (n1 - n0) * mix))
		local ang = id * 2.1 + 2.9 * s + (if i % 2 == 0 then pi else 0) + 1.5 * (hash(i, epoch + id) - 0.5)
		local q = b - f * (s * len) + (side * cos(ang) + lift * sin(ang)) * r + Vector3.yAxis * (bow * sin(pi * s)) -- vồng lên khỏi đầu quái
		PX[i], PY[i], PZ[i] = q.X, q.Y, q.Z
		local nrm = side * cos(ang + 1.2) + lift * sin(ang + 1.2)
		NX[i], NY[i], NZ[i] = nrm.X, nrm.Y, nrm.Z
	end
	if soft then
		scene.strand(slot, mesh, n, tr)
	else
		Kit.chain(n, 0.2, 1, 0.1)
		local m = (n + 1) // 2
		scene.skin(slot, mesh, PX[m], PY[m], PZ[m], 1.7, if tr < 0.6 then 0 else 1, 1, 1, 1, n)
	end
end

Storm.StormChain = {
	element = "Storm",
	meshes = { "VfxBolt", "VfxAuZig", "VfxHoop", "VfxOrb" },
	start = function(scene: Kit.Scene, P: { [string]: number })
		local ctx = scene.ctx
		local origin = ctx.origin
		local dir, dist = Kit.aimFrom(origin, ctx.aim, P.range)
		local right, up = Kit.basis(dir)
		local gather, step = P.windup or 0.06, P.step
		-- đường xích: nguồn rồi từng mục tiêu gần nhất trong tầm nhảy (không có mục tiêu thì bắn thẳng một tia)
		local points: { Vector3 } = { origin + dir * 1.4 }
		local pool = scene.targets()
		local cur = origin
		for hop = 1, P.hops do
			local best, bi, limit = math.huge, 0, if hop == 1 then P.range else P.jump
			for i, p in pool do
				local d = (p - cur).Magnitude
				if d < best and d <= limit then
					best, bi = d, i
				end
			end
			if bi == 0 then
				break
			end
			cur = pool[bi]
			table.insert(points, cur)
			table.remove(pool, bi)
		end
		local aimless = #points == 1
		if aimless then
			points[2] = origin + dir * dist
		end
		local links = #points - 1
		local tLast = gather + links * step
		local tEnd = tLast + 0.4
		local struck: { [number]: boolean } = {}

		return function(t: number): boolean
			if t >= tEnd then
				return false
			end
			points[1] = scene.mouth() + dir * 1.4
			local fade = 1 - smooth(t, tLast + 0.15, tEnd)
			if t < gather then
				local m = points[1]
				scene.spark(m, dir, 3, 14, 70)
				scene.glow(m, 0.6)
			end
			for k = 1, links do
				local lt = t - (gather + (k - 1) * step)
				if lt > 0 then
					local a, b = points[k], points[k + 1]
					local g = outCubic(min(1, lt / step))
					local head = a:Lerp(b, g)
					local bow = if k == 1 then 0.5 else 3.2 * g
					bolt(scene, "bolt" .. k, "VfxBolt", 10, a, head, 0.9, k, t, 1 - fade, false, bow)
					bolt(scene, "zig" .. k, "VfxAuZig", 14, a, head, 1.3, k + 7, t, 1 - 0.7 * fade, true, bow)
					if lt >= step and not struck[k] then
						struck[k] = true
						scene.spark(b, up, 7, 22, 70)
						scene.puff(b, up, 2, 5, 70)
					end
				end
			end
			-- mỗi mục tiêu bị khóa bằng hai vòng chéo nhau
			for k = 2, links + 1 do
				local lt = t - (gather + (k - 2) * step) - step
				if lt > 0 and not (aimless and k == links + 1) then
					local p = points[k]
					local vis = smooth(lt, 0, 0.05) * fade
					local spin = lt * 6 + k
					scene.solid("ringA" .. k, "VfxHoop", p, Vector3.yAxis, right, spin, 2.2, 2.2, 2.2, 1 - vis)
					scene.solid("ringB" .. k, "VfxHoop", p, right, up, spin + pi / 2, 2.2, 2.2, 2.2, 1 - vis)
					if lt < 0.12 then
						scene.solid("orb" .. k, "VfxOrb", p, dir, up, spin, 1.3, 1.3, 1.3, 1 - 0.9 * (1 - lt / 0.12))
					end
					scene.glow(p, 0.8 * vis)
				end
			end
			return true
		end
	end,
}

Storm.StormStep = {
	element = "Storm",
	meshes = { "VfxBolt", "VfxAuZig", "VfxDrumCore", "VfxDrumDots", "VfxAuDrums", "VfxHit" },
	start = function(scene: Kit.Scene, P: { [string]: number })
		local ctx = scene.ctx
		local origin = ctx.origin
		local dir, dist = Kit.aimFrom(origin, ctx.aim, P.range)
		local flat = Vector3.new(dir.X, 0, dir.Z)
		flat = if flat.Magnitude > 0.01 then flat.Unit else -Vector3.zAxis
		local right = flat:Cross(Vector3.yAxis)
		local dest = origin + flat * dist
		local gy0, gy1 = Kit.ground(origin), Kit.ground(dest)
		local g0 = Vector3.new(origin.X, gy0, origin.Z)
		local g1 = Vector3.new(dest.X, gy1, dest.Z)
		local delay = P.delay
		local s = P.radius / 8 -- hai mặt trống tự nhiên 16 stud
		local tEnd = delay + 0.9
		local blasted = false

		return function(t: number): boolean
			if t >= tEnd then
				return false
			end
			local u = (t - delay) / 0.75
			-- tụ: mặt trống hiện dưới chân, điện dồn lên
			if t < delay then
				local k = t / delay
				scene.put("d0c", "VfxDrumCore", 0, g0.X, g0.Y, g0.Z, 0, 0, t * 5, s, s, s, 1 - 0.8 * k, 1, 1, 1)
				scene.spark(g0 + Vector3.new(0, 0.5, 0), Vector3.yAxis, 3, 14, 40)
				scene.glow(g0 + Vector3.new(0, 2, 0), k)
				return true
			end
			if not blasted then
				blasted = true
				for _, g in { g0, g1 } do
					scene.spark(g + Vector3.new(0, 0.6, 0), Vector3.yAxis, 12, 28, 75)
					scene.puff(g + Vector3.new(0, 1, 0), Vector3.yAxis, 5, 8, 80)
					for k = 1, 5 do
						local a = k / 5 * tau
						scene.spark(g + Vector3.new(0, 0.4, 0), Vector3.new(cos(a), 0.1, sin(a)), 4, 28, 10)
					end
				end
			end
			local fadeOut = 1 - span(u, 0.35, 1)
			-- nổ hai đầu: trống hiện ở cả chỗ đi và chỗ đến
			for i, g in { g0, g1 } do
				local on = smooth(u, 0, 0.05) * fadeOut
				scene.put("c" .. i, "VfxDrumCore", 0, g.X, g.Y, g.Z, 0, 0, t * 5 * (if i == 1 then 1 else -1), s, s, s, 1 - on, 1, 1, 1)
				scene.put("o" .. i, "VfxDrumDots", 0, g.X, g.Y + 0.03, g.Z, 0, 0, -t * 3 * (if i == 1 then 1 else -1), s, s, s, 1 - on * smooth(u, 0.03, 0.1), 1, 1, 1)
			end
			-- vệt sét dọc đường dịch chuyển
			local streak = 1 - span(u, 0.05, 0.4)
			if streak > 0.02 then
				local a, b = g0 + Vector3.new(0, 3, 0), g1 + Vector3.new(0, 3, 0)
				bolt(scene, "s1", "VfxBolt", 10, a, b, 1.2, 1, t, 1 - streak, false, 1)
				bolt(scene, "s2", "VfxAuZig", 14, a, b, 1.8, 5, t, 1 - 0.8 * streak, true, 1)
			end
			-- bóng trống hội ở chỗ cũ: cung bảy trống đứng, mờ dần
			local ghost = 1 - span(u, 0, 0.8)
			if ghost > 0.02 then
				scene.disc("ghost", "VfxAuDrums", g0 + Vector3.new(0, 3.2, 0), right, Vector3.yAxis, 5.5, 0, 1 - 0.9 * ghost)
			end
			if u < 0.12 and scene.flash() then
				scene.put("f1", "VfxHit", 1, g1.X, g1.Y + 2.5, g1.Z, 2, 0.3, 0, s, s, s, 0, 1, 1, 1)
			end
			scene.glow(g1 + Vector3.new(0, 3, 0), fadeOut)
			return true
		end
	end,
}

return Storm
