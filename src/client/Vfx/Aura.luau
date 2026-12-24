--!strict
-- Aura: hào quang luôn chạy quanh rồng Trưởng thành. Hình khối nằm ở AuraChoreo, file này lo mesh, hạt, đèn và dọn dẹp.
--   local aura = Aura.attach(dragon, "Fire", { quality, reduced, rarity, mine })
--   mỗi khung, SAU dragon:Update: aura:Update(dt, { speed, flying, breathing, distance })   -- distance = camera tới rồng
--   aura:Pulse() khi gầm hoặc lên cấp; aura:SetVisible(false) để thu lại êm; aura:Destroy() trước khi huỷ rồng.
local Workspace = game:GetService("Workspace")

local AuraChoreo = require(script.Parent.AuraChoreo)
local Common = require(script.Parent.Common)
local SpineReader = require(script.Parent.SpineReader)

local Aura = {}

export type Info = AuraChoreo.Info
export type Options = { quality: string, reduced: boolean, rarity: string?, mine: boolean }
export type Handle = {
	Update: (self: Handle, dt: number, info: Info) -> (),
	SetVisible: (self: Handle, on: boolean) -> (),
	Pulse: (self: Handle) -> (),
	Destroy: (self: Handle) -> (),
}

local hex = Color3.fromHex
-- spark: tàn sáng lấp lánh (ngôi sao 8 cánh của Roblox); haze: hơi/sương mềm (mây khói của Roblox). rate tính theo hạt mỗi giây.
type Fx = {
	spark: { colors: { Color3 }, life: number, speed: number, rise: number, size: number, spin: number, rate: number },
	haze: { color: Color3, life: number, speed: number, rise: number, size: number, transparency: number, rate: number },
	light: Color3,
}
local FX: { [string]: Fx } = {
	Fire = {
		spark = { colors = { hex("FFF1B8"), hex("FFC23D"), hex("FF7A2F") }, life = 1.5, speed = 1.2, rise = 3.4, size = 0.34, spin = 120, rate = 1 },
		haze = { color = hex("FF9A4A"), life = 1.8, speed = 0.5, rise = 1.6, size = 2.6, transparency = 0.88, rate = 0.35 },
		light = hex("FF9A4A"),
	},
	Wind = {
		spark = { colors = { hex("F4FFFB"), hex("A9F5DC") }, life = 1.4, speed = 1.4, rise = 0.5, size = 0.28, spin = 60, rate = 0.6 },
		haze = { color = hex("CFFFF0"), life = 2.4, speed = 1.2, rise = 0.3, size = 3.4, transparency = 0.8, rate = 0.5 },
		light = hex("7FE8CC"),
	},
	Ice = {
		spark = { colors = { hex("F7FEFF"), hex("BFEFFF"), hex("C9C2FF") }, life = 2.0, speed = 0.7, rise = -1.2, size = 0.42, spin = 90, rate = 1.1 },
		haze = { color = hex("D8F4FF"), life = 2.8, speed = 0.4, rise = -2.2, size = 3.8, transparency = 0.78, rate = 0.45 }, -- sương lạnh chảy xuống chân
		light = hex("9AD8FF"),
	},
	Storm = {
		spark = { colors = { hex("FFFBD6"), hex("FFE45C"), hex("C8F04A") }, life = 0.5, speed = 5, rise = -6, size = 0.36, spin = 300, rate = 1 },
		haze = { color = hex("A98BFF"), life = 1.4, speed = 0.4, rise = 0.8, size = 2.4, transparency = 0.9, rate = 0.2 },
		light = hex("B69CFF"),
	},
}
local GOLD = hex("FFD95A")
local RING = "rbxasset://textures/particles/explosion01_shockwave_main.dds"
-- Bảy sắc đậm (nền sáng làm màu nhạt đi nên chọn màu bão hoà)
local RAINBOW_STOPS = { hex("FF3B30"), hex("FF9500"), hex("FFE000"), hex("30D158"), hex("00B4FF"), hex("5B5BFF"), hex("C040FF") }
-- độ trong nền của Beam từng loại (1 - độ đục tối đa)
local BASE = { glow = 0.30, gold = 0.22, rainbow = 0.05 } :: { [string]: number }
-- Độ hiện diện từng hệ (Lửa là chuẩn): bề rộng Beam, độ đục Beam, lượng hơi sáng, lượng tàn sáng. Gió/Băng nền nhạt nên cần mạnh hơn.
local PRES = {
	Fire = { w = 1, base = 1, haze = 1, spark = 1 },
	Wind = { w = 1.75, base = 0.78, haze = 2.4, spark = 1.7 },
	Ice = { w = 1.8, base = 0.74, haze = 2.8, spark = 2.4 },
	Storm = { w = 1.25, base = 0.9, haze = 1.4, spark = 1.3 },
} :: { [string]: { w: number, base: number, haze: number, spark: number } }
-- LightEmission cao trên nền sáng làm màu bạc đi: dải bảy sắc và ray vàng để thấp hơn
local EMIT = { glow = 0.9, gold = 0.5, rainbow = 0 } :: { [string]: number }

