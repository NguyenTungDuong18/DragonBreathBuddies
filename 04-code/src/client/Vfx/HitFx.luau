--!strict
--!native
--!optimize 2
-- HitFx: phản hồi đòn đánh. Tất cả rất ngắn, chạy chung một Stage, gọi 20 lần mỗi giây vẫn rẻ.
--   hit(element, position, normal, "Breath"|"Skill"|"Fusion", { quality, reduced, strong })   tia theo hệ, 0,18 giây
--   purify(position, height, { quality, reduced, toward })   quái tan thành đom đóm và vảy vàng, bay cong về người hạ
--       toward: Vector3 hoặc hàm trả Vector3 (người hạ đang chạy thì đom đóm bay theo)
--   dash(from, to, element, opts), levelUp(getCFrame, element, opts), heal(getCFrame, opts)
local Workspace = game:GetService("Workspace")

local AuraChoreo = require(script.Parent.AuraChoreo)
local Common = require(script.Parent.Common)
local Kit = require(script.Parent.Skill.Kit)

local HitFx = {}

export type Opts = { quality: string, reduced: boolean, strong: boolean?, toward: any? }

local PTS = AuraChoreo.points
local PX, PY, PZ, NX, NY, NZ = PTS[1], PTS[2], PTS[3], PTS[4], PTS[5], PTS[6]
local sin, cos, pi, tau, min, max, floor = math.sin, math.cos, math.pi, math.pi * 2, math.min, math.max, math.floor
local smooth, span, hash, outCubic = Kit.smooth, Kit.span, Kit.hash, Kit.outCubic
local up = Vector3.yAxis
local random = Random.new()

----------------------------------------------------------------- trúng đòn
local HIT_TIME = 0.18
-- len: chiều dài tia (nhỏ hơn thân quái), size: độ mập của mesh, rays: số tia ở mức Cao, sparks: hạt
local KIND: { [string]: { len: number, size: number, rays: number, sparks: number } } = {
	Breath = { len = 1.9, size = 0.7, rays = 3, sparks = 3 },
	Skill = { len = 3.2, size = 1.1, rays = 5, sparks = 9 },
	Fusion = { len = 4.6, size = 1.5, rays = 6, sparks = 14 },
}
local MESH: { [string]: string } = { Fire = "VfxAuTongue", Wind = "VfxAuSilkS", Ice = "VfxShard", Storm = "VfxAuZigS" }
-- nhân thêm vào size: liềm gió và tia sét phải mảnh
local THIN = { Fire = 1, Wind = 0.42, Ice = 1, Storm = 0.6 } :: { [string]: number }
local MAX_SHOTS = { High = 9, Medium = 5, Light = 3, Potato = 2 } :: { [string]: number }

type Shot = { t: number, element: string, pos: Vector3, out: Vector3, seed: number, n: number, len: number, size: number, id: number }
type Rig = { part: Part, sparks: { [string]: ParticleEmitter } }
local shots: { Shot } = {}
local running = false
local rig: Rig? = nil

local function hitRig(): Rig
	local known = rig
	if known then
		return known
	end
	local part = Common.anchorPart("TrungDonHat", Vector3.new(0.4, 0.4, 0.4))
	local sparks: { [string]: ParticleEmitter } = {}
	for element, colors in Kit.PALETTE do
		local e = Instance.new("ParticleEmitter")
		e.Texture = Common.TEXTURE.spark
		e.Color = Common.steps({ colors[1], colors[2], colors[3] })
		e.Size = Common.sequence({ { 0, 0.55, 0.2 }, { 1, 0 } })
		e.Lifetime = NumberRange.new(0.18, 0.32)
		e.Speed = NumberRange.new(9, 20)
		e.SpreadAngle = Vector2.new(65, 65)
		e.EmissionDirection = Enum.NormalId.Front
		e.Drag = 3
		e.LightInfluence = 0
		e.LightEmission = 0.4
		e.Rate = 0
		e.Parent = part
		sparks[element] = e
	end
	rig = { part = part, sparks = sparks }
	return rig :: Rig
end

