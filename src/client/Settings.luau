--!strict
-- Settings: cài đặt của máy này. Hai mục hiệu ứng nằm ở attribute của Player để đội VFX đọc được; tất cả được lưu vào hồ sơ.
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Remotes = require(ReplicatedStorage.DBB.Remotes)
local Types = require(ReplicatedStorage.DBB.Types)
local AudioBridge = require(script.Parent.AudioBridge)

local player = Players.LocalPlayer
local ORDER = { "High", "Medium", "Light" }
local music, sound = true, true
local restored = false

local Settings = {}

function Settings.init()
	player:SetAttribute("VfxQuality", if UserInputService.TouchEnabled then "Medium" else "High")
	player:SetAttribute("ReducedEffects", GuiService.ReducedMotionEnabled)
end

-- Lấy lại cài đặt của lần chơi trước, chỉ một lần khi hồ sơ vừa tới
function Settings.restore(saved: Types.SettingsView)
	if restored then
		return
	end
	restored = true
	music, sound = saved.music, saved.sound
	AudioBridge.setMusic(music)
	AudioBridge.setSound(sound)
	if saved.quality then
		player:SetAttribute("VfxQuality", saved.quality)
	end
	if saved.reduced ~= nil then
		player:SetAttribute("ReducedEffects", saved.reduced)
	end
end

local function save(key: string, value: any)
	Remotes.get("SaveSetting"):FireServer(key, value)
end

function Settings.quality(): string
	return (player:GetAttribute("VfxQuality") :: string?) or "Medium"
end

function Settings.reduced(): boolean
	return player:GetAttribute("ReducedEffects") == true
end

function Settings.music(): boolean
	return music
end

function Settings.sound(): boolean
	return sound
end

function Settings.nextQuality()
	local index = table.find(ORDER, Settings.quality()) or 1
	local quality = ORDER[index % #ORDER + 1]
	player:SetAttribute("VfxQuality", quality)
	save("quality", quality)
end

function Settings.toggleReduced()
	local reduced = not Settings.reduced()
	player:SetAttribute("ReducedEffects", reduced)
	save("reduced", reduced)
end

function Settings.toggleMusic()
	music = not music
	AudioBridge.setMusic(music)
	save("music", music)
end

function Settings.toggleSound()
	sound = not sound
	AudioBridge.setSound(sound)
	save("sound", sound)
end

return Settings