-- Beam: dải sáng mềm (texture mây khói của Roblox) nối các điểm bám sống lưng; vòng sáng mờ sau đầu. Dựng một lần lúc attach.
type Cord = { rail: AuraChoreo.Rail, atts: { Attachment }, beams: { Beam }, last: number, on: boolean }
local function newBeam(parent: Instance, a0: Attachment, a1: Attachment, texture: string, color: ColorSequence, emission: number): Beam
	local beam = Instance.new("Beam")
	beam.Attachment0, beam.Attachment1 = a0, a1
	beam.Texture = texture
	beam.FaceCamera = true
	beam.LightEmission = emission
	beam.LightInfluence = 0
	beam.Segments = 1
	beam.Color = color
	beam.Transparency = NumberSequence.new(1)
	beam.Enabled = false
	beam.Parent = parent
	return beam
end

type Rig = { part: Part, spark: ParticleEmitter, haze: ParticleEmitter, light: PointLight? }
local rigs: { Rig } = {}
local random = Random.new()

local function emitter(parent: Part, texture: string): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	e.Texture = texture
	e.Shape = Enum.ParticleEmitterShape.Box
	e.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
	e.EmissionDirection = Enum.NormalId.Top
	e.LightInfluence = 0
	e.Enabled = false
	e.Parent = parent
	return e
end

local function newRig(): Rig
	local part = Common.anchorPart("HaoQuangHat", Vector3.new(4, 3, 18))
	local spark = emitter(part, Common.TEXTURE.spark)
	spark.SpreadAngle = Vector2.new(70, 70)
	local haze = emitter(part, Common.TEXTURE.smoke)
	haze.EmissionDirection = Enum.NormalId.Back -- hơi trôi về phía đuôi
	haze.SpreadAngle = Vector2.new(25, 25)
	haze.Rotation = NumberRange.new(0, 360)
	haze.RotSpeed = NumberRange.new(-15, 15)
	haze.Transparency = Common.sequence({ { 0, 1 }, { 0.25, 0 }, { 1, 1 } }) -- nhân với trong suốt nền ở update
	return { part = part, spark = spark, haze = haze, light = nil }
end

local rayParams: RaycastParams? = nil
local function groundAt(x: number, y: number, z: number): number
	local params = rayParams or RaycastParams.new()
	rayParams = params
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { Common.getFolder() }
	local hit = Workspace:Raycast(Vector3.new(x, y + 2, z), Vector3.new(0, -5, 0), params)
	return if hit then hit.Position.Y else y
end

