--!strict
-- Kit: khung chung của mọi chiêu. Một chiêu = { meshes, start(scene, P) -> (t) -> boolean }, ba nhịp: tụ, tung, tan.
-- Kit lo: mặt đất, ngân sách vật thể theo chất lượng, hạt (nhân với Settings "particles"), đèn, giới hạn chớp, tắt mềm khi Stop().
-- Mọi mảnh chỉ co giãn bằng xương và độ trong; mảnh cứng giữ một cỡ cố định suốt đời chiêu (không đổi Size theo khung).
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")

local AuraChoreo = require(script.Parent.Parent.AuraChoreo)
local Choreo = require(script.Parent.Parent.Choreo)
local Common = require(script.Parent.Parent.Common)

local Kit = {}

local sin, cos, max, min, floor, pi = math.sin, math.cos, math.max, math.min, math.floor, math.pi
local hex = Color3.fromHex

Kit.smooth, Kit.span, Kit.hash, Kit.spring, Kit.outCubic = Choreo.smooth, Choreo.span, Choreo.hash, Choreo.spring, Choreo.outCubic
Kit.timeScale = 1 -- quay chậm để duyệt hình trong Studio, bình thường luôn là 1
Kit.pauseAt = nil :: number? -- đóng băng khi chiêu chạy tới giây này (chỉ để chụp hình duyệt)

-- Số vật thể tối đa của một chiêu (MeshPart + Part hạt), hạt, đèn
local LEVEL = {
	High = { parts = 60, fx = 1, light = true, detail = 3 },
	Medium = { parts = 35, fx = 0.55, light = true, detail = 2 },
	Light = { parts = 15, fx = 0.25, light = false, detail = 1 },
	Potato = { parts = 8, fx = 0.1, light = false, detail = 0 },
} :: { [string]: { parts: number, fx: number, light: boolean, detail: number } }
Kit.LEVEL = LEVEL

-- core, sáng, vừa, tối (bảng màu ở 03-QUY-UOC)
Kit.PALETTE = {
	Fire = { hex("FFF1B8"), hex("FFC23D"), hex("FF7A2F"), hex("D93A2B") },
	Wind = { hex("F4FFFB"), hex("A9F5DC"), hex("4FD8B8"), hex("1E9C94") },
	Ice = { hex("F7FEFF"), hex("BFEFFF"), hex("6FC8F2"), hex("C9C2FF") },
	Storm = { hex("FFFBD6"), hex("FFE45C"), hex("C8F04A"), hex("8E6BE8") },
} :: { [string]: { Color3 } }
-- màu nhân vào mesh (1 = giữ màu gốc); mesh vàng của mặt trống ám sang hệ khác
Kit.TINT = {
	Fire = { 1, 1, 1 }, Wind = { 0.75, 1, 0.9 }, Ice = { 0.7, 0.9, 1 }, Storm = { 0.85, 0.7, 1 },
} :: { [string]: { number } }

----------------------------------------------------------------- cài đặt hạt
local settingsModule: any = nil
local settingsTried = false
local function particleSetting(): number
	if not settingsTried then
		settingsTried = true
		local holder = script.Parent.Parent.Parent:FindFirstChild("Settings")
		if holder then
			local ok, loaded = pcall(require, holder)
			if ok then
				settingsModule = loaded
			end
		end
	end
	if settingsModule and type(settingsModule.get) == "function" then
		local ok, value = pcall(settingsModule.get, "particles")
		if ok and type(value) == "number" then
			return math.clamp(value, 0, 1)
		end
	end
	return 1
end

----------------------------------------------------------------- mặt đất
local rayParams: RaycastParams? = nil
function Kit.ground(position: Vector3): (number, Vector3)
	local params = rayParams
	if not params then
		params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Exclude
		rayParams = params
	end
	local ignore: { Instance } = { Common.getFolder() }
	for _, player in Players:GetPlayers() do
		if player.Character then
			table.insert(ignore, player.Character)
		end
	end
	(params :: RaycastParams).FilterDescendantsInstances = ignore
	local result = Workspace:Raycast(position + Vector3.new(0, 4, 0), Vector3.new(0, -40, 0), params :: RaycastParams)
	if result and result.Normal.Y > 0.5 then
		return result.Position.Y + 0.12, result.Normal
	end
	return position.Y - 2.6, Vector3.yAxis
