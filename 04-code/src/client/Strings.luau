--!strict
-- Strings: nơi DUY NHẤT chứa chữ hiện trên màn hình. Bảng nằm ở Ui/Lang (En, Vi), thiếu bản Việt thì dùng Anh.
-- Đổi ngôn ngữ ở runtime: Strings.setLanguage("en"); nhãn tạo bằng Strings.bind tự cập nhật.
local LocalizationService = game:GetService("LocalizationService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.DBB.Config)
local En = require(script.Parent.Ui.Lang.En) :: { [string]: string }
local Vi = require(script.Parent.Ui.Lang.Vi) :: { [string]: string }

local TABLES: { [string]: { [string]: string } } = { en = En, vi = Vi }

local function detect(): string
	local locale = if RunService:IsStudio() and Config.Client.StudioLocale then Config.Client.StudioLocale else LocalizationService.RobloxLocaleId
	return string.sub(string.lower(locale), 1, 2)
end

local language = detect()
local current = TABLES[language] or En
local listeners: { () -> () } = {}
-- Nhãn gắn khóa chữ: đổi ngôn ngữ là đọc lại ngay. Khóa yếu để nhãn bị hủy thì tự rơi.
local bound: { [TextLabel | TextButton]: { key: string, args: { any } } } = setmetatable({}, { __mode = "k" }) :: any

local Strings = {}

function Strings.get(key: string): string
	return current[key] or En[key] or key
end

-- Khóa có %s, %d: Strings.format("Level", 5)
function Strings.format(key: string, ...: any): string
	if select("#", ...) == 0 then
		return Strings.get(key) -- khóa có dấu % thật (ví dụ "3%") không đi qua string.format
	end
	return string.format(Strings.get(key), ...)
end

-- Chọn chữ từ bảng có sẵn hai thứ tiếng (tên loài, tên rồng)
function Strings.pick(text: { vi: string, en: string }): string
	return if language == "vi" then text.vi else text.en
end

function Strings.language(): string
	return if TABLES[language] then language else "en"
end

-- Chữ dựng sẵn (không gắn khóa) vẫn đổi theo: so chữ cũ với bảng ngôn ngữ cũ rồi thay bằng chữ mới cùng khóa
local watched: { Instance } = {}

function Strings.watch(root: Instance)
	table.insert(watched, root)
end

local function retranslate(oldTable: { [string]: string })
	local keyOf: { [string]: string } = {}
	for key, text in En do
		keyOf[text] = key
	end
	for key, text in oldTable do
		keyOf[text] = key
	end
	for _, root in watched do
		for _, item in root:GetDescendants() do
			if (item:IsA("TextLabel") or item:IsA("TextButton")) and not bound[item] then
				local key = keyOf[item.Text]
				if key then
					item.Text = Strings.get(key)
				end
			end
		end
	end
end

function Strings.setLanguage(code: string)
	if not TABLES[code] or code == language then
		return
	end
	local old = current
	language = code
	current = TABLES[code]
	retranslate(old)
	for label, item in bound do
		label.Text = Strings.format(item.key, table.unpack(item.args))
	end
	for _, listener in listeners do
		task.spawn(listener)
	end
end

-- Gắn nhãn vào khóa chữ (kèm số liệu nếu có)
function Strings.bind(label: TextLabel | TextButton, key: string, ...: any)
	local args = { ... }
	bound[label] = { key = key, args = args }
	label.Text = Strings.format(key, table.unpack(args))
end

function Strings.unbind(label: TextLabel | TextButton)
	bound[label] = nil
end

-- Gọi khi đổi ngôn ngữ, cho bảng tự dựng lại phần chữ động
function Strings.onChanged(listener: () -> ())
	table.insert(listeners, listener)
end

return Strings
