--!strict
-- Moment: chạy một hiệu ứng ngắn từ MomentChoreo: mesh, một bộ hạt dùng lại, một đèn, tự dọn kể cả khi lỗi.
local Common = require(script.Parent.Common)
local MomentChoreo = require(script.Parent.MomentChoreo)

local Moment = {}

export type Options = { quality: string, reduced: boolean }
export type Spec = {
	element: string, seconds: number, yaw: number, scale: number?,
	meshes: { string },
	draw: (t: number, frame: MomentChoreo.Frame, stage: Common.Stage) -> (),
	origin: (t: number) -> Vector3, -- gốc hiệu ứng mỗi khung
	colors: { Color3 },
	sparks: { { number } }?, -- { giây, số hạt ở mức Cao, cao so với gốc }
	kick: { number }?, -- { giây, độ mạnh }
	light: ((t: number) -> number)?, -- 0..1, phải lên xuống mượt
}

local COUNT: { [string]: number } = { High = 1, Medium = 0.55, Light = 0.25, Potato = 0.1 }
type Rig = { part: Part, sparks: ParticleEmitter, light: PointLight }
local rigs: { Rig } = {}
local random = Random.new()
local hex = Color3.fromHex
Moment.COLORS = {
	Fire = { hex("FFF1B8"), hex("FFC23D"), hex("FF7A2F"), hex("D93A2B") },
	Wind = { hex("F4FFFB"), hex("A9F5DC"), hex("4FD8B8") },
	Ice = { hex("F7FEFF"), hex("BFEFFF"), hex("C9C2FF") },
	Storm = { hex("FFFBD6"), hex("FFE45C"), hex("C8F04A"), hex("8E6BE8") },
} :: { [string]: { Color3 } }

-- Mỗi cỡ mới của MeshPart bắt Roblox dựng thêm một bản mesh (đo thật: ~8 ms/khung nếu đổi mỗi khung). Mọi khoảnh khắc
-- (lên rồng, trứng nở, tiến hóa) vẽ qua bản bọc này: hệ số phóng chỉ có các bậc thưa 20%, còn lại để độ trong và xoay lo.
local COARSE = math.log(1.2)
local function coarse(x: number): number
	return if x <= 0.03 then 0.03 else math.exp(math.floor(math.log(x) / COARSE + 0.5) * COARSE)
end
local function sparse(stage: Common.Stage): Common.Stage
	local put, rigid, skin = stage.put, stage.rigid, stage.skin
	local wrapped = table.clone(stage :: any)
	wrapped.put = function(slot, mesh, mode, x, y, z, a, b, c, sx, sy, sz, transparency, r, g, b2)
		return put(slot, mesh, mode, x, y, z, a, b, c, coarse(sx), coarse(sy), coarse(sz), transparency, r, g, b2)
	end
	wrapped.rigid = function(slot, mesh, sx, sy, sz, transparency, r, g, b)
		return rigid(slot, mesh, coarse(sx), coarse(sy), coarse(sz), transparency, r, g, b)
	end
	wrapped.skin = function(slot, mesh, x, y, z, size, transparency, r, g, b, count)
		return skin(slot, mesh, x, y, z, coarse(size), transparency, r, g, b, count)
	end
	return wrapped :: any
end

local function newRig(): Rig
	local part = Common.anchorPart("KhoanhKhacHat", Vector3.new(2, 1, 2))
	local sparks = Instance.new("ParticleEmitter")
	sparks.Texture = Common.TEXTURE.spark
	sparks.EmissionDirection = Enum.NormalId.Top
	sparks.SpreadAngle = Vector2.new(75, 75)
	sparks.Lifetime = NumberRange.new(0.5, 0.95)
	sparks.RotSpeed = NumberRange.new(-240, 240)
	sparks.Drag = 1.5
	sparks.LightInfluence = 0
	sparks.Enabled = false
	sparks.Parent = part
	local light = Instance.new("PointLight")
	light.Shadows = false
	light.Enabled = false
	light.Parent = part
	return { part = part, sparks = sparks, light = light }
end

function Moment.play(spec: Spec, opts: Options)
	local quality = if COUNT[opts.quality] then opts.quality else "Medium"
	local reduced = opts.reduced == true
	Common.need(spec.meshes)
	local scale = spec.scale or 1
	local frame: MomentChoreo.Frame = {
		quality = quality, reduced = reduced, element = if Moment.COLORS[spec.element] then spec.element else "Fire",
		seed = random:NextNumber(0, 40), yaw = spec.yaw, scale = 1,
	}
	local raw = Common.newStage()
	local stage = sparse(raw)
	local rig = table.remove(rigs) or newRig()
	rig.sparks.Color = Common.steps(spec.colors)
	rig.sparks.Size = Common.sequence({ { 0, 0.9 * scale, 0.4 * scale }, { 1, 0 } })
	rig.sparks.Speed = NumberRange.new(9 * scale, 24 * scale)
	rig.sparks.Acceleration = Vector3.new(0, -26 * scale, 0)
	rig.sparks.LightEmission = if reduced then 0 else 0.35
	rig.light.Color = spec.colors[math.min(2, #spec.colors)]
	rig.light.Range = math.min(50, 34 * scale)
	rig.part.Parent = Common.getFolder()
	local t, fired, kicked = 0, 0, false
	local origin = spec.origin(0)

	Common.run(function(dt: number): boolean
		t += math.min(dt, 0.1)
		if t >= spec.seconds then
			return false
		end
		origin = spec.origin(t)
		local kick = spec.kick
		if kick and not kicked and t >= kick[1] then
			kicked = true
			Common.kick(origin, kick[2], 0.26, reduced)
		end
		local sparks = spec.sparks
		if sparks then
			while sparks[fired + 1] and t >= sparks[fired + 1][1] do
				fired += 1
				local burst = sparks[fired]
				rig.part.CFrame = CFrame.new(origin + Vector3.new(0, (burst[3] or 1) * scale, 0))
				rig.sparks:Emit(math.floor(burst[2] * COUNT[quality] * (if reduced then 0.5 else 1)))
			end
		end
		local light = spec.light
		if light and quality ~= "Light" then
			local power = light(t) * (if reduced then 0.4 else 1)
			rig.light.Enabled = power > 0.02
			rig.light.Brightness = 1.4 * power
		end
		stage.begin(origin, scale)
		spec.draw(t, frame, stage)
		stage.finish()
		return true
	end, function()
		raw.destroy()
		rig.light.Enabled = false
		rig.sparks:Clear()
		rig.part.Parent = nil
		table.insert(rigs, rig)
	end)
end

return Moment
