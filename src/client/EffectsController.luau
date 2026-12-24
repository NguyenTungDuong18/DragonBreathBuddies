--!strict
-- EffectsController: phát hiệu ứng hơi thở và Lốc Lửa cho mọi rồng trong tầm nhìn.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.DBB.Config)
local Types = require(ReplicatedStorage.DBB.Types)
local CinemaCamera = require(script.Parent.CinemaCamera)
local CrystalView = require(script.Parent.CrystalView)
local DragonController = require(script.Parent.DragonController)
local FusionFallback = require(script.Parent.FusionFallback)
local Placeholders = require(script.Parent.Placeholders)
local Settings = require(script.Parent.Settings)

local EffectsController = {}

type Playing = { handle: any, stopped: boolean, endsAt: number }
local playing: { [string]: Playing } = {}
local lastBreath: { [string]: { at: number, targetId: string } } = {}
local breathModule: any = nil
local tornadoModule: any = nil
local fullTornadoes = 0

local MAX_FULL_BREATHS = 8
local TORNADO_TIME = 4

function EffectsController.setModules(breath: any, tornado: any)
	breathModule = breath
	tornadoModule = tornado
end

local function isNear(position: Vector3): boolean
	local camera = Workspace.CurrentCamera
	return camera ~= nil and (camera.CFrame.Position - position).Magnitude <= Config.Client.EffectDistance
end

local function stopHandle(handle: any)
	local ok, err = pcall(handle.Stop, handle)
	if not ok then
		warn("[DBB] Lỗi khi tắt hơi thở: " .. tostring(err))
	end
end

function EffectsController.stopBreath(key: string)
	local entry = playing[key]
	if entry then
		playing[key] = nil
		entry.stopped = true
		DragonController.setBreathTarget(key, nil)
		if entry.handle then
			stopHandle(entry.handle)
		end
	end
end

function EffectsController.startBreath(key: string, element: string, targetId: string, at: number, endsAt: number)
	lastBreath[key] = { at = at, targetId = targetId }
	EffectsController.stopBreath(key)
	local first = DragonController.getMouth(key)
	if not first or not isNear(first.Position) then
		return
	end
	local lastMouth = first
	local function getMouth(): CFrame
		lastMouth = DragonController.getMouth(key) or lastMouth
		return lastMouth
	end
	-- Mục tiêu cố định thì ngắm vào viên ngọc; không có thì thổi thẳng về phía trước
	local fixed = CrystalView.positionOf(targetId)
	local function getTarget(): Vector3
		-- reach giữ điểm ngắm trong tầm xoay của cổ rồng, nên hơi thở không bao giờ bắn ngược ra sau
		return DragonController.reach(key, fixed or lastMouth.Position + DragonController.getAim(key) * 18)
	end

	local count = 0
	for _ in playing do
		count += 1
	end
	local quality = if count >= MAX_FULL_BREATHS then "Light" else Settings.quality()
	local entry: Playing = { handle = nil, stopped = false, endsAt = endsAt }
	playing[key] = entry
	DragonController.setBreathTarget(key, getTarget)
	-- Chạy ở luồng riêng vì module hiệu ứng có thể phải dựng mesh lần đầu
	task.spawn(function()
		local handle: any = nil
		if breathModule then
			local ok, result = pcall(breathModule.start, element, getMouth, getTarget, quality, Settings.reduced())
			if ok then
				handle = result
			else
				warn("[DBB] Hơi thở bị lỗi, dùng bản tạm: " .. tostring(result))
			end
		end
		if not handle and not entry.stopped then
			handle = Placeholders.startBreath(element, getMouth, getTarget)
		end
		if entry.stopped then
			if handle then
				stopHandle(handle)
			end
		else
			entry.handle = handle
		end
	end)
end

function EffectsController.setBreathEnd(key: string, endsAt: number)
	local entry = playing[key]
	if entry then
		entry.endsAt = endsAt
	end
end

-- Lần thổi gần nhất của một con rồng (để gợi ý và bắt nhịp)
function EffectsController.lastBreathOf(key: string): { at: number, targetId: string }?
	return lastBreath[key]
end

function EffectsController.forget(key: string)
	EffectsController.stopBreath(key)
	lastBreath[key] = nil
end

function EffectsController.playFusion(payload: Types.FusionFired)
	local late = Workspace:GetServerTimeNow() - payload.at
	if late > 2 or not isNear(payload.position) then
		return
	end
	local from: { Vector3 } = {}
	for i, position in payload.from do
		local key = payload.keys[i]
		local mouth = key and DragonController.getMouth(key)
		from[i] = if mouth then mouth.Position else position
		if key then
			DragonController.cheer(key, TORNADO_TIME)
		end
	end
	local full = fullTornadoes < Config.Client.MaxFullTornadoes
	if full then
		fullTornadoes += 1
		task.delay(TORNADO_TIME, function()
			fullTornadoes -= 1
		end)
	end
	local camera = Workspace.CurrentCamera
	-- Đang cưỡi thì không giành camera, vì hướng bay đi theo hướng nhìn
	local riding = Players.LocalPlayer:GetAttribute("Mounted") == true
	if camera and not riding and not Settings.reduced() and (camera.CFrame.Position - payload.position).Magnitude < 50 then
		CinemaCamera.show(payload.position, 3.4)
	end
	task.spawn(function()
		if payload.recipe == "FireTornado" and tornadoModule then
			local ok, err = pcall(tornadoModule.play, payload.position, {
				quality = if full then Settings.quality() else "Light",
				reduced = Settings.reduced() or not full,
				from = from,
				scale = payload.scale, -- 0.6 khi làm cùng Bé Khói
			})
			if ok then
				return
			end
			warn("[DBB] Lốc Lửa bị lỗi, dùng bản tạm: " .. tostring(err))
		end
		FusionFallback.play(payload.position, {
			from = from,
			elements = payload.elements,
			scale = payload.scale,
			reduced = Settings.reduced() or not full,
		})
	end)
end

function EffectsController.step(now: number)
	for key, entry in playing do
		if now >= entry.endsAt then
			EffectsController.stopBreath(key)
		end
	end
end

return EffectsController
