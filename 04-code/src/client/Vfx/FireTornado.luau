--!strict
-- FireTornado (Lốc Lửa): hơi Lửa + hơi Gió hợp lại. Dài 4 giây, cao 40 stud, chỉ chạy ở client.
-- Mọi mốc thời gian và chuyển động nằm ở Choreo.luau; file này chỉ ráp MeshPart, hạt, đèn và camera.
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")

local Choreo = require(script.Parent.Choreo)
local Common = require(script.Parent.Common)

local FireTornado = {}

export type Options = { quality: string, reduced: boolean, from: { Vector3 }?, scale: number? }

local TIME = Choreo.TIME
local LOWER: { [string]: string } = { High = "Medium", Medium = "Light", Light = "Light", Potato = "Potato" }
local CORE, LIGHT, MID, DARK, INK =
	Color3.fromHex("FFF1B8"), Color3.fromHex("FFC23D"), Color3.fromHex("FF7A2F"), Color3.fromHex("D93A2B"), Color3.fromHex("4A1420")

----------------------------------------------------------------- bộ hạt + đèn, dùng lại qua kho
type Rig = { scale: number, base: Part, hit: Part, embers: ParticleEmitter, smoke: ParticleEmitter, sparks: ParticleEmitter, light: PointLight }
local rigs: { Rig } = {}
local active = 0
local random = Random.new()

local function newRig(): Rig
	local base = Common.anchorPart("LocLuaHat", Vector3.new(13, 1, 13))
	local hit = Common.anchorPart("LocLuaTrung", Vector3.new(4, 1, 4))

	local embers = Instance.new("ParticleEmitter")
	embers.Texture = Common.TEXTURE.spark
	embers.Color = Common.steps({ CORE, LIGHT, MID, DARK })
	embers.Size = Common.sequence({ { 0, 0.5 }, { 0.3, 1.5, 0.5 }, { 1, 0 } })
	embers.Lifetime = NumberRange.new(1.0, 1.4)
	embers.Speed = NumberRange.new(16, 34)
	embers.SpreadAngle = Vector2.new(24, 24)
	embers.Acceleration = Vector3.new(0, 9, 0)
	embers.RotSpeed = NumberRange.new(-180, 180)
	embers.EmissionDirection = Enum.NormalId.Top
	embers.LightInfluence = 0
	embers.Enabled = false
	embers.Parent = base

	local smoke = Instance.new("ParticleEmitter")
	smoke.Texture = Common.TEXTURE.smoke
	smoke.Color = ColorSequence.new(INK)
	smoke.Size = Common.sequence({ { 0, 2.5 }, { 0.4, 5.5, 1 }, { 1, 7 } })
	smoke.Transparency = Common.sequence({ { 0, 0.55 }, { 0.5, 0.7 }, { 1, 1 } })
	smoke.Lifetime = NumberRange.new(0.7, 1.0)
	smoke.Speed = NumberRange.new(8, 14)
	smoke.SpreadAngle = Vector2.new(80, 80)
	smoke.Rotation = NumberRange.new(0, 360)
	smoke.EmissionDirection = Enum.NormalId.Top
	smoke.LightInfluence = 0
	smoke.ZOffset = -3
	smoke.Enabled = false
	smoke.Parent = base

	local sparks = Instance.new("ParticleEmitter")
	sparks.Texture = Common.TEXTURE.spark
	sparks.Color = Common.steps({ CORE, LIGHT, MID })
	sparks.Size = Common.sequence({ { 0, 1.7, 0.4 }, { 1, 0 } })
	sparks.Lifetime = NumberRange.new(0.35, 0.55)
	sparks.Speed = NumberRange.new(20, 38)
	sparks.SpreadAngle = Vector2.new(62, 62)
	sparks.Acceleration = Vector3.new(0, -70, 0)
	sparks.EmissionDirection = Enum.NormalId.Top
	sparks.LightInfluence = 0
	sparks.Enabled = false
	sparks.Parent = hit

	local light = Instance.new("PointLight")
	light.Color = LIGHT
	light.Range = 48
	light.Shadows = false
	light.Enabled = false
	light.Parent = base
	return { scale = 1, base = base, hit = hit, embers = embers, smoke = smoke, sparks = sparks, light = light }
end

-- cỡ hạt, tốc độ, tầm đèn theo tỉ lệ của lốc
local function fitRig(rig: Rig, scale: number)
	if math.abs(rig.scale - scale) < 0.01 then
		return
	end
	rig.scale = scale
	rig.base.Size = Vector3.new(13 * scale, 1, 13 * scale)
	rig.embers.Size = Common.sequence({ { 0, 0.5 * scale }, { 0.3, 1.5 * scale, 0.5 * scale }, { 1, 0 } })
	rig.embers.Speed = NumberRange.new(16 * scale, 34 * scale)
	rig.smoke.Size = Common.sequence({ { 0, 2.5 * scale }, { 0.4, 5.5 * scale, scale }, { 1, 7 * scale } })
	rig.smoke.Speed = NumberRange.new(8 * scale, 14 * scale)
	rig.sparks.Size = Common.sequence({ { 0, 1.7 * scale, 0.4 * scale }, { 1, 0 } })
	rig.sparks.Speed = NumberRange.new(20 * scale, 38 * scale)
	rig.light.Range = 48 * scale
end

