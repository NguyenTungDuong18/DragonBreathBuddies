--!strict
-- Applier: áp từng cài đặt hình ảnh lên thế giới. Đổi là thấy ngay; trả cài đặt về cũ thì mọi thứ về đúng như lúc đầu
-- (giá trị gốc của ánh sáng, nước, tên người chơi được giữ lại ở lần áp đầu tiên).
local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")

local Ambience = require(script.Parent.Parent.World.Ambience)
local CaveLight = require(script.Parent.Parent.World.CaveLight)
local Scenery = require(script.Parent.Parent.World.Scenery)
local Settings = require(script.Parent.Parent.Settings)
local Spec = require(script.Parent.Spec)

local Applier = {}

local player = Players.LocalPlayer
local WATCH: { [string]: boolean } = { hideNames = true, hideHud = true }
for _, key in Spec.GRAPHICS do
	WATCH[key] = true
end
local TAG = "DBBDecor" -- khối chỉ để trang trí do server gắn; máy yếu bỏ đi

local applied: { [string]: any } = {}
local dirty = true
local fogPending = true
local base: { shadows: boolean?, density: number?, wave: number?, reflectance: number? } = {}
local hidden: { [Instance]: Instance } = {} -- khối decor đã gỡ -> chỗ cũ
local names: { [Humanoid]: Enum.HumanoidDisplayDistanceType } = {}
local unhide: ScreenGui? = nil
local bamboo: any = nil
local started = false

local function hideDecor(instance: Instance)
	if instance.Parent and not hidden[instance] then
		hidden[instance] = instance.Parent
		instance.Parent = nil
	end
end

local function setDecorTag(on: boolean)
	if on then
		for instance, parent in hidden do
			if parent:IsDescendantOf(game) then
				instance.Parent = parent
			end
		end
		table.clear(hidden)
	else
		for _, instance in CollectionService:GetTagged(TAG) do
			hideDecor(instance)
		end
	end
end

local function nameOf(character: Model?)
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not humanoid then
		return
	end
	if applied.hideNames then
		names[humanoid] = names[humanoid] or humanoid.DisplayDistanceType
		humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	elseif names[humanoid] then
		humanoid.DisplayDistanceType = names[humanoid]
		names[humanoid] = nil
	end
end

local function setNames()
	for _, other in Players:GetPlayers() do
		if other ~= player then
			nameOf(other.Character)
		end
	end
end

local function setHud(hide: boolean)
	local gui = if player then player:FindFirstChild("PlayerGui") else nil
	local main = gui and gui:FindFirstChild("DBBGui")
	if main and main:IsA("ScreenGui") then
		main.Enabled = not hide
	end
	if hide and not unhide and gui then
		-- Nút nhỏ để hiện lại: ẩn HUD để chụp ảnh nhưng không bị kẹt
		local back = Instance.new("ScreenGui")
		back.Name = "DBBHudBack"
		back.ResetOnSpawn = false
		local button = Instance.new("TextButton")
		button.Size = UDim2.fromOffset(48, 48)
		button.Position = UDim2.new(1, -56, 0, 8)
		button.BackgroundTransparency = 0.6
		button.BackgroundColor3 = Color3.new(0, 0, 0)
		button.TextColor3 = Color3.new(1, 1, 1)
		button.TextSize = 22
		button.Text = "UI"
		button.Parent = back
		button.Activated:Connect(function()
			Settings.set("hideHud", false)
		end)
		back.Parent = gui
		unhide = back
	end
	if unhide then
		unhide.Enabled = hide
	end
end

-- Sương dày thêm khi tầm nhìn ngắn để che mép cắt. Trong động thì CaveLight đang giữ ánh sáng: chờ ra ngoài.
local function applyFog()
	if CaveLight.amount() > 0.004 then
		return
	end
	local atmosphere = Lighting:FindFirstChildOfClass("Atmosphere")
	if atmosphere then
		base.density = base.density or atmosphere.Density
		local density = base.density :: number
		local boost = 1 + (1 - (applied.viewDistance :: number)) * 0.8
		atmosphere.Density = math.min(density * boost, math.max(density, 0.6))
		fogPending = false
	end
end

-- Áp những khóa đã đổi kể từ lần trước
function Applier.apply()
	local diff: { [string]: boolean } = {}
	for key in WATCH do
		local value = Settings.get(key)
		diff[key] = applied[key] ~= value
		applied[key] = value
	end
	local decor, view = applied.decor, applied.viewDistance
	if diff.viewDistance or diff.decor or diff.outlines then
		Scenery.configure({ view = Spec.viewScale(view), small = Spec.smallScale(view), decor = decor, outlines = applied.outlines })
		fogPending = true
	end
	if diff.decor then
		setDecorTag(decor)
	end
	if diff.decor or diff.water or diff.particles then
		Ambience.configure({ decor = decor, water = applied.water, particles = applied.particles })
	end
	if diff.shadows then
		base.shadows = if base.shadows == nil then Lighting.GlobalShadows else base.shadows
		Lighting.GlobalShadows = if applied.shadows then base.shadows :: boolean else false
	end
	if diff.water then
		local terrain = Workspace.Terrain
		base.wave = base.wave or terrain.WaterWaveSize
		base.reflectance = base.reflectance or terrain.WaterReflectance
		terrain.WaterWaveSize = if applied.water then base.wave :: number else 0
		terrain.WaterReflectance = if applied.water then base.reflectance :: number else 0
	end
	if bamboo and (diff.viewDistance or diff.decor or diff.outlines) then
		pcall(bamboo.setQuality, { decor = decor, view = Spec.viewScale(view), outlines = applied.outlines, level = Settings.level() })
	end
	if diff.hideNames then
		setNames()
	end
	if diff.hideHud then
		setHud(applied.hideHud)
	end
end

-- bambooDress: module World/BambooDress của đội Rừng nếu có (cần hàm setQuality)
function Applier.init(bambooDress: any?)
	if started then
		return
	end
	started = true
	bamboo = if type(bambooDress) == "table" and type(bambooDress.setQuality) == "function" then bambooDress else nil
	Settings.onChanged("*", function(_, key)
		if WATCH[key] then
			dirty = true
		end
	end)
	CollectionService:GetInstanceAddedSignal(TAG):Connect(function(instance)
		if applied.decor == false then
			hideDecor(instance)
		end
	end)
	local function watch(other: Player)
		other.CharacterAdded:Connect(function(character)
			task.defer(nameOf, character)
		end)
	end
	for _, other in Players:GetPlayers() do
		if other ~= player then
			watch(other)
		end
	end
	Players.PlayerAdded:Connect(watch)
	Applier.apply()
	dirty = false
end

-- Mỗi khung hình: áp phần vừa đổi, và chỉnh sương khi đã ra khỏi động
function Applier.step()
	if dirty then
		dirty = false
		Applier.apply()
	end
	if fogPending then
		applyFog()
	end
end

return Applier
