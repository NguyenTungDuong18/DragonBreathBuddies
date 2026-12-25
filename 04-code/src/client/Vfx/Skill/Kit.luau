--!strict
--!native
--!optimize 2
-- Kit: khung chung của mọi chiêu. Một chiêu = { meshes, start(scene, P) -> (t) -> boolean }, ba nhịp: tụ, tung, tan.
-- Kit lo: mặt đất, hạt và dải sáng mềm (Soft, nhân với Settings "particles"), đèn, giới hạn chớp, tắt mềm khi Stop().
-- Mesh chỉ dành cho vật rắn thật (tinh thể băng): scene.solid, giữ một cỡ suốt đời chiêu.
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")

local Common = require(script.Parent.Parent.Common)
local Soft = require(script.Parent.Parent.Soft)

local Kit = {}

local sin, cos, max, min, floor, pi = math.sin, math.cos, math.max, math.min, math.floor, math.pi
local hex = Color3.fromHex

----------------------------------------------------------------- hàm nhịp
local function clamp01(v: number): number
	return max(0, min(1, v))
end
function Kit.span(t: number, a: number, b: number): number
	return clamp01((t - a) / (b - a))
end
function Kit.smooth(t: number, a: number, b: number): number
	local v = clamp01((t - a) / (b - a))
	return v * v * (3 - 2 * v)
end
function Kit.outCubic(v: number): number
	return 1 - (1 - v) ^ 3
end
-- lò xo tắt dần từ 0 lên 1, có vọt lố rồi lắng
function Kit.spring(t: number, damp: number, freq: number): number
	return if t <= 0 then 0 else 1 - math.exp(-damp * t) * (cos(freq * t) + damp / freq * sin(freq * t))
end
local function hash(a: number, b: number): number
	local v = sin(a * 12.9898 + b * 78.233 + 3.1) * 43758.5453
	return v - floor(v)
end
Kit.hash = hash