local function drawShot(stage: Common.Stage, s: Shot, eye: Vector3)
	local u = s.t / HIT_TIME
	local head, tail = outCubic(min(1, u * 1.5)), smooth(u, 0.2, 1) -- đầu tia phóng ra trước, gốc tia đuổi theo rồi tắt
	local tr = 0.02 + 0.58 * span(u, 0.6, 1) -- không chạm 0: từ đặc sang trong là Roblox dựng lại cả cụm mesh
	local face = eye - s.pos
	face = if face.Magnitude > 0.1 then face.Unit else Vector3.zAxis
	local right, above = Kit.basis(face)
	for i = 1, s.n do
		local a = s.seed + i * tau / s.n + 0.7 * hash(i, s.seed)
		local d = (right * cos(a) + above * sin(a) + s.out * 0.35).Unit
		local len = s.len * (0.75 + 0.5 * hash(i, s.seed + 3))
		local r0, r1 = 0.25 + len * 0.85 * tail, 0.35 + len * head
		local name = "h" .. s.id .. "_" .. i
		if s.element == "Ice" then -- mảnh băng văng thẳng, tự xoay
			local back = -d
			local x = face:Cross(back)
			x = if x.Magnitude > 1e-3 then x.Unit else right
			local spin = s.t * 14 + i
			local y = back:Cross(x)
			x, y = x * cos(spin) + y * sin(spin), y * cos(spin) - x * sin(spin)
			local at = s.pos + d * r1
			local B = Kit.bones
			B[1], B[2], B[3] = at.X, at.Y, at.Z
			B[4], B[5], B[6] = x.X, y.X, back.X
			B[7], B[8], B[9] = x.Y, y.Y, back.Y
			B[10], B[11], B[12] = x.Z, y.Z, back.Z
			if u < 0.85 then -- mesh có viền mực nên tắt gọn, không làm mờ
				stage.rigid(name, "VfxShard", s.size, s.size, s.size * 0.9, 0, 1, 1, 1)
			end
			continue
		end
		local n = if s.element == "Fire" then 5 else 8
		for j = 1, n do
			local f = 1 - (j - 1) / (n - 1) -- xương 1 là đầu nhọn
			local q: Vector3
			local normal = face
			if s.element == "Wind" then -- liềm gió quét một cung quanh điểm trúng
				local b = a + 2.6 * (tail + (head - tail) * f)
				local radial = right * cos(b) + above * sin(b)
				q = s.pos + radial * len * (0.55 + 0.35 * head)
			else
				local r = r0 + (r1 - r0) * f
				q = s.pos + d * r
				if s.element == "Fire" then -- lưỡi lửa ngóc lên
					q += up * (0.35 * len * f * f * head)
				else -- sét: mesh đã gấp khúc sẵn, cả tia đổi hướng nhẹ theo nhịp
					q += d:Cross(face) * (0.6 * len * f * (hash(i * 7, floor(s.t / 0.06)) - 0.5))
				end
			end
			PX[j], PY[j], PZ[j] = q.X, q.Y, q.Z
			NX[j], NY[j], NZ[j] = normal.X, normal.Y, normal.Z
		end
		AuraChoreo.strandBones(n)
		local m = (n + 1) // 2
		stage.skin(name, MESH[s.element], PX[m], PY[m], PZ[m], s.size, tr, 1, 1, 1, n)
	end
end

local function runShots(quality: string)
	if running then
		return
	end
	running = true
	local stage = Common.newStage("tia" .. shots[1].element .. quality)
	local tool = hitRig()
	tool.part.Parent = Common.getFolder()
	local idle = 0
	Common.run(function(dt: number): boolean
		local camera = Workspace.CurrentCamera
		local eye = if camera then camera.CFrame.Position else Vector3.new(0, 20, 0)
		stage.begin(Vector3.zero, 1)
		for i = #shots, 1, -1 do
			local s = shots[i]
			s.t += dt
			if s.t >= HIT_TIME then
				table.remove(shots, i)
			else
				drawShot(stage, s, eye)
			end
		end
		stage.finish()
		idle = if #shots == 0 then idle + dt else 0
		return idle < 1.5 -- giữ mảnh lại một chút, đang đánh dồn thì khỏi lấy ra cất vào
	end, function()
		running = false
		table.clear(shots)
		stage.destroy()
		tool.part.Parent = nil
	end)
end

