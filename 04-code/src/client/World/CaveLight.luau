--!strict
-- CaveLight: khi camera vào Động Ngọc thì hòa dần sang ánh sáng động (tím xanh, vẫn đủ sáng để đọc trên điện thoại).
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local WorldLayout = require(ReplicatedStorage.DBB.WorldLayout)

local CaveLight = {}

type Look = { ambient: Color3, outdoor: Color3, brightness: number, density: number, haze: number, air: Color3, decay: Color3, tint: Color3, saturation: number, contrast: number }
local CAVE: Look = {
	ambient = Color3.fromRGB(152, 168, 212),
	outdoor = Color3.fromRGB(152, 168, 212),
	brightness = 1.7,
	density = 0.3,
	haze = 0.6,
	air = Color3.fromRGB(120, 206, 206),
	decay = Color3.fromRGB(70, 92, 150),
	tint = Color3.fromRGB(236, 250, 255),
	saturation = 0.24,
	contrast = 0.1,
}
local sky: Look? = nil
local blend, applied = 0, 0
local lamps: { PointLight } = {}
local LAMPS = {
	{ 0, 20, -320, 0.5 }, { -20, 14, -374, 1 }, { 26, 16, -392, 0 }, { -18, 18, -446, 0.5 },
	{ 22, 20, -452, 1 }, { -112, 16, -412, 0 }, { -96, 20, -388, 1 }, { 66, 34, -446, 0 },
}

function CaveLight.amount(): number
	return blend
end

local function atmosphere(): Atmosphere?
	return Lighting:FindFirstChildOfClass("Atmosphere")
end
local function correction(): ColorCorrectionEffect?
	return Lighting:FindFirstChildOfClass("ColorCorrectionEffect")
end

local function capture(): Look
	local air, color = atmosphere(), correction()
	return {
		ambient = Lighting.Ambient,
		outdoor = Lighting.OutdoorAmbient,
		brightness = Lighting.Brightness,
		density = if air then air.Density else 0,
		haze = if air then air.Haze else 0,
		air = if air then air.Color else Color3.new(1, 1, 1),
		decay = if air then air.Decay else Color3.new(1, 1, 1),
		tint = if color then color.TintColor else Color3.new(1, 1, 1),
		saturation = if color then color.Saturation else 0,
		contrast = if color then color.Contrast else 0,
	}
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

function CaveLight.step(dt: number, eye: Vector3, quality: string)
	local goal = if eye.Z < -236 then WorldLayout.insideCave(eye.X, eye.Y, eye.Z) else 0
	blend += (goal - blend) * (1 - math.exp(-2.6 * dt))
	if goal == 0 and blend < 0.004 then
		blend = 0
	end
	if math.abs(blend - applied) < 0.004 and not (blend == 0 and applied ~= 0) then
		return
	end
	if applied == 0 then
		sky = capture()
	end
	local from = sky
	if not from then
		return
	end
	if (blend > 0) ~= (applied > 0) then
		setLamps(blend > 0 and (quality == "High" or quality == "Medium"))
	end
	applied = blend
	local t = blend
	local function mix(a: number, b: number): number
		return a + (b - a) * t
	end
	Lighting.Ambient = from.ambient:Lerp(CAVE.ambient, t)
	Lighting.OutdoorAmbient = from.outdoor:Lerp(CAVE.outdoor, t)
	Lighting.Brightness = mix(from.brightness, CAVE.brightness)
	local air, color = atmosphere(), correction()
	if air then
		air.Density = mix(from.density, CAVE.density)
		air.Haze = mix(from.haze, CAVE.haze)
		air.Color = from.air:Lerp(CAVE.air, t)
		air.Decay = from.decay:Lerp(CAVE.decay, t)
	end
	if color then
		color.TintColor = from.tint:Lerp(CAVE.tint, t)
		color.Saturation = mix(from.saturation, CAVE.saturation)
		color.Contrast = mix(from.contrast, CAVE.contrast)
	end
end

return CaveLight
