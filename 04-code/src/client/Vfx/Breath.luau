--!strict
-- Breath: hơi thở thường của rồng, luôn là một dòng chảy liền uốn theo miệng.
-- Giữ bao lâu cũng được: mảnh dùng xoay vòng, không mảnh nào đổi Size, vệt nhớ có hạn.
-- Lửa = lõi nhọn và lưỡi lửa bung ngọn ra ngoài; Gió = dải lụa xoắn quanh một dòng; Băng = dải sương, mảnh băng, hoa tuyết;
-- Sét = tia gấp khúc chạy dọc dòng, cầu điện (độ sáng giữ đều, không chớp).
-- getScale: độ to của dòng hơi, 1 là thường (Cộng Hưởng dùng 1,7 trong 6 giây); đổi giữa chừng được.
-- Bám theo getMouth/getTarget mỗi khung hình. Stop() ngừng phun, phần đang bay chạy nốt rồi tự dọn.
local Choreo = require(script.Parent.Choreo)
local Common = require(script.Parent.Common)

local Breath = {}

export type Handle = { Stop: (self: Handle) -> () }

local hex = Color3.fromHex
local COLORS: { [string]: { Color3 } } = {
	Fire = { hex("FFF1B8"), hex("FFC23D"), hex("FF7A2F"), hex("D93A2B") },
	Wind = { hex("F4FFFB"), hex("A9F5DC"), hex("4FD8B8") },
	Ice = { hex("F7FEFF"), hex("BFEFFF"), hex("6FC8F2") },
	Storm = { hex("FFFBD6"), hex("FFE45C"), hex("C8F04A"), hex("8E6BE8") },
}

type Rig = { part: Part, sparks: ParticleEmitter }
local rigs: { Rig } = {}
local random = Random.new()

local function newRig(): Rig
	local part = Common.anchorPart("HoiThoHat", Vector3.new(0.8, 0.8, 0.8))
	local sparks = Instance.new("ParticleEmitter")
	sparks.Texture = Common.TEXTURE.spark
	sparks.EmissionDirection = Enum.NormalId.Front
	sparks.SpreadAngle = Vector2.new(9, 9)
	sparks.RotSpeed = NumberRange.new(-200, 200)
	sparks.LightInfluence = 0
	sparks.Enabled = false
	sparks.Parent = part
	return { part = part, sparks = sparks }
end

local function vec(v: Vector3): Choreo.Vec
	return { x = v.X, y = v.Y, z = v.Z }
end

function Breath.start(element: string, getMouth: () -> CFrame, getTarget: () -> Vector3, quality: string, reduced: boolean, getScale: (() -> number)?): Handle
	local name = if Choreo.QUALITY[quality] then quality else "Medium"
	local level = Choreo.QUALITY[name]
	local kind = if COLORS[element] then element else "Fire"
	local options: Choreo.BreathOpts = { element = kind, quality = name, reduced = reduced == true, seed = random:NextNumber(0, 60), stop = nil, scale = 1 }
	local breath = Choreo.newBreath(options)
	local stage = Common.newStage("phun" .. kind .. name)
	local rig = table.remove(rigs) or newRig()
	local life = Choreo.BREATH[kind]
	rig.sparks.Color = Common.steps(COLORS[kind])
	rig.sparks.Size = if kind == "Fire" then Common.sequence({ { 0, 0.4 }, { 0.4, 0.7, 0.3 }, { 1, 0 } }) else Common.sequence({ { 0, 0.2 }, { 0.5, 0.45, 0.2 }, { 1, 0 } })
	rig.sparks.LightEmission = if reduced then 0 else 0.3
	rig.sparks.Lifetime = NumberRange.new(life * 0.8, life * 1.1)
	rig.sparks.Rate = level.breathSparks * (if reduced then 0.5 else 1) / life
	rig.part.Parent = Common.getFolder()

	local t = 0
	local mouth, target = Vector3.zero, Vector3.new(0, 0, -10)
	local known = false
	local aimed = -1
	Common.need(Choreo.BREATH_MESHES[kind])

	Common.run(function(dt: number): boolean
		t += dt
		if not options.stop then
			-- rồng có thể bị huỷ giữa chừng: khi đó tự dừng, phần đang bay chạy nốt
			local ok = pcall(function()
				local newMouth, newTarget = getMouth().Position, getTarget()
				mouth, target = newMouth, newTarget
				options.scale = if getScale then getScale() else 1
			end)
			if ok then
				known = true
			else
				options.stop = t
			end
		end
		if not known then
			return options.stop == nil
		end
		local direction = target - mouth
		local distance = direction.Magnitude
		if distance > 0.1 then
			rig.part.CFrame = CFrame.lookAlong(mouth, direction)
		end
		if math.abs(distance - aimed) > 0.5 then
			aimed = distance
			rig.sparks.Speed = NumberRange.new(distance / life * 0.75, distance / life)
		end
		rig.sparks.Enabled = options.stop == nil
		stage.begin(Vector3.zero)
		local alive = breath.step(t, vec(mouth), vec(target), stage.put, stage.skin)
		stage.finish()
		return alive
	end, function()
		stage.destroy()
		rig.sparks.Enabled = false
		rig.sparks:Clear()
		rig.part.Parent = nil
		table.insert(rigs, rig)
	end)

	local handle = {}
	function handle.Stop(_self: Handle)
		if not options.stop then
			options.stop = t
		end
	end
	return handle :: Handle
end

return Breath