end

----------------------------------------------------------------- hạt (một Part, hai bộ phát, một đèn)
type Rig = { part: Part, spark: ParticleEmitter, puff: ParticleEmitter, light: PointLight, at: Attachment, element: string }
local rigs: { Rig } = {}

local function newRig(): Rig
	local part = Common.anchorPart("ChieuHat", Vector3.new(0.6, 0.6, 0.6))
	local spark = Instance.new("ParticleEmitter")
	spark.Texture = Common.TEXTURE.spark
	spark.EmissionDirection = Enum.NormalId.Front
	spark.RotSpeed = NumberRange.new(-220, 220)
	spark.Rotation = NumberRange.new(0, 360)
	spark.LightInfluence = 0
	spark.Rate = 0
	spark.Parent = part
	local puff = Instance.new("ParticleEmitter")
	puff.Texture = Common.TEXTURE.smoke
	puff.EmissionDirection = Enum.NormalId.Front
	puff.Rotation = NumberRange.new(0, 360)
	puff.RotSpeed = NumberRange.new(-40, 40)
	puff.LightInfluence = 0
	puff.Rate = 0
	puff.Parent = part
	local at = Instance.new("Attachment") -- đèn có chỗ riêng nên không đi theo điểm phát hạt
	at.Parent = part
	local light = Instance.new("PointLight")
	light.Shadows = false
	light.Enabled = false
	light.Parent = at
	return { part = part, spark = spark, puff = puff, light = light, at = at, element = "" }
end

local function dressRig(rig: Rig, element: string, reduced: boolean)
	local colors = Kit.PALETTE[element] or Kit.PALETTE.Fire
	rig.element = element
	rig.spark.Color = Common.steps({ colors[1], colors[2], colors[3] })
	rig.spark.Size = Common.sequence({ { 0, 0.9, 0.3 }, { 1, 0 } })
	rig.spark.Lifetime = NumberRange.new(0.4, 0.8)
	rig.spark.Drag = 2
	rig.spark.LightEmission = if reduced then 0 else 0.4
	rig.puff.Color = ColorSequence.new(colors[3], colors[4])
	rig.puff.Size = Common.sequence({ { 0, 1.2 }, { 0.4, 3.2, 0.6 }, { 1, 4.2 } })
	rig.puff.Transparency = Common.sequence({ { 0, 0.55 }, { 0.6, 0.78 }, { 1, 1 } })
	rig.puff.Lifetime = NumberRange.new(0.5, 0.9)
	rig.puff.Drag = 3
	rig.puff.LightEmission = if reduced then 0 else 0.25
	rig.light.Color = colors[2]
end

----------------------------------------------------------------- cảnh
export type Ctx = {
	origin: Vector3, aim: Vector3, element: string, quality: string, reduced: boolean, mine: boolean,
	getMouth: (() -> CFrame)?, getTargets: (() -> { Vector3 })?, seed: number?,
}
export type Scene = {
	ctx: Ctx, t: number, dt: number, fade: number, level: typeof(LEVEL.High), detail: number, fx: number, element: string,
	reduced: boolean, mine: boolean, rng: Random, seed: number,
	palette: { Color3 }, tint: { number },
	put: Choreo.Put, skin: Choreo.Skin,
	solid: (slot: string, mesh: string, pos: Vector3, fwd: Vector3, upHint: Vector3, roll: number, sx: number, sy: number, sz: number, tr: number, tint: { number }?, longX: boolean?) -> (),
	strand: (slot: string, mesh: string, n: number, tr: number, tint: { number }?) -> (),
	disc: (slot: string, mesh: string, c: Vector3, a: Vector3, b: Vector3, radius: number, turn: number, tr: number, tint: { number }?) -> (),
	spark: (pos: Vector3, dir: Vector3, n: number, speed: number, spread: number) -> (),
	puff: (pos: Vector3, dir: Vector3, n: number, speed: number, spread: number) -> (),
	glow: (pos: Vector3, power: number) -> (),
	kick: (pos: Vector3, strength: number) -> (),
	flash: () -> boolean,
	mouth: () -> Vector3,
	targets: () -> { Vector3 },
	stopping: boolean,
}
export type Spec = { meshes: { string }, start: (scene: Scene) -> (number) -> boolean }
export type Handle = { Stop: (self: Handle) -> () }

