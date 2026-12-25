--!strict
-- LightRig (client): chủ duy nhất của Lighting. Mỗi khung hình đưa dần ánh sáng về sắc của chỗ đang đứng (rừng, sân Mộc Tinh, Động Ngọc, sảnh).
-- Số nằm ở shared/LightRig. Module khác chỉ gọi: amount() (đang ở trong động), setQuality, setBless.
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local BambooLayout = require(ReplicatedStorage.DBB.BambooLayout)
local Data = require(ReplicatedStorage.DBB.LightRig)
local WorldLayout = require(ReplicatedStorage.DBB.WorldLayout)

local LightRig = {}

local now: Data.Look? = nil
local cave = 0
local lampsOn = false
local lamps: { PointLight } = {}
local fog, bless = 1, 0
local dirty = true
local idle = 0
local LAMPS = {
	{ 0, 20, -320, 0.5 }, { -20, 14, -374, 1 }, { 26, 16, -392, 0 }, { -18, 18, -446, 0.5 },
	{ 22, 20, -452, 1 }, { -112, 16, -412, 0 }, { -96, 20, -388, 1 }, { 66, 34, -446, 0 },
}

function LightRig.amount(): number
	return cave
end

-- Vùng rừng đã thanh tẩy: 0 tới 1
function LightRig.setBless(amount: number)
	bless = amount
	dirty = true
end

local function effect(class: string): any
	return Lighting:FindFirstChildOfClass(class)
end

-- Bốn mức đồ họa: bật tắt hậu kỳ; fogBoost là độ dày sương nhân thêm (1 = bình thường)
function LightRig.setQuality(level: string, fogBoost: number)
	fog = fogBoost
	dirty = true
	local post = Data.Post[level] or Data.Post.High
	for class, on in { SunRaysEffect = post.rays, DepthOfFieldEffect = post.focus, BloomEffect = post.bloom } :: { [string]: boolean } do
		local item = effect(class)
		if item then
			item.Enabled = on
		end
	end
end

local function setLamps(on: boolean)
	if on and #lamps == 0 then
		for _, l in LAMPS do
			local anchor = Instance.new("Attachment")
			anchor.Name = "DenDong"
			anchor.WorldPosition = Vector3.new(l[1], l[2], l[3])
			anchor.Parent = Workspace.Terrain
			local lamp = Instance.new("PointLight")
			lamp.Color = Color3.fromRGB(96, 240, 214):Lerp(Color3.fromRGB(178, 130, 255), l[4])
			lamp.Range = 46
			lamp.Brightness = 1.6
			lamp.Shadows = false
			lamp.Parent = anchor
			table.insert(lamps, lamp)
		end
	end
	for _, lamp in lamps do
		lamp.Enabled = on
	end
end

local function rgb(c: { number }): Color3
	return Color3.fromRGB(c[1], c[2], c[3])
end

local function apply(look: Data.Look)
	-- tắt đổ bóng thì Roblox chỉ còn dùng Ambient cho mọi chỗ: nâng lên gần mức ngoài trời để không tối đen
	local shaded = Lighting.GlobalShadows
	Lighting.Ambient = if shaded then rgb(look.ambient) else rgb(look.ambient):Lerp(rgb(look.outdoor), 0.8)
	Lighting.OutdoorAmbient = rgb(look.outdoor)
	Lighting.Brightness = look.brightness
	Lighting.EnvironmentDiffuseScale = look.diffuse
	Lighting.ExposureCompensation = look.exposure
	local air = effect("Atmosphere")
	if air then
		air.Density = math.min(look.density * fog, math.max(look.density, 0.6))
		air.Offset = look.offset
		air.Haze = look.haze
		air.Glare = look.glare
		air.Color = rgb(look.air)
		air.Decay = rgb(look.decay)
	end
	local color = effect("ColorCorrectionEffect")
	if color then
		color.TintColor = rgb(look.tint)
		color.Saturation = look.saturation
		color.Contrast = look.contrast
	end
	local bloom, rays, focus = effect("BloomEffect"), effect("SunRaysEffect"), effect("DepthOfFieldEffect")
	if bloom then
		bloom.Intensity = look.bloom
	end
	if rays then
		rays.Intensity = look.rays
	end
	if focus then
		focus.FarIntensity = look.far
	end
end

local lastGoal: Vector3? = nil
function LightRig.step(dt: number, eye: Vector3, quality: string)
	local goalCave = if eye.Z < -236 then WorldLayout.insideCave(eye.X, eye.Y, eye.Z) else 0
	cave += (goalCave - cave) * (1 - math.exp(-2.6 * dt))
	if goalCave == 0 and cave < 0.004 then
		cave = 0
	end
	local on = cave > 0 and (quality == "High" or quality == "Medium")
	if on ~= lampsOn then
		lampsOn = on
		setLamps(on)
	end
	-- đứng yên và đã hòa xong thì không ghi gì vào Lighting nữa
	if not dirty and lastGoal and (eye - lastGoal).Magnitude < 0.5 and idle > 5 then
		return
	end
	if dirty or not lastGoal or (eye - lastGoal).Magnitude >= 0.5 then
		idle = 0
		lastGoal = eye
		dirty = false
	end
	idle += dt
	local goal = Data.at(eye.X, eye.Z, BambooLayout.Clearings, BambooLayout.Arena, cave, bless)
	local look = if now then Data.mix(now, goal, 1 - math.exp(-1.6 * dt)) else goal
	now = look
	apply(look)
end

return LightRig