function Aura.attach(dragon: any, element: string, opts: Options): Handle
	local quality = if AuraChoreo.QUALITY[opts.quality] then opts.quality else "Medium"
	local kind = if AuraChoreo.HALO[element] then element else "Fire"
	local level = AuraChoreo.QUALITY[quality]
	local reader = SpineReader.new(dragon, level.samples, false)
	local choreo = AuraChoreo.new(kind, reader.body, Common.META, groundAt, {
		quality = quality, rarity = opts.rarity, reduced = opts.reduced == true, mine = opts.mine == true, seed = random:NextNumber(0, 50),
	})
	Common.need(AuraChoreo.meshes(kind, opts.rarity, quality))
	local stage = Common.newStage()
	local fx = FX[kind]
	local pres = PRES[kind]
	local holder = Common.anchorPart("HaoQuangTia", Vector3.new(1, 1, 1))
	holder.Parent = Common.getFolder()
	local emission = if opts.reduced then 0.35 else 0.9
	local cords: { Cord } = {}
	for _, rail in choreo.rails do
		local atts: { Attachment } = {}
		for i = 1, rail.n do
			local a = Instance.new("Attachment")
			a.Parent = holder
			atts[i] = a
		end
		local color = if rail.kind == "gold" then ColorSequence.new(GOLD) else ColorSequence.new(fx.light)
		local beams: { Beam } = {}
		for i = 1, rail.n - 1 do
			local c = if rail.kind == "rainbow" then ColorSequence.new(RAINBOW_STOPS[rail.hue + 1]) else color
			beams[i] = newBeam(holder, atts[i], atts[i + 1], Common.TEXTURE.smoke, c, if opts.reduced then 0.1 else EMIT[rail.kind])
			if rail.kind == "rainbow" then
				beams[i].Brightness = 2.5 -- màu đậm trên nền sáng (đã thử trong Studio: Brightness 1 + LightEmission 0,18 bị nhạt)
			end
		end
		table.insert(cords, { rail = rail, atts = atts, beams = beams, last = 2, on = false })
	end
	-- chim Lạc: mỗi con kéo một vệt sáng mỏng (Trail) mờ dần
	type Streak = { a0: Attachment, a1: Attachment, trail: Trail, on: boolean }
	local streaks: { Streak } = {}
	for _ = 1, #choreo.birds do
		local a0, a1 = Instance.new("Attachment"), Instance.new("Attachment")
		a0.Parent, a1.Parent = holder, holder
		local trail = Instance.new("Trail")
		trail.Attachment0, trail.Attachment1 = a0, a1
		trail.Lifetime = 0.7
		trail.MinLength = 0.05
		trail.FaceCamera = true
		trail.LightEmission = 0.6
		trail.LightInfluence = 0
		trail.Color = ColorSequence.new(hex("FFE98A"), hex("F2A81D"))
		trail.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(1, 1) })
		trail.WidthScale = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(1, 0.15) })
		trail.Enabled = false
		trail.Parent = holder
		table.insert(streaks, { a0 = a0, a1 = a1, trail = trail, on = false })
	end
	local ringA, ringB = Instance.new("Attachment"), Instance.new("Attachment")
	ringA.Parent, ringB.Parent = holder, holder
	local ring = newBeam(holder, ringA, ringB, RING, ColorSequence.new(fx.light), emission)
	local ringLast = 2
	local rig: Rig? = nil
	local sparkRate, hazeRate, lightGoal = 0, 0, 0
	local alive, broken = true, 0
	if level.particles > 0 then
		local made = table.remove(rigs) or newRig()
		local colors = table.clone(fx.spark.colors)
		if opts.rarity == "Legendary" or opts.rarity == "Mythic" then
			table.insert(colors, 1, GOLD)
		end
		local spark, haze = made.spark, made.haze
		spark.Color = Common.steps(colors)
		spark.Lifetime = NumberRange.new(fx.spark.life * 0.75, fx.spark.life)
		spark.Speed = NumberRange.new(fx.spark.speed * 0.5, fx.spark.speed)
		spark.Acceleration = Vector3.new(0, fx.spark.rise, 0)
		spark.RotSpeed = NumberRange.new(-fx.spark.spin, fx.spark.spin)
		spark.Size = Common.sequence({ { 0, 0 }, { 0.15, fx.spark.size, fx.spark.size * 0.4 }, { 1, 0 } })
		spark.LightEmission = if opts.reduced then 0 else 0.5
		haze.Color = ColorSequence.new(fx.haze.color)
		haze.Lifetime = NumberRange.new(fx.haze.life * 0.7, fx.haze.life)
		haze.Speed = NumberRange.new(fx.haze.speed * 0.5, fx.haze.speed)
		haze.Acceleration = Vector3.new(0, fx.haze.rise, 0)
		haze.Size = Common.sequence({ { 0, fx.haze.size * 0.5 }, { 1, fx.haze.size * 1.4 } })
		haze.LightEmission = if opts.reduced then 0.1 else 0.55
		haze.Transparency = Common.sequence({ { 0, 1 }, { 0.3, fx.haze.transparency }, { 1, 1 } })
		-- đèn: tối đa một cái và chỉ cho rồng của mình
		if opts.mine and not opts.reduced then
			local light = made.light or Instance.new("PointLight")
			light.Color = fx.light
			light.Range = 16
			light.Brightness = 0
			light.Shadows = false
			light.Parent = made.part
			made.light = light
		elseif made.light then
			made.light.Brightness = 0
		end
		made.part.Parent = Common.getFolder()
		rig = made
	end

	local function drop()
		stage.destroy()
		holder:Destroy()
		local made = rig
		if made then
			made.spark.Enabled = false
			made.spark:Clear()
			made.haze.Enabled = false
			made.haze:Clear()
			if made.light then
				made.light.Brightness = 0
			end
			made.part.Parent = nil
			table.insert(rigs, made)
			rig = nil
		end
	end

	local handle = {}
	function handle.Update(_self: Handle, dt: number, info: Info)
		if not alive or dt ~= dt or dt <= 0 then
			return
		end
		if info.distance < 260 and not reader:read() then
			-- rồng đang bị thay thân: chờ vài khung rồi mới tự dọn
			broken += 1
			if broken > 30 then
				alive = false
				drop()
			end
			return
		end
		broken = 0
		local camera = Workspace.CurrentCamera
		local eye = if camera then camera.CFrame.Position else Vector3.zero
		stage.begin(Vector3.zero)
		local ok, shown = pcall(choreo.step, dt, info, eye.X, eye.Y, eye.Z, stage :: any)
		stage.finish()
		Common.flush()
		if not ok then
			warn("[Vfx] hào quang lỗi, đã dọn: " .. tostring(shown))
			alive = false
			drop()
			return
		end
		-- Beam: ray khí dọc thân + vòng sáng sau đầu
		for _, cord in cords do
			local rail = cord.rail
			local visible = rail.tr < 0.985
			if visible ~= cord.on then
				cord.on = visible
				for _, beam in cord.beams do
					beam.Enabled = visible
				end
			end
			if visible then
				for i = 1, rail.n do
					cord.atts[i].WorldPosition = Vector3.new(rail.x[i], rail.y[i], rail.z[i])
				end
				local base = BASE[rail.kind] * (if rail.kind == "glow" then pres.base else 1)
				-- dải bảy sắc gần như đặc để đọc ra màu trên nền sáng
				local tr = if rail.kind == "rainbow" then 0.3 * rail.tr else base + (1 - base) * rail.tr
				local wide = if rail.kind == "glow" then pres.w else 1
				for i, beam in cord.beams do
					beam.Width0, beam.Width1 = rail.w[i] * wide, rail.w[i + 1] * wide
					if math.abs(tr - cord.last) > 0.015 then
						beam.Transparency = NumberSequence.new(tr)
					end
				end
				if math.abs(tr - cord.last) > 0.015 then
					cord.last = tr
				end
			end
		end
		for i, streak in streaks do
			local bird = choreo.birds[i]
			local on = bird.vis > 0.08
			if on ~= streak.on then
				streak.on = on
				if on then
					streak.trail:Clear()
				end
				streak.trail.Enabled = on
			end
			if on then
				streak.a0.WorldPosition = Vector3.new(bird.x, bird.y + 0.4, bird.z)
				streak.a1.WorldPosition = Vector3.new(bird.x, bird.y - 0.4, bird.z)
			end
		end
		local halo = choreo.halo
		local ringOn = halo.tr < 0.985
		if ring.Enabled ~= ringOn then
			ring.Enabled = ringOn
		end
		if ringOn then
			local half = halo.size * 0.5
			ringA.WorldPosition = Vector3.new(halo.x + halo.ux * half, halo.y + halo.uy * half, halo.z + halo.uz * half)
			ringB.WorldPosition = Vector3.new(halo.x - halo.ux * half, halo.y - halo.uy * half, halo.z - halo.uz * half)
			ring.Width0, ring.Width1 = halo.size, halo.size
			local tr = 0.18 + 0.82 * halo.tr
			if math.abs(tr - ringLast) > 0.015 then
				ringLast = tr
				ring.Transparency = NumberSequence.new(tr)
			end
		end
		local made = rig
		if made then
			local amount = (shown :: number) * (0.35 + 0.65 * choreo.power()) * (if opts.reduced then 0.5 else 1)
			local on = amount > 0.05 and info.distance < 90
			if made.spark.Enabled ~= on then
				made.spark.Enabled = on
				made.haze.Enabled = on
			end
			if on then
				local scale = level.particles / 84
				local want = 84 * scale * fx.spark.rate * pres.spark / fx.spark.life * amount
				if math.abs(want - sparkRate) > 2 then
					sparkRate = want
					made.spark.Rate = want
				end
				local wantHaze = 30 * scale * fx.haze.rate * pres.haze / fx.haze.life * amount
				if math.abs(wantHaze - hazeRate) > 1 then
					hazeRate = wantHaze
					made.haze.Rate = wantHaze
				end
				-- thân sau yên: hạt không rơi vào vùng người cưỡi
				local body = reader.body
				local p = body.P[math.floor(body.n * 0.62)]
				made.part.CFrame = CFrame.lookAlong(Vector3.new(p[1], p[2], p[3]), Vector3.new(p[10], p[11], p[12]))
			end
			local light = made.light
			if light then
				lightGoal = if on then (0.35 + 0.65 * choreo.power()) * amount * 1.2 else 0
				light.Brightness += (lightGoal - light.Brightness) * math.min(1, dt * 6)
			end
		end
	end
	function handle.SetVisible(_self: Handle, on: boolean)
		choreo.show(on)
	end
	function handle.Pulse(_self: Handle)
		choreo.pulse()
		local made = rig
		if made and made.spark.Enabled then
			made.spark:Emit(if quality == "High" then 6 else 3)
		end
	end
	function handle.Destroy(_self: Handle)
		if alive then
			alive = false
			drop()
		end
	end
	return handle :: Handle
end

return Aura
