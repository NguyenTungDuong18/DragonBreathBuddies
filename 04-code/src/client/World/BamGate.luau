--!strict
-- BamGate: cổng dịch chuyển bằng tre. Mẫu chung cho cổng ở sảnh (đội SAN) và ở các khu rừng tre.
--   local gate = BamGate.new("BiaRung", CFrame.new(...) * CFrame.Angles(0, yaw, 0), parent, { target = "Plaza" })
--   gate:Destroy()
-- Hình: hai cột tre buộc dây, vòm, hai đèn lồng, mặt cổng sáng (Neon) cùng hạt lấp lánh. Mặt trước nhìn về -Z của cf.
-- Chạm vào (ProximityPrompt ở máy này) thì gửi Remote Travel(target). Không đặt target thì mở bản đồ (MapPanel), thiếu bản đồ thì về sảnh.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local MeshLoader = require(ReplicatedStorage.DBB.MeshLoader)
local LeafSkin = require(script.Parent.LeafSkin)
local Remotes = require(ReplicatedStorage.DBB.Remotes)

local BamGate = {}

export type Options = {
	target: string?, -- nơi tới; nil = mở bản đồ
	mesh: string?, -- mặc định "BamGate"
	tint: Color3?, -- màu mặt cổng
	label: { vi: string, en: string }?,
}
export type Gate = { model: Model, Destroy: (Gate) -> () }

local TEXT = { vi = "Dịch chuyển", en = "Travel" }
local templates: { [string]: MeshPart } = {}

local function language(): string
	local ok, value = pcall(function()
		local settings = (require :: any)(script.Parent.Parent.Settings)
		return settings.get("language")
	end)
	return if ok and value == "en" then "en" else "vi"
end

local function original(name: string): MeshPart?
	if templates[name] then
		return templates[name]
	end
	local module = ReplicatedStorage.DBB.MeshData:FindFirstChild(name)
	if not module then
		return nil
	end
	local ok, made = pcall(function()
		return MeshLoader.create((require :: any)(module))
	end)
	if ok then
		templates[name] = made
		return made
	end
	return nil
end

local function open(target: string?)
	if target then
		Remotes.get("Travel"):FireServer(target)
		return
	end
	local opened = pcall(function()
		local panel = (require :: any)((script.Parent.Parent :: any).Ui.MapPanel)
		panel.toggle()
	end)
	if not opened then
		Remotes.get("Travel"):FireServer("Plaza")
	end
end

function BamGate.new(placeId: string, cf: CFrame, parent: Instance, options: Options?): Gate
	local opts: Options = options or {}
	local model = Instance.new("Model")
	model.Name = "BamGate_" .. placeId
	local base = original(opts.mesh or "BamGate")
	if base then
		local body = base:Clone()
		body.Name = "Khung"
		body.CanCollide = false
		body.CanQuery = false
		body.CanTouch = false
		body.CastShadow = true
		if not opts.mesh and LeafSkin.load("BambooAtlas") then
			LeafSkin.put(body, "BambooAtlas", Color3.fromRGB(255, 250, 225))
		end
		body:PivotTo(cf)
		body.Parent = model
	end
	local tint = opts.tint or Color3.fromRGB(120, 255, 200)
	-- Mặt cổng: đĩa mỏng đứng, sáng, không chặn đường (đi xuyên là tới nơi)
	local disc = Instance.new("Part")
	disc.Name = "MatCong"
	disc.Shape = Enum.PartType.Cylinder
	disc.Size = Vector3.new(0.3, 8.6, 8.6)
	disc.CFrame = cf * CFrame.new(0, 5, 0) * CFrame.Angles(0, math.pi / 2, 0)
	disc.Material = Enum.Material.Neon
	disc.Color = tint
	disc.Transparency = 0.55
	disc.Anchored = true
	disc.CanCollide = false
	disc.CanQuery = false
	disc.CanTouch = false
	disc.CastShadow = false
	disc.Parent = model
	local sparks = Instance.new("ParticleEmitter")
	sparks.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	sparks.Color = ColorSequence.new(tint)
	sparks.LightEmission = 1
	sparks.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.5), NumberSequenceKeypoint.new(1, 0) })
	sparks.Lifetime = NumberRange.new(1.2, 2)
	sparks.Rate = 14
	sparks.Speed = NumberRange.new(0.5, 1.5)
	sparks.SpreadAngle = Vector2.new(180, 180)
	sparks.Shape = Enum.ParticleEmitterShape.Disc
	sparks.ShapeInOut = Enum.ParticleEmitterShapeInOut.Outward
	sparks.Parent = disc
	-- Điểm bấm: Part vô hình trước mặt cổng
	local anchor = Instance.new("Part")
	anchor.Name = "ChoBam"
	anchor.Size = Vector3.new(1, 1, 1)
	anchor.Transparency = 1
	anchor.CFrame = cf * CFrame.new(0, 4, 0)
	anchor.Anchored = true
	anchor.CanCollide = false
	anchor.CanQuery = false
	anchor.CanTouch = false
	anchor.Parent = model
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = TEXT[language()]
	prompt.ObjectText = if opts.label then (if language() == "en" then opts.label.en else opts.label.vi) else ""
	prompt.HoldDuration = 0.35
	prompt.MaxActivationDistance = 13
	prompt.RequiresLineOfSight = false
	prompt.Triggered:Connect(function()
		open(opts.target)
	end)
	prompt.Parent = anchor
	model.Parent = parent
	local gate = { model = model } :: any
	function gate.Destroy(self: Gate)
		self.model:Destroy()
	end
	return gate :: Gate
end

return BamGate
