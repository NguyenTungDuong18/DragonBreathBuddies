--!strict
-- Settings: cài đặt của người chơi trên máy này. Mọi nơi đọc qua Settings.get, đổi qua Settings.set (có kiểm kiểu và biên).
-- Đổi là có hiệu lực ngay; thay đổi được gộp và gửi SaveSettings tối đa mỗi giây. Tám khóa hình ảnh lưu riêng theo loại máy.
-- Mức đồ họa "Auto" do Quality/Auto quyết theo khung hình; khi đó các khóa hình ảnh lấy theo mức đang chạy.
local GuiService = game:GetService("GuiService")
local LocalizationService = game:GetService("LocalizationService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage.DBB.Config)
local Auto = require(script.Parent.Quality.Auto)
local Spec = require(script.Parent.Quality.Spec)

local player = Players.LocalPlayer
local Settings = {}

local FLUSH_EVERY = 1
local values: { [string]: any } = {}
local listeners: { [string]: { (any, string) -> () } } = {}
local dirty: { [string]: any } = {}
local sinceFlush = FLUSH_EVERY
local device = "Desktop"
local autoState = Auto.new("High")
local restored = false

-- Nơi gửi lên server; bài kiểm tra thay bằng hàm khác
Settings._sink = function(patch: { [string]: any })
	local ok, remote = pcall(function()
		return (require :: any)(ReplicatedStorage.DBB.Remotes).get("SaveSettings")
	end)
	if ok then
		remote:FireServer(patch)
	end
end

local function isGraphics(key: string): boolean
	return Spec.isGraphics(key)
end

-- Mức đang chạy: mức người chọn, hoặc mức Auto đang giữ
function Settings.level(): string
	local chosen = values.quality
	return if chosen == "Auto" then autoState.level else chosen
end

function Settings.get(key: string): any
	if isGraphics(key) and key ~= "quality" and values.quality == "Auto" then
		return (Spec.PRESETS[autoState.level] :: any)[key]
	end
	return values[key]
end

-- Mức hiệu ứng cho VFX: chỉ có Cao, Vừa, Nhẹ. Máy yếu dùng Nhẹ
function Settings.quality(): string
	local level = Settings.level()
	return if level == "Potato" then "Light" else level
end

function Settings.reduced(): boolean
	return values.reducedEffects == true
end

function Settings.device(): string
	return device
end

-- Phím đang dùng cho một hành động (Breath, Skill1, Skill2, Fusion, Dash, Ride, Home, Book)
function Settings.key(action: string): Enum.KeyCode
	local keys = values.keys :: { [string]: string }
	local name = keys[action] or Spec.KEYS[action]
	local ok, code = pcall(function()
		return (Enum.KeyCode :: any)[name]
	end)
	return if ok and code then code else (Enum.KeyCode :: any).Unknown
end

-- fn(giá trị mới, tên khóa). Khóa "*" nghe mọi thay đổi. Trả về hàm hủy nghe
function Settings.onChanged(key: string, fn: (any, string) -> ()): () -> ()
	local list = listeners[key]
	if not list then
		list = {}
		listeners[key] = list
	end
	table.insert(list, fn)
	return function()
		local at = table.find(list, fn)
		if at then
			table.remove(list, at)
		end
	end
end

-- Âm lượng: chuyển cho AudioBridge cũ nếu còn dùng; module âm thanh mới tự nghe onChanged
local function audio(key: string)
	if key ~= "volMaster" and key ~= "volMusic" and key ~= "volSfx" then
		return
	end
	local module = script.Parent:FindFirstChild("AudioBridge")
	local ok, bridge = pcall(require :: any, module)
	if ok and type(bridge) == "table" then
		local old: any = bridge
		pcall(function()
			old.setMusic(values.volMaster * values.volMusic > 0)
			old.setSound(values.volMaster * values.volSfx > 0)
		end)
	end
end

-- Attribute trên Player cho mã VFX cũ và các module không muốn require Settings
local function publish()
	if player then
		player:SetAttribute("VfxQuality", Settings.quality())
		player:SetAttribute("ReducedEffects", Settings.reduced())
		player:SetAttribute("ParticleScale", Settings.get("particles"))
		player:SetAttribute("OthersFx", Settings.get("othersFx"))
	end
end

local function fire(key: string)
	local value = Settings.get(key)
	for _, name in { key, "*" } do
		for _, fn in table.clone(listeners[name] or {}) do
			task.spawn(fn, value, key)
		end
	end
end

local function fireGraphics()
	publish()
	for _, key in Spec.GRAPHICS do
		fire(key)
	end
end

local function mark(key: string)
	dirty[Spec.wire(key, device)] = values[key]
end

-- Chọn mức thủ công: ghi cả tám khóa theo bảng mức
local function applyPreset(level: string)
	values.quality = level
	mark("quality")
	for key, value in Spec.PRESETS[level] :: any do
		values[key] = value
		mark(key)
	end
end

-- Trả về true nếu giá trị hợp lệ và đã nhận
function Settings.set(key: string, value: any): boolean
	local clean = Spec.clean(key, value)
	if clean == nil then
		return false
	end
	if key == "quality" then
		if clean == "Auto" then
			values.quality = "Auto"
			mark("quality")
		else
			applyPreset(clean)
		end
		fireGraphics()
		return true
	end
	if isGraphics(key) and values.quality == "Auto" then
		applyPreset(autoState.level) -- sửa một mục thì chuyển sang thủ công, giữ nguyên mức đang chạy
	end
	if values[key] == clean and type(clean) ~= "table" then
		return true
	end
	values[key] = clean
	mark(key)
	if key == "particles" or key == "othersFx" or key == "reducedEffects" then
		publish()
	end
	audio(key)
	fire(key)
	return true
end

local function defaults(): { [string]: any }
	local list: { [string]: any } = {}
	for key, def in Spec.DEFS do
		list[key] = if def.kind == "keys" then {} else def.default
	end
	local locale = if RunService:IsStudio() and Config.Client.StudioLocale then Config.Client.StudioLocale else LocalizationService.RobloxLocaleId
	list.language = if string.sub(string.lower(locale), 1, 2) == "vi" then "vi" else "en"
	list.reducedEffects = GuiService.ReducedMotionEnabled
	return list
end

values = defaults()

function Settings.reset()
	values = defaults()
	for key in values do
		mark(key)
	end
	fireGraphics()
	for key in values do
		if not isGraphics(key) then
			fire(key)
		end
	end
end

function Settings.init()
	local input = UserInputService.PreferredInput
	device = if input == Enum.PreferredInput.Touch then "Touch" elseif input == Enum.PreferredInput.Gamepad then "Console" else "Desktop"
	values = defaults()
	local ok, level = pcall(function()
		return (UserSettings() :: any).GameSettings.SavedQualityLevel.Value
	end)
	autoState = Auto.new(Auto.guess(device, if ok and type(level) == "number" and level > 0 then level else nil))
	publish()
end

-- Lấy lại cài đặt đã lưu, chỉ một lần khi hồ sơ vừa tới. Khóa thiếu hoặc hỏng thì giữ mặc định
function Settings.restore(saved: { [string]: any }?)
	if restored or not saved then
		return
	end
	restored = true
	-- Hồ sơ cũ chỉ có music, sound, quality, reduced
	local legacy: { [string]: any } = {
		reducedEffects = saved.reduced,
		volMusic = if saved.music == false then 0 else nil,
		volSfx = if saved.sound == false then 0 else nil,
	}
	for key in Spec.DEFS do
		local value = saved[Spec.wire(key, device)]
		if value == nil then
			value = legacy[key]
		end
		local clean = Spec.clean(key, value)
		if clean ~= nil then
			values[key] = clean
		end
	end
	fireGraphics()
	for key in values do
		if not isGraphics(key) then
			audio(key)
			fire(key)
		end
	end
end

local function flush()
	if next(dirty) then
		local patch = dirty
		dirty = {}
		sinceFlush = 0
		Settings._sink(patch)
	end
end

-- Mỗi khung hình: đo khung hình cho Auto, gửi bản lưu nếu đã quá một giây
function Settings.step(dt: number)
	sinceFlush += dt
	if sinceFlush >= FLUSH_EVERY then
		flush()
	end
	if values.quality == "Auto" then
		local level = Auto.feed(autoState, dt)
		if level then
			fireGraphics()
		end
	end
end

return Settings
