--!strict
-- Aura: hào quang luôn chạy quanh rồng Trưởng thành. Hình khối nằm ở AuraChoreo, file này lo mesh, hạt và dọn dẹp.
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
type Dust = { colors: { Color3 }, life: number, speed: number, rise: number, size: number, spin: number }
local DUST: { [string]: Dust } = {
	Fire = { colors = { hex("FFF1B8"), hex("FFC23D"), hex("FF7A2F"), hex("D93A2B") }, life = 1.5, speed = 1.6, rise = 5, size = 0.62, spin = 160 },
	Wind = { colors = { hex("F4FFFB"), hex("A9F5DC") }, life = 1.3, speed = 1.2, rise = 0.6, size = 0.42, spin = 60 },
	Ice = { colors = { hex("F7FEFF"), hex("BFEFFF"), hex("C9C2FF") }, life = 1.9, speed = 0.8, rise = -1.6, size = 0.55, spin = 90 },
	Storm = { colors = { hex("FFFBD6"), hex("FFE45C"), hex("C8F04A") }, life = 0.45, speed = 7, rise = -9, size = 0.5, spin = 400 },
}
local GOLD = { hex("FFF7CF"), hex("FFD95A"), hex("F2A81D") }

type Rig = { part: Part, dust: ParticleEmitter }
local rigs: { Rig } = {}
local random = Random.new()

local function newRig(): Rig
	local part = Common.anchorPart("HaoQuangHat", Vector3.new(4, 3, 20))
	local dust = Instance.new("ParticleEmitter")
	dust.Texture = Common.TEXTURE.spark
	dust.Shape = Enum.ParticleEmitterShape.Box
	dust.EmissionDirection = Enum.NormalId.Top
	dust.SpreadAngle = Vector2.new(70, 70)
	dust.LightInfluence = 0
	dust.Enabled = false
	dust.Parent = part
	return { part = part, dust = dust }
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
	local reader = SpineReader.new(dragon, level.samples, level.steps > 0)
	local choreo = AuraChoreo.new(kind, reader.body, Common.META, groundAt, {
		quality = quality, rarity = opts.rarity, reduced = opts.reduced == true, mine = opts.mine == true, seed = random:NextNumber(0, 50),
	})
	Common.need(AuraChoreo.meshes(kind, opts.rarity))
	local stage = Common.newStage()
	local rig: Rig? = nil
	local rate = 0
	local alive, broken = true, 0
	local dust = DUST[kind]
	if level.particles > 0 then
		local made = table.remove(rigs) or newRig()
		local colors = table.clone(dust.colors)
		if opts.rarity == "Legendary" or opts.rarity == "Mythic" then
			table.insert(colors, 1, GOLD[2])
		end
		made.dust.Color = Common.steps(colors)
		made.dust.Lifetime = NumberRange.new(dust.life * 0.75, dust.life)
		made.dust.Speed = NumberRange.new(dust.speed * 0.5, dust.speed)
		made.dust.Acceleration = Vector3.new(0, dust.rise, 0)
		made.dust.RotSpeed = NumberRange.new(-dust.spin, dust.spin)
		made.dust.Size = Common.sequence({ { 0, 0 }, { 0.15, dust.size, dust.size * 0.4 }, { 1, 0 } })
		made.dust.LightEmission = if opts.reduced then 0 else 0.3
		made.part.Parent = Common.getFolder()
		rig = made
	end

	local function drop()
		stage.destroy()
		local made = rig
		if made then
			made.dust.Enabled = false
			made.dust:Clear()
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
		local made = rig
		if made then
			local amount = (shown :: number) * (0.35 + 0.65 * choreo.power()) * (if opts.reduced then 0.5 else 1)
			local on = amount > 0.05 and info.distance < 90
			if made.dust.Enabled ~= on then
				made.dust.Enabled = on
			end
			if on then
				local want = level.particles / dust.life * amount
				if math.abs(want - rate) > 3 then
					rate = want
					made.dust.Rate = want
				end
				local p = reader.body.P[math.floor(reader.body.n * 0.55)]
				made.part.CFrame = CFrame.lookAlong(Vector3.new(p[1], p[2], p[3]), Vector3.new(p[10], p[11], p[12]))
			end
		end
	end
	function handle.SetVisible(_self: Handle, on: boolean)
		choreo.show(on)
	end
	function handle.Pulse(_self: Handle)
		choreo.pulse()
		local made = rig
		if made and made.dust.Enabled then
			made.dust:Emit(if quality == "High" then 6 else 3)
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
