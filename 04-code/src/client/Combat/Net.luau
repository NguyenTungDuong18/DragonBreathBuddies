--!strict
-- Net: cửa ngõ mạng và cài đặt của combat client. Remote hoặc khóa cài đặt chưa có thì trả nil, không làm sập.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Remotes = require(ReplicatedStorage.DBB.Remotes)
local Settings = require(script.Parent.Parent.Settings)

local Net = {}

-- Dữ liệu mạng theo hợp đồng mục 5 (08-HOP-DONG-MOC-6-7.md)
export type Aim = { key: string, aim: Vector3 }
export type BreathBegan = { key: string, element: string, aim: Vector3, at: number }
export type SkillFired = { key: string, skill: string, origin: Vector3, aim: Vector3, targets: { string }?, at: number, seed: number }
export type SkillDenied = { slot: number, reason: string }
export type Hit = { id: string, amount: number, kind: string, strong: boolean }
export type MobAct = {
	id: string,
	act: string,
	at: number,
	hitAt: number,
	shape: string,
	origin: Vector3,
	yaw: number,
	range: number,
	radius: number,
	angle: number,
	points: { { number } }?,
}
export type PlayerHit = { amount: number, from: Vector3, kind: string, hp: number }
export type MobDown = { id: string, kind: string, position: Vector3, by: { number } }
export type FusionStarted = { userId: number, pair: string, main: string, companion: string, origin: Vector3, aim: Vector3, at: number, duet: boolean, partner: number? }

local cache: { [string]: any } = {}

function Net.get(name: string): any
	local found = cache[name]
	if found then
		return found
	end
	local ok, remote = pcall(Remotes.get, name)
	if not ok then
		ok, remote = pcall(Remotes.unreliable, name) -- BreathAim, BreathAims, Hits, MobMove
	end
	if ok then
		cache[name] = remote :: any
		return remote :: any
	end
	return nil
end

function Net.fire(name: string, ...: any)
	local remote = Net.get(name)
	if remote then
		remote:FireServer(...)
	end
end

function Net.on(name: string, handler: (...any) -> ()): RBXScriptConnection?
	local remote = Net.get(name)
	return if remote then remote.OnClientEvent:Connect(handler) else nil
end

function Net.now(): number
	return Workspace:GetServerTimeNow()
end

function Net.key(userId: number): string
	return "p" .. userId
end

function Net.myKey(): string
	return Net.key(Players.LocalPlayer.UserId)
end

-- "FireCommon" -> "Fire"
function Net.elementOfSpecies(species: string?): string?
	if type(species) ~= "string" then
		return nil
	end
	for _, element in { "Fire", "Ice", "Storm", "Wind" } do
		if string.sub(species, 1, #element) == element then
			return element
		end
	end
	return nil
end

-- Cài đặt có giá trị mặc định khi TOIUU chưa thêm khóa hoặc Settings.get chưa có
function Net.setting(key: string, default: any): any
	local get = (Settings :: any).get
	if type(get) ~= "function" then
		return default
	end
	local ok, value = pcall(get, key)
	if ok and value ~= nil then
		return value
	end
	return default
end

-- Chữ trong Strings của GIAODIEN; chưa có khóa thì dùng chữ dự phòng. Tải muộn để khỏi vòng require.
function Net.text(key: string, fallback: string): string
	local ok, text = pcall(function()
		return (require(script.Parent.Parent.Strings) :: any).get(key)
	end)
	return if ok and type(text) == "string" and text ~= key then text else fallback
end

-- Dòng nhắc ngắn trên màn hình (khóa nằm trong Strings của GIAODIEN). Tải muộn để khỏi vòng require.
function Net.hint(stringKey: string)
	pcall(function()
		local root = script.Parent.Parent
		local Hud = require(root.Hud) :: any
		local Strings = require(root.Strings) :: any
		Hud.toast(Strings.get(stringKey), 2.5)
	end)
end

function Net.reduced(): boolean
	return Settings.reduced() or Net.setting("reducedEffects", false) == true
end

function Net.quality(): string
	return Settings.quality() -- TOIUU: Potato đã được trả về "Light"
end

-- Chế độ Máy yếu: bỏ mọi thứ không cần cho việc đánh
function Net.potato(): boolean
	local level = (Settings :: any).level
	return type(level) == "function" and (level :: any)() == "Potato"
end

return Net
