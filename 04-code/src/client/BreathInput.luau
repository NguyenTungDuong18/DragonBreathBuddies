--!strict
-- BreathInput: giữ E, chuột trái, R2 hoặc nút cảm ứng để thổi. Thổi hiện ngay trên máy mình,
-- server xác nhận sau và có quyền từ chối.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local BreathSync = require(ReplicatedStorage.DBB.BreathSync)
local Config = require(ReplicatedStorage.DBB.Config)
local FusionRules = require(ReplicatedStorage.DBB.FusionRules)
local Remotes = require(ReplicatedStorage.DBB.Remotes)
local Types = require(ReplicatedStorage.DBB.Types)
local EffectsController = require(script.Parent.EffectsController)
local Partner = require(script.Parent.Partner)

local BreathInput = {}

local player = Players.LocalPlayer
local myKey = FusionRules.dragonKey(player.UserId)
local CYCLE = Config.Breath.Duration + Config.Breath.Cooldown

local held: { [string]: boolean } = {} -- nguồn đang giữ: phím, chuột, cảm ứng...
local breathing = false
local endsAt = 0
local readyAt = 0
local waitUntil = 0
local firstOfHold = false -- lần thổi đầu tiên sau khi nhấn thì không chờ bắt nhịp

local startRemote = Remotes.get("BreathStart")
local stopRemote = Remotes.get("BreathStop")

local function isHeld(): boolean
	return next(held) ~= nil
end

function BreathInput.press(source: string)
	if not isHeld() then
		firstOfHold = true
		waitUntil = 0
	end
	held[source] = true
end

function BreathInput.release(source: string, now: number)
	if not held[source] then
		return
	end
	held[source] = nil
	if isHeld() then
		return
	end
	stopRemote:FireServer() -- cũng báo cho server là vẫn có người chơi thật
	if breathing then
		breathing = false
		endsAt = now
		readyAt = now + Config.Breath.Cooldown
		EffectsController.stopBreath(myKey)
	end
end

function BreathInput.releaseAll(now: number)
	for source in table.clone(held) do
		BreathInput.release(source, now)
	end
end

local function sourceOf(input: InputObject): string?
	if input.KeyCode == Enum.KeyCode.E then
		return "E"
	elseif input.KeyCode == Enum.KeyCode.ButtonR2 then
		return "R2"
	elseif input.UserInputType == Enum.UserInputType.MouseButton1 then
		return "Mouse"
	end
	return nil
end

function BreathInput.init(getNow: () -> number)
	UserInputService.InputBegan:Connect(function(input, processed)
		local source = sourceOf(input)
		if source and not processed then
			BreathInput.press(source)
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		local source = sourceOf(input)
		if source then
			BreathInput.release(source, getNow())
		end
	end)
	UserInputService.WindowFocusReleased:Connect(function()
		BreathInput.releaseAll(getNow())
	end)
end

function BreathInput.isBreathing(): boolean
	return breathing
end

-- 1 = sẵn sàng, đang thổi thì giảm dần, đang nghỉ thì đầy dần
function BreathInput.progress(now: number): number
	if breathing then
		return math.clamp((endsAt - now) / Config.Breath.Duration, 0, 1)
	end
	return math.clamp(1 - (readyAt - now) / Config.Breath.Cooldown, 0, 1)
end

-- Server xác nhận hơi thở của mình: lấy giờ của server làm chuẩn
function BreathInput.onBegan(payload: Types.BreathBegan)
	if breathing then
		endsAt = payload.endsAt
		readyAt = payload.endsAt + Config.Breath.Cooldown + 0.05
		EffectsController.setBreathEnd(myKey, endsAt)
	end
end

function BreathInput.onEnded(payload: Types.BreathEnded)
	breathing = false
	readyAt = payload.readyAt + 0.05
	EffectsController.stopBreath(myKey)
end

function BreathInput.step(now: number, canBreathe: boolean, targetId: string?, partner: Partner.Info?)
	if breathing then
		if now >= endsAt or not canBreathe then
			breathing = false
			EffectsController.stopBreath(myKey)
		end
		return
	end
	local element = player:GetAttribute("Element")
	if not isHeld() or not canBreathe or now < readyAt or type(element) ~= "string" then
		return
	end
	-- Hai bạn cùng giữ nút: máy có UserId lớn hơn chờ để bắt nhịp
	if not firstOfHold and waitUntil == 0 and partner and not partner.isHelper and player.UserId > partner.userId then
		local last = EffectsController.lastBreathOf(partner.key)
		if last and last.targetId == targetId then
			waitUntil = now + BreathSync.delay(now, last.at, CYCLE, Config.Fusion.Window)
		end
	end
	if now < waitUntil then
		return
	end
	waitUntil = 0
	firstOfHold = false
	breathing = true
	endsAt = now + Config.Breath.Duration
	readyAt = endsAt + Config.Breath.Cooldown
	startRemote:FireServer(targetId or "")
	EffectsController.startBreath(myKey, element, targetId or "", now, endsAt)
end

return BreathInput