local ORIGIN_FALLBACK = Vector3.zero

function Kit.basis(dir: Vector3): (Vector3, Vector3)
	local flat = if math.abs(dir.Y) > 0.97 then Vector3.xAxis else Vector3.yAxis
	local right = dir:Cross(flat).Unit
	return right, right:Cross(dir)
end

-- hướng bắn từ nguồn tới điểm ngắm, và quãng thật (không xa hơn range)
function Kit.aimFrom(origin: Vector3, aim: Vector3, range: number, fallback: Vector3?): (Vector3, number)
	local d = aim - origin
	if d.Magnitude < 0.5 then
		d = fallback or -Vector3.zAxis
		return d.Unit, range
	end
	return d.Unit, min(range, d.Magnitude)
end

-- Dải xương nối đuôi: điểm 1..n đã ghi vào AuraChoreo.points[1..3]; xương nhìn dọc dải, "lên" gần (ux, uy, uz)
function Kit.chain(n: number, ux: number, uy: number, uz: number)
	local PX, PY, PZ = AuraChoreo.points[1], AuraChoreo.points[2], AuraChoreo.points[3]
	local lx, ly, lz = 0, 0, -1
	for i = 1, n do
		local a, b = max(1, i - 1), min(n, i + 1)
		local fx, fy, fz = PX[a] - PX[b], PY[a] - PY[b], PZ[a] - PZ[b]
		if fx * fx + fy * fy + fz * fz < 1e-6 then
			fx, fy, fz = lx, ly, lz
		end
		lx, ly, lz = fx, fy, fz
		Choreo.aimBone(i, PX[i], PY[i], PZ[i], fx, fy, fz, ux, uy, uz)
	end
end

-- Cuộn dải xương quanh trục bay: xương b xoay a0 + da * (b - 1). Mảnh phẳng cuộn liên tục nên nhìn từ phía nào cũng có hình
function Kit.twist(n: number, a0: number, da: number)
	local B = Choreo.bones
	for b = 1, n do
		local o = (b - 1) * 12
		local c, s = cos(a0 + da * (b - 1)), sin(a0 + da * (b - 1))
		for row = 4, 10, 3 do
			local r, u = B[o + row], B[o + row + 1]
			B[o + row], B[o + row + 1] = r * c + u * s, u * c - r * s
		end
	end
end