-- Số mesh tối đa của một chiêu, hệ số hạt, đèn, độ chi tiết
local LEVEL = {
	High = { parts = 60, fx = 1, light = true, detail = 3 },
	Medium = { parts = 35, fx = 0.55, light = true, detail = 2 },
	Light = { parts = 15, fx = 0.27, light = false, detail = 1 },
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
-- đèn hắt lên cảnh; Sét tím nhạt vì vàng hắt lên tre ra màu chanh
local VEIL = { Storm = hex("6A3FE0") } :: { [string]: Color3 } -- màu đậm ngoài tia sét, để nổi cả trên nền rừng sáng
local LAMP: { [string]: Color3 } = { Fire = hex("FFA24A"), Wind = hex("BFF5E4"), Ice = hex("A8DCFF"), Storm = hex("C9B6FF") }
local WHITE = Color3.new(1, 1, 1)

----------------------------------------------------------------- cài đặt hạt
local settingsModule: any = nil
local settingsTried = false
function Kit.particles(): number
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
-- drop: không thấy đất thì coi đất nằm thấp hơn position chừng này
function Kit.ground(position: Vector3, drop: number?): (number, Vector3)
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
	return position.Y - (drop or 2.6), Vector3.yAxis
end

----------------------------------------------------------------- cảnh
export type Ctx = {
	origin: Vector3, aim: Vector3, element: string, quality: string, reduced: boolean, mine: boolean,
	side: boolean?, -- hiệu ứng phụ (quái tan, lên cấp, hồi máu): không giành trần hạt của chiêu
	getMouth: (() -> CFrame)?, getTargets: (() -> { Vector3 })?, seed: number?,
}
export type Hit = { along: number, at: Vector3, done: boolean }
export type Scene = {
	ctx: Ctx, t: number, dt: number, fade: number, level: typeof(LEVEL.High), detail: number, fx: number, element: string,
	reduced: boolean, mine: boolean, rng: Random, seed: number,
	palette: { Color3 },
	soft: Soft.Soft,
	-- vật rắn: mũi (-Z của mesh) nhìn theo fwd
	solid: (slot: string, mesh: string, pos: Vector3, fwd: Vector3, upHint: Vector3, roll: number, sx: number, sy: number, sz: number, tr: number, tint: Color3?) -> (),
	emit: (recipe: string, pos: Vector3, dir: Vector3, n: number, speed: number, spread: number, size: number?) -> (),
	-- cùng emit nhưng tự ghép tên hệ: body, core, bit, smoke
	body: (pos: Vector3, dir: Vector3, n: number, speed: number, spread: number, size: number?) -> (),
	core: (pos: Vector3, dir: Vector3, n: number, speed: number, spread: number, size: number?) -> (),
	spark: (pos: Vector3, dir: Vector3, n: number, speed: number, spread: number, size: number?) -> (),
	puff: (pos: Vector3, dir: Vector3, n: number, speed: number, spread: number, size: number?) -> (),
	burst: (pos: Vector3, radius: number) -> (), -- va chạm: chớp, sóng xung kích, đất đá, bụi; một lần
	finale: (pos: Vector3, radius: number, a: string, b: string) -> (), -- cú kết Hợp Hơi, hai hệ
	flat: (slot: string, tex: string, center: Vector3, radius: number, turn: number, alpha: number, color: Color3?, glow: number?) -> (), -- ảnh trải đất, alpha 0..1
	flow: (slot: string, a: Vector3, b: Vector3, w0: number, w1: number, alpha: number, color: Color3, slide: number) -> (), -- dải khí chảy
	bolt: (slot: string, a: Vector3, b: Vector3, width: number, alpha: number, id: number, bow: number?, color: Color3?) -> (), -- tia sét đổi dáng 20 lần mỗi giây
	funnel: (base: Vector3, height: number, r0: number, r1: number, alpha: number, t: number, lean: Vector3?, tint: Color3?) -> (), -- phễu khí xoáy từ đất lên
	pillar: (slot: string, base: Vector3, height: number, radius: number, alpha: number, colors: { Color3 }) -> (), -- cột sáng ba lớp, đầu trên tan
	glow: (pos: Vector3, power: number, range: number?) -> (),
	flash: () -> boolean,
	hits: (origin: Vector3, dir: Vector3, range: number) -> { Hit }, -- mục tiêu nằm dọc đường bay
	strike: (hits: { Hit }, reach: number, hit: (Vector3) -> ()) -> (), -- gọi hit một lần khi chiêu bay tới từng mục tiêu
	mouth: () -> Vector3,
	targets: () -> { Vector3 },
	stopping: boolean,
}
export type Spec = { meshes: { string }, start: (scene: Scene) -> (number) -> boolean }
export type Handle = { Stop: (self: Handle) -> () }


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

-- Chiêu bay thẳng: vùng trúng trên server là một vệt dài hết tầm trên mặt đất. Đứng thấp mà nhắm con sát chân thì chiêu vẫn lướt đi, không cắm xuống đất.
function Kit.skim(origin: Vector3, aim: Vector3, range: number): Vector3
	local dir = Kit.aimFrom(origin, aim, range)
	local height = origin.Y - Kit.ground(origin, 99)
	local low = (3 - height) / range
	if height > 14 or dir.Y >= low then
		return dir
	end
	local flat = Vector3.new(dir.X, 0, dir.Z)
	return ((if flat.Magnitude > 1e-3 then flat.Unit else -Vector3.zAxis) + Vector3.new(0, low, 0)).Unit
end

-- cleanup: gọi đúng một lần khi xong, dừng hoặc lỗi
function Kit.run(ctx: Ctx, spec: Spec, cleanup: (() -> ())?): Handle
	local level = LEVEL[ctx.quality] or LEVEL.Medium
	local reduced = ctx.reduced == true
	local element = if Kit.PALETTE[ctx.element] then ctx.element else "Fire"
	local seed = ctx.seed or 1
	local fx = level.fx * Kit.particles() * (if reduced then 0.5 else 1) * (if ctx.mine then 1 else 0.6)
	local rng = Random.new(seed)
	local scene: any = {
		ctx = ctx, t = 0, dt = 0, fade = 1, level = level, detail = level.detail, fx = fx, element = element,
		reduced = reduced, mine = ctx.mine, rng = rng, seed = seed % 97 + 0.5,
		palette = Kit.PALETTE[element], stopping = false,
	}
	Common.need(spec.meshes)
	local stage = Common.newStage()
	local soft = Soft.open(fx, reduced, ctx.mine and not ctx.side)
	scene.soft = soft

	-- mảnh sát ống kính thì bỏ: không gì được che màn hình người chơi
	local lens = Vector3.new(0, 1e6, 0)
	local used, usedCount = {} :: { [string]: boolean }, 0
	local function allow(slot: string, pos: Vector3): boolean
		if (pos - lens).Magnitude < 6.7 then
			return false
		end
		if not used[slot] then
			if usedCount >= level.parts then
				return false
			end
			used[slot] = true
			usedCount += 1
		end
		return true
	end
	local fade = 1 -- độ hiện chung, về 0 khi Stop()
	scene.solid = function(slot: string, mesh: string, pos: Vector3, fwd: Vector3, upHint: Vector3, roll: number, sx: number, sy: number, sz: number, tr: number, tint: Color3?)
		if allow(slot, pos) then
			local up = if math.abs(fwd.Unit:Dot(upHint.Unit)) > 0.995 then (if math.abs(fwd.Unit.X) > 0.9 then Vector3.zAxis else Vector3.xAxis) else upHint
			local frame = CFrame.lookAlong(pos, fwd, up)
			stage.solid(slot, mesh, if roll == 0 then frame else frame * CFrame.Angles(0, 0, roll), Vector3.new(sx, sy, sz), 1 - (1 - tr) * fade, tint or WHITE)
		end
	end

	local colors: { Color3 } = scene.palette
	scene.emit = function(recipe: string, pos: Vector3, dir: Vector3, n: number, speed: number, spread: number, size: number?)
		if scene.dt > 0 and fade > 0 and (pos - lens).Magnitude > 4 then
			soft.emit(recipe, pos, dir, n * fade, speed, spread, size)
		end
	end
	-- ít mà to: { tên hạt, nhân số lượng, nhân cỡ }
	for key, layer in { body = { "Body", 0.7, 1.15 }, core = { "Core", 0.7, 1.1 }, spark = { "Bit", 0.45, 1.4 }, puff = { "Smoke", 0.45, 1.2 } } :: { [string]: { any } } do
		scene[key] = function(pos: Vector3, dir: Vector3, n: number, speed: number, spread: number, size: number?)
			if key == "body" then
				scene.emit(element .. "Rim", pos, if dir.Magnitude < 1e-3 then Vector3.yAxis else dir, n * 0.25, speed, spread, size)
			end
			scene.emit(element .. layer[1], pos, if dir.Magnitude < 1e-3 then Vector3.yAxis else dir, n * layer[2], speed, spread, (size or 1) * layer[3])
		end
	end
	-- Va chạm đủ tầng: chớp, hai vòng xung kích (sát đất và đứng), đất đá văng, bụi cuộn ra sát mép vùng trúng
	scene.burst = function(pos: Vector3, radius: number)
		if scene.flash() then
			soft.emit(element .. "Flash", pos + Vector3.new(0, 1.6, 0), Vector3.yAxis, 1, 0.1, 0, radius / 4, true)
		end
		soft.emit(element .. "GroundRing", pos + Vector3.new(0, 0.25, 0), Vector3.yAxis, 1, 0.1, 0, radius / 0.84, true)
		if level.detail >= 2 then
			soft.emit(element .. "Shock", pos + Vector3.new(0, radius * 0.25, 0), Vector3.yAxis, 1, 0.1, 0, radius * 0.9, true)
			local spokes = if level.detail >= 3 then 8 else 5
			for i = 1, spokes do
				local a = i / spokes * pi * 2 + seed
				local out = Vector3.new(cos(a), 0.06, sin(a))
				scene.emit("Roll", pos + out * radius * 0.25 + Vector3.new(0, 0.8, 0), out, 1, radius * 1.9, 8, radius / 7)
			end
		else
			scene.emit("Roll", pos + Vector3.new(0, 0.6, 0), Vector3.yAxis, 8, radius * 1.6, 85, radius / 8)
		end
		scene.emit("Rubble", pos + Vector3.new(0, 0.4, 0), Vector3.yAxis, 7, 22 + radius * 1.6, 48, 1.4 + radius / 9)
	end
	-- Cú kết của Hợp Hơi: vòng lửa hai màu khép kín bung ra, cột khí dựng lên ở giữa
	scene.finale = function(pos: Vector3, radius: number, a: string, b: string)
		scene.burst(pos, radius)
		soft.emit(b .. "GroundRing", pos + Vector3.new(0, 0.5, 0), Vector3.yAxis, 1, 0.1, 0, radius * 0.8, true)
		local n = if level.detail >= 3 then 18 elseif level.detail == 2 then 12 else 6
		for i = 1, n do
			local angle = i / n * pi * 2 + seed
			local out = Vector3.new(cos(angle), 0.12, sin(angle))
			soft.emit((if i % 2 == 0 then a else b) .. "Body", pos + out * radius * 0.3 + Vector3.new(0, 1.4, 0), out, 1, radius * 2.4, 4, radius / (n * 0.55), true)
		end
		scene.emit(a .. "Rim", pos, Vector3.yAxis, 4, 40, 18, 1.8)
		scene.emit(a .. "Body", pos, Vector3.yAxis, 6, 52, 14, 1.8)
		scene.emit(b .. "Body", pos, Vector3.yAxis, 4, 36, 26, 1.6)
		soft.emit(a .. "Core", pos + Vector3.new(0, 3, 0), Vector3.yAxis, 2, 4, 90, radius / 3, true)
	end
	scene.flat = function(slot: string, tex: string, center: Vector3, radius: number, turn: number, alpha: number, color: Color3?, glow: number?)
		soft.flat(slot, tex, center, radius, turn, color or colors[2], 1 - alpha * fade, glow)
	end
	scene.flow = function(slot: string, a: Vector3, b: Vector3, w0: number, w1: number, alpha: number, color: Color3, slide: number)
		soft.beam(slot, a, b, { tex = "Stream", w0 = w0, w1 = w1, clear = 1 - alpha * fade, color = color, bright = 0.9, repeats = 16, offset = -slide, soft0 = true, soft1 = true })
	end
	scene.bolt = function(slot: string, a: Vector3, b: Vector3, width: number, alpha: number, id: number, bow: number?, color: Color3?)
		local d = b - a
		local far = d.Magnitude
		if far < 0.3 then
			return
		end
		local side, lift = Kit.basis(d.Unit)
		local beat = floor(scene.t * 20)
		local function kink(n: number): Vector3
			local a0 = hash(beat + n, id) * pi * 2
			return (side * cos(a0) + lift * sin(a0)) * min(4, far * 0.16) + Vector3.new(0, bow or 0, 0) * (if n == 1 then 1 else -1)
		end
		soft.beam(slot, a, b, { tex = "Bolt", w0 = width, w1 = width, clear = 1 - alpha * fade * (0.7 + 0.3 * hash(beat, id + 5)), color = color or colors[1], bright = 1.8, repeats = 24,
			offset = hash(beat, id + 9), bow0 = d / 3 + kink(1), bow1 = d / 3 + kink(2) })
		soft.beam(slot .. "h", a, b, { tex = "Stream", w0 = width * 1.4, w1 = width * 1.4, clear = 1 - 0.6 * alpha * fade, color = VEIL[element] or colors[4], glow = 0.25, bright = 1.1, repeats = 18, offset = scene.t * 3 + id, bow0 = d / 3 + kink(1) * 0.5, bow1 = d / 3 + kink(2) * 0.5 })
	end
	-- Phễu: nhiều vòng khí xoáy xếp từ gốc lên ngọn, thành phễu là sương và bụi, vài dải khí cuộn quanh làm nét xoáy liền
	scene.funnel = function(base: Vector3, height: number, r0: number, r1: number, alpha: number, t: number, lean: Vector3?, tint: Color3?)
		local tilt = lean or Vector3.zero
		local function at(h: number, a: number): (Vector3, Vector3, number)
			local r = r0 + (r1 - r0) * h ^ 1.4
			return base + Vector3.new(cos(a) * r, height * h + 0.4, sin(a) * r) + tilt * h * h, Vector3.new(-sin(a), 0, cos(a)), r
		end
		for _ = 1, if level.detail >= 2 then 3 else 1 do
			local h, a = rng:NextNumber(), rng:NextNumber() * pi * 2
			local p, along, r = at(h, a)
			local axis = Vector3.new(base.X, p.Y, base.Z) + tilt * h * h
			scene.emit("WindWall", axis, Vector3.yAxis, 40 * scene.dt * alpha, 4, 5, r * 1.1)
			scene.emit(element .. "Body", p, along + Vector3.new(0, 0.5, 0), 34 * scene.dt * alpha, 7, 10, 0.5 + 0.07 * r + 0.4 * h)
			if h < 0.55 then
				scene.emit("WindSmoke", p, along + Vector3.new(0, 0.3, 0), 14 * scene.dt * alpha, 8, 14, 0.6 + 0.5 * h)
			end
		end
		local coils = 2 + 2 * level.detail
		for k = 1, coils do
			local lap = (t * 0.9 + k / coils) % 1 -- mỗi dải trườn từ gốc lên ngọn rồi sinh lại
			local h0, h1 = lap * 0.8, min(1, lap * 0.8 + 0.2)
			local a0 = 8.5 * t + k * 2.4 + h0 * 5
			local p, d0, r = at(h0, a0)
			local q, d1 = at(h1, a0 + 2.3)
			local pull = r * 1.1
			soft.beam("coil" .. k, p, q, { tex = "Stream", w0 = 1.6 + 2 * h0, w1 = 1.8 + 2.6 * h1, clear = 1 - 0.75 * alpha * fade * sin(pi * lap), color = tint or colors[if k % 2 == 0 then 1 else 3], glow = 0.5, bright = 1.1, repeats = 12, offset = -t * 3 + k * 0.3, bow0 = d0 * pull, bow1 = d1 * pull, soft0 = true, soft1 = true, z = 1 })
		end
	end
	scene.pillar = function(slot: string, base: Vector3, height: number, radius: number, alpha: number, hues: { Color3 })
		for i, w in { 0.34, 0.75, 1.3 } do
			soft.beam(slot .. i, base, base + Vector3.new(0, height * (1.1 - 0.12 * i), 0), { tex = "Stream", w0 = radius * w * 2, w1 = radius * w * 1.4, clear = 1 - (0.62 - 0.17 * i) * alpha * fade,
				color = hues[i], bright = 1, repeats = max(8, height * 0.8), offset = -scene.t * (2.4 - 0.4 * i), soft1 = true })
		end
	end
	scene.glow = function(pos: Vector3, power: number, range: number?)
		if level.light then
			soft.light(pos, 1.7 * power * fade, LAMP[element], range or 22)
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

	scene.hits = function(origin: Vector3, dir: Vector3, range: number): { Hit }
		local list = {}
		for _, p in scene.targets() do
			local along = (p - origin):Dot(dir)
			if along > 0 and along < range then
				table.insert(list, { along = along, at = p, done = false })
			end
		end
		return list
	end
	scene.strike = function(hits: { Hit }, reach: number, hit: (Vector3) -> ())
		for _, item in hits do
			if not item.done and reach >= item.along then
				item.done = true
				hit(item.at)
			end
		end
	end

	local frameFn = spec.start(scene :: Scene)
	local stopAt: number? = nil
	Common.run(function(dt: number): boolean
		dt = min(dt, 0.1)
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
		stage.begin()
		local camera = Workspace.CurrentCamera
		if camera then
			lens = camera.CFrame.Position
		end
		local alive = frameFn(scene.t)
		stage.finish()
		soft.finish()
		return alive
	end, function()
		stage.destroy()
		soft.close()
		if cleanup then
			cleanup()
		end
	end)

	local handle = {}
	function handle.Stop(_self: Handle)
		scene.stopping = true
	end
	return handle :: Handle
end

return Kit