function HitFx.hit(element: string, position: Vector3, normal: Vector3, kind: string, opts: Opts)
	local k = KIND[kind] or KIND.Breath
	local el = if MESH[element] then element else "Fire"
	local level = Kit.LEVEL[opts.quality] or Kit.LEVEL.Medium
	Common.need({ MESH[el] })
	local big = if opts.strong then 1.35 else 1
	local rays = max(2, floor(k.rays * (if level.detail >= 2 then 1 elseif level.detail == 1 then 0.6 else 0.4) + 0.5))
	if el == "Wind" then
		rays = min(rays, if kind == "Breath" then 2 else 3) -- liềm dài hơn tia, ít mà rõ
	end
	while #shots >= (MAX_SHOTS[opts.quality] or 5) do
		local oldest = 1 -- quá đông thì bỏ tia cũ nhất
		for i, s in shots do
			if s.t > shots[oldest].t then
				oldest = i
			end
		end
		table.remove(shots, oldest)
	end
	local id = 1 -- khe mảnh trống đầu tiên
	for _, s in shots do
		if s.id == id then
			id += 1
		end
	end
	local out = if normal.Magnitude > 0.01 then normal.Unit else up
	table.insert(shots, { t = 0, element = el, pos = position, out = out, seed = random:NextNumber(0, tau), n = rays, len = k.len * big, size = k.size * THIN[el], id = id })
	table.sort(shots, function(a: Shot, b: Shot)
		return a.id < b.id
	end)
	runShots(opts.quality)
	local tool = hitRig()
	local count = floor(k.sparks * level.fx * Kit.particles() * (if opts.reduced then 0.5 else 1) + random:NextNumber())
	if count > 0 then
		tool.part.CFrame = CFrame.lookAlong(position, out)
		tool.sparks[el]:Emit(count)
	end
end

----------------------------------------------------------------- thanh tẩy
local FLY, SCALE = Color3.fromHex("F4FFB0"), Color3.fromHex("FFC23D")
type Fly = { part: Part, trail: Trail }
local flies: { Fly } = {}

local function newFly(): Fly
	local part = Common.anchorPart("DomDom", Vector3.new(0.2, 0.2, 0.2))
	part.Shape = Enum.PartType.Ball
	part.Material = Enum.Material.Neon
	local a, b = Instance.new("Attachment"), Instance.new("Attachment")
	a.Position, b.Position = Vector3.new(0, 0.08, 0), Vector3.new(0, -0.08, 0)
	a.Parent, b.Parent = part, part
	local trail = Instance.new("Trail")
	trail.Attachment0, trail.Attachment1 = a, b
	trail.Lifetime = 0.16
	trail.FaceCamera = true
	trail.LightInfluence = 0
	trail.LightEmission = 0.6
	trail.WidthScale = Common.sequence({ { 0, 1 }, { 1, 0 } })
	trail.Transparency = Common.sequence({ { 0, 0.15 }, { 1, 1 } })
	trail.Parent = part
	return { part = part, trail = trail }
end

local FLIES = { [0] = 3, 4, 6, 8 }
local SCALES = { [0] = 0, 1, 2, 3 }