function Kit.run(ctx: Ctx, spec: Spec): Handle
	local level = LEVEL[ctx.quality] or LEVEL.Medium
	local reduced = ctx.reduced == true
	local element = if Kit.PALETTE[ctx.element] then ctx.element else "Fire"
	local seed = ctx.seed or 1
	local fx = level.fx * particleSetting() * (if reduced then 0.5 else 1) * (if ctx.mine then 1 else 0.6)
	local rng = Random.new(seed)
	local scene: any = {
		ctx = ctx, t = 0, dt = 0, fade = 1, level = level, detail = level.detail, fx = fx, element = element,
		reduced = reduced, mine = ctx.mine, rng = rng, seed = seed % 97 + 0.5,
		palette = Kit.PALETTE[element], tint = Kit.TINT[element], stopping = false,
	}
	Common.need(spec.meshes)
	local stage = Common.newStage()
	local rig = table.remove(rigs) or newRig()
	dressRig(rig, element, reduced)
	rig.part.CFrame = CFrame.new(ctx.origin)
	rig.part.Parent = Common.getFolder()

	-- ngân sách: mỗi khe mảnh dùng một lần, hết suất thì mảnh mới bị bỏ (mảnh quan trọng vẽ trước)
	local used: { [string]: boolean } = {}
	local usedCount = 0
	local cap = level.parts - 1 -- một suất cho Part hạt
	local function allow(slot: string): boolean
		if used[slot] then
			return true
		end
		if usedCount >= cap then
			return false
		end
		used[slot] = true
		usedCount += 1
		return true
	end
	local put, skin = stage.put, stage.skin
	local fade = 1 -- độ hiện chung, về 0 khi Stop()
	scene.put = function(slot: string, mesh: string, mode: number, x: number, y: number, z: number, a: number, b: number, c: number, sx: number, sy: number, sz: number, tr: number, r: number, g: number, b2: number)
		if allow(slot) then
			put(slot, mesh, mode, x, y, z, a, b, c, sx, sy, sz, 1 - (1 - tr) * fade, r, g, b2)
		end
	end
	scene.skin = function(slot: string, mesh: string, x: number, y: number, z: number, size: number, tr: number, r: number, g: number, b: number, count: number)
		if allow(slot) then
			skin(slot, mesh, x, y, z, size, 1 - (1 - tr) * fade, r, g, b, count)
		end
	end

	local PX, PY, PZ = AuraChoreo.points[1], AuraChoreo.points[2], AuraChoreo.points[3]
	-- mảnh cứng đặt theo hướng: mũi (-Z của mesh) nhìn theo fwd, roll xoay quanh trục đó; longX = mesh dài dọc X (lá, mảnh băng dẹt)
	local rigid = stage.rigid
	local B = Choreo.bones
	scene.solid = function(slot: string, mesh: string, pos: Vector3, fwd: Vector3, upHint: Vector3, roll: number, sx: number, sy: number, sz: number, tr: number, tint: { number }?, longX: boolean?)
		if not allow(slot) then
			return
		end
		local right: Vector3, up: Vector3, back: Vector3
		if longX then
			right = fwd.Unit
			local u = upHint - right * upHint:Dot(right)
			if u.Magnitude < 1e-3 then
				u = Vector3.zAxis - right * right.Z
			end
			up = u.Unit
			back = right:Cross(up)
			if roll ~= 0 then
				local c, sn = cos(roll), sin(roll)
				up, back = up * c + back * sn, back * c - up * sn
			end
		else
			back = -fwd.Unit
			local r = upHint:Cross(back)
			if r.Magnitude < 1e-3 then
				r = Vector3.xAxis:Cross(back)
			end
			right = r.Unit
			up = back:Cross(right)
			if roll ~= 0 then
				local c, sn = cos(roll), sin(roll)
				right, up = right * c + up * sn, up * c - right * sn
			end
		end
		B[1], B[2], B[3] = pos.X, pos.Y, pos.Z
		B[4], B[5], B[6] = right.X, up.X, back.X
		B[7], B[8], B[9] = right.Y, up.Y, back.Y
		B[10], B[11], B[12] = right.Z, up.Z, back.Z
		local k = tint or scene.tint
		rigid(slot, mesh, sx, sy, sz, 1 - (1 - tr) * fade, k[1], k[2], k[3])
	end
	-- dải mềm: người gọi ghi điểm vào AuraChoreo.points[1..6] (x, y, z, pháp tuyến mặt dải) rồi gọi strand
	scene.strand = function(slot: string, mesh: string, n: number, tr: number, tint: { number }?)
		AuraChoreo.strandBones(n)
		local m = (n + 1) // 2
		local k = tint or scene.tint
		scene.skin(slot, mesh, PX[m], PY[m], PZ[m], 1, tr, k[1], k[2], k[3], n)
	end

	-- vầng phẳng nhiều xương (sigil): c = tâm, a/b = hai trục mặt phẳng, radius = bán kính nhìn thấy (stud), turn = góc xoay
	local bones = Choreo.bones
	scene.disc = function(slot: string, mesh: string, c: Vector3, a: Vector3, b: Vector3, radius: number, turn: number, tr: number, tint: { number }?)
		local bind = AuraChoreo.bindOf(Common.META, mesh)
		local k = radius * 2 / Common.META[mesh].size[1]
		local n = #bind // 3
		local nrm = a:Cross(b)
		local ct, st = cos(turn), sin(turn)
		for i = 1, n do
			local x, y = bind[(i - 1) * 3 + 1], bind[(i - 1) * 3 + 2]
			if i == 1 then
				x, y = 0, 0
			end
			local px = (x * ct - y * st) * k
			local py = (x * st + y * ct) * k
			local o = (i - 1) * 12
			bones[o + 1], bones[o + 2], bones[o + 3] = c.X + a.X * px + b.X * py, c.Y + a.Y * px + b.Y * py, c.Z + a.Z * px + b.Z * py
			bones[o + 4], bones[o + 5], bones[o + 6] = a.X * ct + b.X * st, b.X * ct - a.X * st, nrm.X
			bones[o + 7], bones[o + 8], bones[o + 9] = a.Y * ct + b.Y * st, b.Y * ct - a.Y * st, nrm.Y
			bones[o + 10], bones[o + 11], bones[o + 12] = a.Z * ct + b.Z * st, b.Z * ct - a.Z * st, nrm.Z
		end
		local kk = tint or scene.tint
		scene.skin(slot, mesh, c.X, c.Y, c.Z, 1, tr, kk[1], kk[2], kk[3], n)
	end

	local function emitter(which: ParticleEmitter, pos: Vector3, dir: Vector3, n: number, speed: number, spread: number)
		local count = n * fx
		count = floor(count + rng:NextNumber())
		if count <= 0 or scene.dt <= 0 then
			return
		end
		if dir.Magnitude < 1e-3 then
			dir = Vector3.yAxis
		end
		rig.part.CFrame = CFrame.lookAlong(pos, dir)
		which.Speed = NumberRange.new(speed * 0.6, speed)
		which.SpreadAngle = Vector2.new(spread, spread)
		which:Emit(count)
	end
	scene.spark = function(pos, dir, n, speed, spread)
		emitter(rig.spark, pos, dir, n, speed, spread)
	end
	scene.puff = function(pos, dir, n, speed, spread)
		emitter(rig.puff, pos, dir, n, speed, spread)
	end
	scene.glow = function(pos: Vector3, power: number)
		if level.light then
			rig.at.WorldPosition = pos
			rig.light.Range = 26
			rig.light.Enabled = power > 0.02
			rig.light.Brightness = 1.3 * power * fade * (if reduced then 0.5 else 1)
		end
	end
	scene.kick = function(pos: Vector3, strength: number)
		if ctx.mine then
			Common.kick(pos, strength, 0.24, reduced)
		end
	end
	scene.flash = function(): boolean
		return not reduced and Common.allowFlash()
	end
	scene.mouth = function(): Vector3
		local ok, cf = pcall(function()
			return (ctx.getMouth :: () -> CFrame)()
		end)
		return if ok and cf then cf.Position else ctx.origin
	end
	scene.targets = function(): { Vector3 }
		if not ctx.getTargets then
			return {}
		end
		local ok, list = pcall(ctx.getTargets :: () -> { Vector3 })
		return if ok and list then list else {}
	end

	local frameFn = spec.start(scene :: Scene)
	local stopAt: number? = nil
	Common.run(function(dt: number): boolean
		dt = min(dt, 0.1) * Kit.timeScale
		if Kit.pauseAt and scene.t >= Kit.pauseAt then
			dt = 0
		end
		local pace = if dt > 0 then Kit.timeScale else 0
		if rig.spark.TimeScale ~= pace then
			rig.spark.TimeScale, rig.puff.TimeScale = pace, pace
		end
		scene.t += dt
		scene.dt = dt
		if scene.stopping then
			stopAt = stopAt or scene.t
			fade = 1 - (scene.t - stopAt) / 0.22
			scene.fade = fade
			if fade <= 0 then
				return false
			end
		end
		stage.begin(ORIGIN_FALLBACK, 1)
		local alive = frameFn(scene.t)
		stage.finish()
		return alive
	end, function()
		stage.destroy()
		rig.light.Enabled = false
		rig.spark:Clear()
		rig.puff:Clear()
		rig.part.Parent = nil
		table.insert(rigs, rig)
	end)

	local handle = {}
	function handle.Stop(_self: Handle)
		scene.stopping = true
	end
	return handle :: Handle
