--!strict
-- CrystalView: phần nhìn của châu ngọc trên client: chọn mục tiêu, thanh máu, hiệu ứng vỡ.
local CollectionService = game:GetService("CollectionService")
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.DBB.Config)
local TargetRules = require(ReplicatedStorage.DBB.TargetRules)
local Bursts = require(script.Parent.Bursts)
local Palette = require(script.Parent.Palette)
local Settings = require(script.Parent.Settings)

local CrystalView = {}

type Entry = { id: string, model: Model, position: Vector3, health: number, maxHealth: number, bar: BillboardGui, fill: Frame, sparkle: ParticleEmitter }
local entries: { [string]: Entry } = {}
local connections: { [Instance]: { RBXScriptConnection } } = {}

local SHARD_COLORS = { Color3.fromRGB(140, 118, 255), Color3.fromRGB(255, 140, 208), Color3.fromRGB(196, 170, 255) }

local function isAlive(entry: Entry): boolean
	return entry.model.Parent ~= nil and entry.model:GetAttribute("Alive") == true
end

local function makeBar(pearl: BasePart): (BillboardGui, Frame)
	local bar = Instance.new("BillboardGui")
	bar.Name = "ThanhMau"
	bar.Size = UDim2.fromOffset(92, 14)
	bar.StudsOffsetWorldSpace = Vector3.new(0, 4, 0)
	bar.MaxDistance = 90
	bar.AlwaysOnTop = true
	bar.Enabled = false
	bar.Adornee = pearl
	local back = Instance.new("Frame")
	back.Size = UDim2.fromScale(1, 1)
	back.BackgroundColor3 = Palette.Brown
	back.BorderSizePixel = 0
	back.Parent = bar
	local fill = Instance.new("Frame")
	fill.Position = UDim2.fromOffset(3, 3)
	fill.Size = UDim2.new(1, -6, 1, -6)
	fill.BackgroundColor3 = Palette.Gold
	fill.BorderSizePixel = 0
	fill.Parent = back
	for _, frame in { back, fill } do
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(1, 0)
		corner.Parent = frame
	end
	bar.Parent = pearl
	return bar, fill
end

local function makeSparkle(pearl: BasePart): ParticleEmitter
	local emitter = Instance.new("ParticleEmitter")
	emitter.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	emitter.Color = ColorSequence.new(Color3.fromRGB(255, 236, 255), Color3.fromRGB(196, 150, 255))
	emitter.Size = NumberSequence.new(0.7, 0)
	emitter.Lifetime = NumberRange.new(0.4, 0.8)
	emitter.Speed = NumberRange.new(6, 14)
	emitter.SpreadAngle = Vector2.new(180, 180)
	emitter.LightEmission = 0.5
	emitter.Enabled = false
	emitter.Parent = pearl
	return emitter
end

local function refresh(entry: Entry)
	local health = (entry.model:GetAttribute("Health") :: number?) or 0
	local ratio = health / entry.maxHealth
	entry.fill.Size = UDim2.new(ratio, -6 * ratio, 1, -6)
	entry.bar.Enabled = isAlive(entry) and ratio < 1
	if health < entry.health and health > 0 and not Settings.reduced() then
		entry.sparkle:Emit(3)
	end
	entry.health = health
end

-- Ngọc Động Ngọc: xanh lam ngọc và tự phát sáng. CrystalBuilder đã tự làm đẹp thì đặt attribute Styled = true.
local GROTTO = { Color3.fromRGB(94, 232, 214), Color3.fromRGB(120, 176, 255), Color3.fromRGB(196, 250, 236) }
local function styleGrotto(model: Model, pearl: BasePart)
	pearl.Color = GROTTO[1]
	for i, item in model:GetChildren() do
		if item:IsA("BasePart") and (item.Name == "Manh" or item.Name == "Chop") then
			item.Color = GROTTO[i % 2 + 2]
		end
	end
	if not pearl:FindFirstChild("AnhSang") then
		local light = Instance.new("PointLight")
		light.Name = "AnhSang"
		light.Color = GROTTO[1]
		light.Range = 14
		light.Brightness = 0.8
		light.Shadows = false
		light.Parent = pearl
	end
end

local function add(instance: Instance)
	if connections[instance] or not instance:IsA("Model") then
		return
	end
	local model = instance
	connections[model] = {}
	task.spawn(function()
		-- PrimaryPart có thể tới trễ hơn Model một chút
		local pearl = model:WaitForChild("Ngoc", 10)
		local id = model:GetAttribute("CrystalId")
		local list = connections[model]
		if not list or not pearl or not pearl:IsA("BasePart") or type(id) ~= "string" then
			return
		end
		local zone = (model:GetAttribute("Zone") :: number?) or 1
		local maxHealth = (model:GetAttribute("MaxHealth") :: number?) or Config.ZoneStats[1].crystalHealth
		if zone > 1 and model:GetAttribute("Styled") ~= true then
			styleGrotto(model, pearl)
			table.insert(list, pearl:GetPropertyChangedSignal("Color"):Connect(function()
				styleGrotto(model, pearl) -- server vừa đổi màu theo mức nứt
			end))
		end
		local bar, fill = makeBar(pearl)
		local entry: Entry = {
			id = id,
			model = model,
			position = pearl.Position,
			health = maxHealth,
			maxHealth = maxHealth,
			bar = bar,
			fill = fill,
			sparkle = makeSparkle(pearl),
		}
		entries[id] = entry
		refresh(entry)
		table.insert(list, model:GetAttributeChangedSignal("Health"):Connect(function()
			refresh(entry)
		end))
		table.insert(list, model:GetAttributeChangedSignal("Alive"):Connect(function()
			refresh(entry)
			entry.sparkle:Emit(if Settings.reduced() then 6 else 24)
			local camera = Workspace.CurrentCamera
			if not isAlive(entry) and camera and (camera.CFrame.Position - entry.position).Magnitude < Config.Client.EffectDistance then
				Bursts.shards(entry.position, SHARD_COLORS, if Settings.reduced() then 4 else 12, 16)
			end
		end))
	end)
end

local function remove(instance: Instance)
	for _, connection in connections[instance] or {} do
		connection:Disconnect()
	end
	connections[instance] = nil
	for id, entry in entries do
		if entry.model == instance then
			entries[id] = nil
		end
	end
end

function CrystalView.init()
	CollectionService:GetInstanceAddedSignal("DBBCrystal"):Connect(add)
	CollectionService:GetInstanceRemovedSignal("DBBCrystal"):Connect(remove)
	for _, instance in CollectionService:GetTagged("DBBCrystal") do
		add(instance)
	end
end

function CrystalView.positionOf(id: string): Vector3?
	local entry = entries[id]
	return if entry then entry.position else nil
end


-- facing: hướng mặt rồng khi đang cưỡi, nil khi đi bộ. Luật chọn nằm ở TargetRules.
function CrystalView.pick(position: Vector3, preferredId: string?, range: number, facing: Vector3?): string?
	local candidates: { TargetRules.Candidate } = {}
	for id, entry in entries do
		local distance = (entry.position - position).Magnitude
		if distance <= range and isAlive(entry) then
			table.insert(candidates, { id = id, x = entry.position.X, z = entry.position.Z, distance = distance })
		end
	end
	local look = if facing then { x = facing.X, z = facing.Z } else nil
	return TargetRules.pick(candidates, { x = position.X, z = position.Z }, look, preferredId)
end

return CrystalView