function HitFx.purify(position: Vector3, height: number, opts: Opts)
	local level = Kit.LEVEL[opts.quality] or Kit.LEVEL.Medium
	local count, scales = FLIES[level.detail], SCALES[level.detail]
	local toward = opts.toward
	local last = position + Vector3.new(0, height + 6, 0)
	local home = toward ~= nil
	local function target(): Vector3
		if type(toward) == "function" then
			local ok, found = pcall(toward)
			if ok and typeof(found) == "Vector3" then
				last = found
			end
		elseif toward then
			last = toward :: any
		end
		return last
	end
	target()
	Common.need({ "VfxPetal" })
	local stage = Common.newStage()
	local tool = hitRig()
	local seed = random:NextNumber(0, 50)
	local list: { { from: Vector3, mid: Vector3, side: Vector3, go: number, fly: Fly? } } = {}
	local away = Vector3.new(position.X - last.X, 0, position.Z - last.Z)
	away = if away.Magnitude > 0.5 then away.Unit else Vector3.zAxis
	for i = 1, count + scales do
		local a = i * 2.39996 + seed
		local out = Vector3.new(cos(a), 0, sin(a))
		local from = position + out * 0.5 + up * ((hash(i, seed) - 0.5) * height * 0.8)
		local mid = from + out * (0.8 + 1.2 * hash(i, 3)) + away * 0.8 + up * (1 + height * 0.35 * hash(i, 5))
		local fly: Fly? = nil
		if i <= count then
			local made = table.remove(flies) or newFly()
			made.part.Color = if i % 3 == 0 then SCALE else FLY
			made.trail.Color = ColorSequence.new(made.part.Color)
			made.part.CFrame = CFrame.new(from)
			made.part.Transparency = 0
			made.part.Parent = Common.getFolder()
			made.trail:Clear()
			made.trail.Enabled = true
			fly = made
		end
		list[i] = { from = from, mid = mid, side = out * (3 + 2 * hash(i, 7)) + up * 2.5, go = 0.42 + 0.26 * (i / (count + scales)), fly = fly }
	end
	local t, arrived = 0, 0
	Common.run(function(dt: number): boolean
		t += min(dt, 0.1)
		local goal = target()
		stage.begin(Vector3.zero, 1)
		for i, item in list do
			local v = (t - item.go) / 0.44
			local at: Vector3
			local gone = 0
			if v <= 0 then -- bung ra rồi lơ lửng
				at = item.from:Lerp(item.mid, outCubic(min(1, t / 0.4))) + up * (0.25 * sin(7 * t + i))
			elseif home then -- hút về theo đường cong, càng gần càng nhanh
				local k = min(1, v) ^ 2.1
				local p1 = item.mid + item.side
				at = item.mid * (1 - k) ^ 2 + p1 * (2 * k * (1 - k)) + goal * (k * k)
			else -- không có người hạ: bốc lên rồi tắt
				at = item.mid + up * (5 * v)
				gone = min(1, v)
			end
			local done = v >= 1
			local fly = item.fly
			if fly then
				fly.part.CFrame = if done then Common.hidden() else CFrame.new(at)
				fly.part.Transparency = gone
				if done and fly.trail.Enabled then
					fly.trail.Enabled = false
					arrived += 1
				end
			elseif not done then -- vảy vàng lật lấp lánh
				stage.put("s" .. i, "VfxPetal", 0, at.X, at.Y, at.Z, 9 * t + i, 5 * t, 7 * t + i * 2, 0.55, 0.55, 0.55, gone, 1.6, 1.25, 0.45)
			end
			-- nhịp hút cuối: con cuối cùng tới thì lóe một chùm vàng
			if done and i == count and arrived >= count and home then
				arrived = -1000
				tool.part.Parent = Common.getFolder()
				tool.part.CFrame = CFrame.lookAlong(goal, up)
				tool.sparks.Fire:Emit(floor(12 * level.fx * (if opts.reduced then 0.5 else 1) + 1))
			end
		end
		stage.finish()
		return t < 1.45
	end, function()
		stage.destroy()
		if not running then
			tool.part.Parent = nil
		end
		for _, item in list do
			local fly = item.fly
			if fly then
				fly.trail.Enabled = false
				fly.part.Parent = nil
				table.insert(flies, fly)
			end
		end
	end)
end

----------------------------------------------------------------- lướt
local GATE: { [string]: string } = { Fire = "VfxAuSigilFire", Wind = "VfxAuSigilWind", Ice = "VfxAuSigilIce", Storm = "VfxAuDrums" }
local DASH_TIME, DASH_END = 0.28, 0.44

local function ctxOf(position: Vector3, element: string, opts: Opts): Kit.Ctx
	return { origin = position, aim = position, element = element, quality = opts.quality, reduced = opts.reduced == true, mine = true, seed = random:NextInteger(1, 90) }
end

