--!strict
-- Prefs: đọc cài đặt của đội TOIUU (Settings.get/onChanged) một cách an toàn. Settings chưa có hàm đó thì dùng mặc định.
local Prefs = {}

local DEFAULTS: { [string]: any } = {
	touchScale = 1,
	touchLayout = "Right",
	textScale = 1,
	colorBlind = false,
	compactHud = false,
	hideHud = false,
	hideNames = false,
	reducedEffects = false,
	strongTelegraph = false,
	autoAim = true,
	damageNumbers = true,
	haptics = true,
	language = false,
}

-- Phím mặc định (khớp Settings.key của TOIUU); Settings.key(action).Name ghi đè khi người chơi đổi phím
Prefs.KEYS = { Breath = "E", Skill1 = "R", Skill2 = "V", Fusion = "X", Dash = "Q", Ride = "F" }
Prefs.PAD = { Breath = "R2", Skill1 = "X", Skill2 = "Y", Fusion = "R1", Dash = "B", Ride = "L3" }

local settings: any = nil
local tried = false

local function load(): any
	if not tried then
		tried = true
		local ok, result = pcall(require, script.Parent.Parent.Settings)
		if ok and type(result) == "table" and type(result.get) == "function" then
			settings = result
		end
	end
	return settings
end

function Prefs.get(key: string): any
	local module = load()
	if module then
		local ok, value = pcall(module.get, key)
		if ok and value ~= nil then
			return value
		end
	end
	return DEFAULTS[key]
end

-- Gọi `fn(value)` mỗi khi khóa đổi; trả về hàm hủy (không làm gì nếu Settings chưa có onChanged)
function Prefs.onChanged(key: string, fn: (any) -> ()): () -> ()
	local module = load()
	if module and type(module.onChanged) == "function" then
		local ok, off = pcall(module.onChanged, key, fn)
		if ok and type(off) == "function" then
			return off
		end
	end
	return function() end
end

function Prefs.reduced(): boolean
	local module = load()
	if module then
		local ok, value = pcall(module.reduced)
		if ok then
			return value == true
		end
	end
	return Prefs.get("reducedEffects") == true
end

-- Chữ phím của một ô: tay cầm, bàn phím (có thể đổi trong cài đặt)
function Prefs.keyLabel(action: string, gamepad: boolean): string
	if gamepad then
		return Prefs.PAD[action] or ""
	end
	local module = load()
	if module and type(module.key) == "function" then
		local ok, code = pcall(module.key, action)
		if ok and typeof(code) == "EnumItem" then
			return code.Name
		end
	end
	return Prefs.KEYS[action] or ""
end

return Prefs