----------------------------------------------------------------- tìm mặt đất dưới điểm trúng
local function groundUnder(position: Vector3): Vector3
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local ignore: { Instance } = { Common.getFolder() }
	for _, player in Players:GetPlayers() do
		if player.Character then
			table.insert(ignore, player.Character)
		end
	end
	params.FilterDescendantsInstances = ignore
	local result = Workspace:Raycast(position + Vector3.new(0, 3, 0), Vector3.new(0, -20, 0), params)
	if result and result.Instance.Anchored and result.Normal.Y > 0.7 then
		return result.Position
	end
	return position
end

local function relative(from: { Vector3 }?, i: number, ground: Vector3, right: Vector3, scale: number): Choreo.Vec
	local point = from and from[i]
	local offset = if point then (point - ground) / scale else right * (if i == 1 then -20 else 20) + Vector3.new(0, 5, 0)
	return { x = offset.X, y = offset.Y, z = offset.Z }
end

function FireTornado.play(position: Vector3, opts: Options)
	local quality = if Choreo.QUALITY[opts.quality] then opts.quality else "Medium"
	-- nhiều lốc cùng lúc: từ cái thứ 3 trở đi hạ một mức để giữ khung hình
	if active >= 2 then
		quality = LOWER[quality]
	end
	local level = Choreo.QUALITY[quality]
	local reduced = opts.reduced == true
	local scale = math.clamp(opts.scale or 1, 0.2, 3)
	active += 1

	task.spawn(function()
		-- lần đầu chưa có mesh: chờ tối đa 0,3 s rồi vẫn chạy khớp giờ; mảnh nào dựng xong sẽ hiện sau
		local asked = os.clock()
		local ready = false
		task.spawn(function()
			Common.preload(quality)
			ready = true
		end)
		while not ready and os.clock() - asked < 0.3 do
			task.wait()
		end
		local t = os.clock() - asked
		if t < 0.05 then
			t = 0
		end

		local ground = groundUnder(position)
		local camera = Workspace.CurrentCamera
		local toCamera = if camera then camera.CFrame.Position - ground else Vector3.new(0, 0, 40)
		local right = if camera then camera.CFrame.RightVector else Vector3.xAxis
		local options: Choreo.TornadoOpts = {
			quality = quality,
			reduced = reduced,
			from = { relative(opts.from, 1, ground, right, scale), relative(opts.from, 2, ground, right, scale) },
			view = math.atan2(-toCamera.Z, toCamera.X), -- đầu rồng ghé về phía người xem
			seed = random:NextNumber(0, 60), -- không lần nào giống lần nào
		}
		local lifetime = if level.afterglow then TIME.total else 3.1 -- mức Light bỏ phần dư âm nên dọn sớm
		local flashAsked = false
		local kicked = false

		local stage = Common.newStage()
		local rig = table.remove(rigs) or newRig()
		local folder = Common.getFolder()
		local few = if reduced then 0.5 else 1
		fitRig(rig, scale)
		rig.base.CFrame = CFrame.new(ground + Vector3.new(0, scale, 0))
		rig.hit.CFrame = rig.base.CFrame
		rig.embers.Rate = level.embers * few / 1.2
		rig.embers.LightEmission = if reduced then 0 else 0.35
		rig.smoke.Rate = level.smoke * few / 0.85
		rig.base.Parent = folder
		rig.hit.Parent = folder
		local perHit = math.floor(level.sparks * few / 2) -- hai nhịp gối nhau nên chia đôi
		local hitDone = 0

		Common.run(function(dt: number): boolean
			t += dt
			if t >= lifetime then
				return false
			end

			if not flashAsked and t >= TIME.impactStart then
				flashAsked = true
				if not options.reduced and not Common.allowFlash() then
					options.reduced = true -- bỏ khung va đập này, giữ giới hạn chớp
				end
			end
			if not kicked and t >= TIME.impactStart then
				kicked = true
				Common.kick(ground, 0.9 * scale, TIME.kick, reduced)
			end

			stage.begin(ground, scale)
			Choreo.tornado(t, options, stage.put, stage.skin)
			stage.finish()

			local blowing = t > 0.42 and t < TIME.bodyEnd
			-- miệng phun tàn lửa nghiêng và xoay theo lốc nên hạt bay lên thành đường xoắn
			rig.base.CFrame = CFrame.new(ground + Vector3.new(0, scale, 0)) * CFrame.Angles(0, t * 9, 0) * CFrame.Angles(0.42, 0, 0)
			rig.embers.Enabled = blowing and level.embers > 0
			rig.smoke.Enabled = blowing and level.smoke > 0
			if level.light then
				local power = math.clamp((t - 0.3) * 5, 0, 1) * math.clamp((3.6 - t) / 1.1, 0, 1) -- lên/xuống mượt, không chớp
				rig.light.Enabled = power > 0.01
				rig.light.Brightness = power * (if reduced then 0.3 else 0.6)
			end
			local index = math.floor((t - TIME.burstEnd) / TIME.hitEvery + 1e-4) + 1
			if index > hitDone and t >= TIME.burstEnd and t < TIME.bodyEnd + 0.05 then
				hitDone = index
				local a = options.view + 0.5 + index * 2.39996 + options.seed
				rig.hit.CFrame = CFrame.new(ground + Vector3.new(math.cos(a) * 10, 1, -math.sin(a) * 10) * scale)
				rig.sparks:Emit(perHit)
			end
			return true
		end, function()
			active -= 1
			stage.destroy()
			rig.embers.Enabled = false
			rig.smoke.Enabled = false
			rig.light.Enabled = false
			rig.embers:Clear()
			rig.smoke:Clear()
			rig.sparks:Clear()
			rig.base.Parent = nil
			rig.hit.Parent = nil
			table.insert(rigs, rig)
		end)
	end)
end

return FireTornado