function HitFx.dash(from: CFrame, to: CFrame, element: string, opts: Opts)
	local el = if GATE[element] then element else "Fire"
	local a, b = from.Position, to.Position
	local path = b - a
	if path.Magnitude < 1 then
		return
	end
	local dir = path.Unit
	local right, above = Kit.basis(dir)
	local veil = AuraChoreo.VEIL[el]
	Kit.run(ctxOf(a, el, opts), {
		meshes = { veil, GATE[el] },
		start = function(scene)
			return function(t: number): boolean
				local head, tail = min(1, t / DASH_TIME), smooth(t, 0.12, DASH_END)
				-- bóng mờ ở chỗ cũ: vầng của hệ dựng theo hướng lướt, tan ngay
				scene.disc("gate", GATE[el], a, right, above, 2.6, t * 5, 0.3 + 0.7 * span(t, 0.05, 0.3))
				for k = 1, if scene.detail >= 2 then 2 else 1 do
					local lane = right * (if k == 1 then 0.9 else -0.9) + above * (if k == 1 then 0.6 else -0.7)
					for j = 1, 14 do
						local s = 1 - (j - 1) / 13
						local g = tail + (head - tail) * s
						local wave = if el == "Storm" then (if j % 2 == 0 then 0.55 else -0.55) elseif el == "Ice" then 0 else 0.5 * sin(16 * t - s * 6 + k)
						local q = a + path * g + lane * (0.35 + 0.65 * s) + above * wave
						PX[j], PY[j], PZ[j] = q.X, q.Y, q.Z
						local n = lane:Cross(dir)
						NX[j], NY[j], NZ[j] = n.X, n.Y, n.Z
					end
					scene.strand("v" .. k, veil, 14, 0.2 + 0.8 * span(t, 0.2, DASH_END - 0.03))
				end
				if t < DASH_TIME then
					scene.spark(a + path * head, -dir, 0.8, 12, 30)
				end
				return t < DASH_END
			end
		end,
	})
end

----------------------------------------------------------------- lên cấp, hồi máu
-- dải khí cuốn từ đất lên quanh người; drum = có mặt trống sáng dưới chân
local function rise(getCFrame: () -> CFrame, element: string, opts: Opts, seconds: number, height: number, mesh: string, drum: boolean)
	local ok, first = pcall(getCFrame)
	if not ok then
		return
	end
	local ground = Kit.ground(first.Position)
	local center = first.Position
	Kit.run(ctxOf(center, element, opts), {
		meshes = if drum then { mesh, "VfxDrumCore", "VfxDrumDots" } else { mesh },
		start = function(scene)
			local burst = false
			local strands = if scene.detail >= 3 then 3 elseif scene.detail == 2 then 2 else 1
			return function(t: number): boolean
				local good, now = pcall(getCFrame)
				if good then
					center = now.Position
				end
				local base = Vector3.new(center.X, ground, center.Z)
				local u = t / seconds
				local fade = 1 - smooth(u, 0.6, 1)
				if drum then
					scene.put("c", "VfxDrumCore", 0, base.X, base.Y, base.Z, 0, 0, 3 * t, 0.75, 0.75, 0.75, 1 - smooth(u, 0, 0.08) * fade, 1, 1, 1)
					scene.put("d", "VfxDrumDots", 0, base.X, base.Y + 0.03, base.Z, 0, 0, -2 * t, 0.75, 0.75, 0.75, 1 - smooth(u, 0.05, 0.16) * fade, 1, 1, 1)
				end
				local lift = outCubic(min(1, u * 1.3))
				for k = 1, strands do
					for j = 1, 14 do
						local s = (j - 1) / 13
						local y = height * max(0, lift * 1.25 - s * 0.55)
						local a = 7 * t - s * 3.2 + k * tau / strands
						local radial = Vector3.new(cos(a), 0, sin(a))
						local q = base + radial * (3.4 - 1.5 * y / height) + up * (y + 0.2)
						PX[j], PY[j], PZ[j] = q.X, q.Y, q.Z
						NX[j], NY[j], NZ[j] = radial.X, 0, radial.Z
					end
					scene.strand("r" .. k, mesh, 14, 1 - 0.8 * smooth(u, 0, 0.1) * fade)
				end
				if not burst and u > 0.3 then
					burst = true
					scene.spark(base + up * height * 0.7, up, if drum then 26 else 10, if drum then 22 else 12, 70)
				end
				if u < 0.7 then
					local a = scene.rng:NextNumber() * tau
					scene.spark(base + Vector3.new(cos(a), 0.1, sin(a)) * 2.6, up, 0.7, 12, 8)
				end
				scene.glow(base + up * 3, sin(pi * min(1, u)))
				return u < 1
			end
		end,
	})
end

function HitFx.levelUp(getCFrame: () -> CFrame, element: string, opts: Opts)
	local el = if GATE[element] then element else "Fire"
	rise(getCFrame, el, opts, 1.3, 10, AuraChoreo.VEIL[el], true)
end

function HitFx.heal(getCFrame: () -> CFrame, opts: Opts)
	rise(getCFrame, "Wind", opts, 0.9, 6, "VfxAuSilk", false)
end

return HitFx