end

----------------------------------------------------------------- rồng lửa VfxDragon (38 xương)
-- Thân: điểm 1..22 (đầu trước) đã ghi vào AuraChoreo.points[1..3]. Đặt đủ 38 xương: thân, đầu, hàm, bờm, râu, chân.
local MANE = { { 1.425, 1.2, 0.45 }, { 1.425, -0.45, 0.3 }, { -1.425, 1.2, 0.45 }, { -1.425, -0.45, 0.3 } }
local function pitchBone(i: number, angle: number)
	local B = Choreo.bones
	local o = (i - 1) * 12
	local c, s = cos(angle), sin(angle)
	for row = 4, 10, 3 do
		local u, b = B[o + row + 1], B[o + row + 2]
		B[o + row + 1], B[o + row + 2] = u * c + b * s, b * c - u * s
	end
end
local function yawBone(i: number, angle: number)
	local B = Choreo.bones
	local o = (i - 1) * 12
	local c, s = cos(angle), sin(angle)
	for row = 4, 10, 3 do
		local r, b = B[o + row], B[o + row + 2]
		B[o + row], B[o + row + 2] = r * c - b * s, r * s + b * c
	end
end
function Kit.dragonPose(t: number, jaw: number)
	local B = Choreo.bones
	local aim = Choreo.aimBone
	local PX, PY, PZ = AuraChoreo.points[1], AuraChoreo.points[2], AuraChoreo.points[3]
	for k = 1, 22 do
		local p, n = max(1, k - 1), min(22, k + 1)
		aim(k, PX[k], PY[k], PZ[k], PX[p] - PX[n], PY[p] - PY[n], PZ[p] - PZ[n], 0, 1, 0)
	end
	local fx, fy, fz = PX[1] - PX[3], PY[1] - PY[3], PZ[1] - PZ[3]
	if fx * fx + fy * fy + fz * fz < 1e-6 then
		fx, fy, fz = 0, 0, -1
	end
	local hx, hy, hz = PX[1], PY[1], PZ[1]
	aim(23, hx, hy, hz, fx, fy, fz, 0, 1, 0)
	local o = 22 * 12
	local rx, ry, rz, ux, uy, uz, bx, by, bz = B[o + 4], B[o + 7], B[o + 10], B[o + 5], B[o + 8], B[o + 11], B[o + 6], B[o + 9], B[o + 12]
	local function hang(i: number, x: number, y: number, z: number)
		local q = (i - 1) * 12
		B[q + 1], B[q + 2], B[q + 3] = hx + rx * x + ux * y + bx * z, hy + ry * x + uy * y + by * z, hz + rz * x + uz * y + bz * z
	end
	aim(24, 0, 0, 0, fx, fy, fz, 0, 1, 0)
	pitchBone(24, jaw)
	hang(24, 0, -1.575, -0.45)
	for i = 1, 4 do
		local id = i * 1.7
		aim(24 + i, 0, 0, 0, fx, fy, fz, 0, 1, 0)
		pitchBone(24 + i, 0.16 * sin(9.2 * t + id) + 0.07 * sin(15 * t + id))
		yawBone(24 + i, (if i <= 2 then 1 else -1) * (0.10 + 0.13 * sin(8.1 * t + id * 1.4)))
		local m = MANE[i]
		hang(24 + i, m[1], m[2], -m[3])
	end
	aim(29, 0, 0, 0, fx, fy, fz, 0, 1, 0)
	pitchBone(29, 0.14 * sin(7.7 * t))
	hang(29, 0, 2.25, -0.9)
	aim(30, 0, 0, 0, fx, fy, fz, 0, 1, 0)
	yawBone(30, 0.18 * sin(8.8 * t))
	pitchBone(30, 0.12 * sin(10.5 * t + 1))
	hang(30, 0, 1.2, -7.5)
	for j = 0, 2 do
		local u = if j == 0 then 0 elseif j == 1 then 0.42 else 0.85
		local wy0 = (0.2 - 5 * u + 0.9 * sin(u * 6.3)) * 1.5
		local wz0 = -(5.4 + 1.9 * sin(pi * u * 0.9)) * 1.5
		for side = 0, 1 do
			local i = 31 + side * 3 + j
			local sgn = if side == 0 then 1 else -1
			aim(i, 0, 0, 0, fx, fy, fz, 0, 1, 0)
			local sway = u * (1.1 * sin(6.8 * t - 1.4 * j + side * 2) + 0.5 * sin(11 * t - 2 * j))
			hang(i, sgn * (0.85 + 1.5 * u) * 1.5 + sway, wy0, wz0 + 0.6 * u * sin(7.7 * t + side))
		end
	end
	for j = 0, 1 do
		local src = (if j == 0 then 4 else 11) * 12
		local dst = (36 + j) * 12
		for c = 1, 12 do
			B[dst + c] = if c <= 3 then B[src + c] + (B[src + 12 + c] - B[src + c]) * 0.38 else B[src + c]
		end
		B[dst + 1] += B[dst + 4] * 0.8
		B[dst + 2] += B[dst + 7] * 0.8
		B[dst + 3] += B[dst + 10] * 0.8
		pitchBone(37 + j, 0.55 * sin(7.4 * t + j * 2.2))
	end
end

return Kit
