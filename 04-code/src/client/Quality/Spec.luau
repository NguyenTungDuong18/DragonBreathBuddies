--!strict
-- Spec: danh sách khóa cài đặt, kiểu, biên, giá trị mặc định và bốn mức đồ họa. Chỉ là dữ liệu và hàm thuần.
local Spec = {}

export type Level = "High" | "Medium" | "Light" | "Potato"
export type Def = { kind: "bool" | "num" | "enum" | "keys", default: any, min: number?, max: number?, values: { string }? }

Spec.LEVELS = { "High", "Medium", "Light", "Potato" } :: { Level }
Spec.DEVICES = { "Touch", "Desktop", "Console" }
-- Tám khóa hình ảnh lưu riêng theo loại máy: tên gửi lên server có hậu tố, ví dụ "quality_Touch"
Spec.GRAPHICS = { "quality", "viewDistance", "shadows", "othersFx", "decor", "outlines", "water", "particles" }

-- Giá trị từng mức. High giữ đúng như trước khi có cài đặt; Potato là chế độ Máy yếu
export type Preset = { viewDistance: number, shadows: boolean, othersFx: string, decor: boolean, outlines: boolean, water: boolean, particles: number }
Spec.PRESETS = {
	High = { viewDistance = 1, shadows = true, othersFx = "Full", decor = true, outlines = true, water = true, particles = 1 },
	Medium = { viewDistance = 0.75, shadows = true, othersFx = "Full", decor = true, outlines = true, water = true, particles = 0.75 },
	Light = { viewDistance = 0.5, shadows = false, othersFx = "Reduced", decor = false, outlines = false, water = true, particles = 0.5 },
	Potato = { viewDistance = 0.15, shadows = false, othersFx = "Reduced", decor = false, outlines = false, water = false, particles = 0.25 },
} :: { [string]: Preset }

-- Phím mặc định; người chơi đổi được, bảng "keys" chỉ chứa phần đã đổi
Spec.KEYS = { Breath = "E", Skill1 = "R", Skill2 = "V", Fusion = "X", Dash = "Q", Ride = "F", Home = "N", Book = "B" } :: { [string]: string }
Spec.KEY_ORDER = { "Breath", "Skill1", "Skill2", "Fusion", "Dash", "Ride", "Home", "Book" }

local function bool(default: boolean): Def
	return { kind = "bool", default = default }
end
local function num(default: number, min: number, max: number): Def
	return { kind = "num", default = default, min = min, max = max }
end
local function enum(default: string, values: { string }): Def
	return { kind = "enum", default = default, values = values }
end

Spec.DEFS = {
	volMaster = num(1, 0, 1),
	volMusic = num(1, 0, 1),
	volSfx = num(1, 0, 1),
	volDragon = num(1, 0, 1),
	volUi = num(1, 0, 1),
	muteUnfocused = bool(true),
	quality = enum("Auto", { "Auto", "High", "Medium", "Light", "Potato" }),
	viewDistance = num(1, 0, 1),
	shadows = bool(true),
	othersFx = enum("Full", { "Full", "Reduced", "Off" }),
	damageNumbers = bool(true),
	showFps = bool(false),
	decor = bool(true),
	outlines = bool(true),
	water = bool(true),
	particles = num(1, 0, 1),
	camSensitivity = num(1, 0.3, 2),
	invertFly = bool(false),
	holdBreath = bool(true),
	autoAim = bool(true),
	touchScale = num(1, 0.7, 1.5),
	touchLayout = enum("Right", { "Right", "Left" }),
	haptics = bool(true),
	keys = { kind = "keys", default = {} },
	reducedEffects = bool(false),
	cameraShake = bool(true),
	textScale = num(1, 0.8, 1.4),
	colorBlind = bool(false),
	strongTelegraph = bool(false),
	language = enum("en", { "vi", "en" }),
	compactHud = bool(false),
	hideNames = bool(false),
	hideHud = bool(false),
	skipSeenCutscenes = bool(false),
} :: { [string]: Def }

-- Kiểm kiểu và biên. Trả về giá trị đã chuẩn hóa, hoặc nil nếu bị từ chối (sai kiểu, NaN, ngoài biên, khóa lạ)
function Spec.clean(key: string, value: any): any
	local def = Spec.DEFS[key]
	if not def then
		return nil
	end
	if def.kind == "bool" then
		return if type(value) == "boolean" then value else nil
	elseif def.kind == "num" then
		if type(value) ~= "number" or value ~= value or value < (def.min :: number) or value > (def.max :: number) then
			return nil
		end
		return value
	elseif def.kind == "enum" then
		return if type(value) == "string" and table.find(def.values :: { string }, value) then value else nil
	end
	-- keys: { [action]: tên KeyCode }
	if type(value) ~= "table" then
		return nil
	end
	local clean: { [string]: string } = {}
	for action, name in value do
		if type(action) ~= "string" or Spec.KEYS[action] == nil or type(name) ~= "string" or #name > 24 or not name:match("^%w+$") then
			return nil
		end
		clean[action] = name
	end
	return clean
end

function Spec.isGraphics(key: string): boolean
	return table.find(Spec.GRAPHICS, key) ~= nil
end

-- Tên khóa khi lưu vào hồ sơ
function Spec.wire(key: string, device: string): string
	return if Spec.isGraphics(key) then `{key}_{device}` else key
end

-- Hệ số tầm nhìn cảnh vật (1 = như cũ). Chi tiết nhỏ co nhanh hơn: ở mức Vừa chỉ còn một nửa tầm
function Spec.viewScale(viewDistance: number): number
	return 0.2 + 0.8 * viewDistance
end
function Spec.smallScale(viewDistance: number): number
	return math.clamp(2 * viewDistance - 1, 0.3, 1)
end

return Spec
