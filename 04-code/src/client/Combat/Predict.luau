--!strict
-- Predict: phun hơi, chiêu và Hợp Hơi hiện NGAY trên máy mình, server xác nhận hoặc từ chối sau.
-- Bị từ chối (SkillDenied) thì tắt êm hiệu ứng và trả lại hồi chiêu. Trúng đích đoán trước thì chớp và giật ngay.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CombatRules = require(ReplicatedStorage.DBB.CombatRules)
local Config = require(ReplicatedStorage.DBB.Config)
local AudioBridge = require(script.Parent.Parent.AudioBridge)
local DragonController = require(script.Parent.Parent.DragonController)
local EffectsController = require(script.Parent.Parent.EffectsController)
local ProfileStore = require(script.Parent.Parent.ProfileStore)
local Feedback = require(script.Parent.Feedback)
local MobView = require(script.Parent.MobView)
local Net = require(script.Parent.Net)
local Rules = require(script.Parent.Rules)

local Predict = {}

local player = Players.LocalPlayer
local myKey = Net.myKey()
local B = Config.Breath

-- Thứ tự ô: 1 = Chiêu 1, 2 = Chiêu 2, 3 = Hợp Hơi
local ACTION_SLOT: { [string]: number } = { Skill1 = 1, Skill2 = 2, Fusion = 3 }
local READY_ATTR = { "Skill1ReadyAt", "Skill2ReadyAt", "FusionReadyAt" }
local FALLBACK_COOLDOWN = { 6, 14, 45 }
local PAIRS: { [string]: string } = {
	FireWind = "FireTornado",
	FireIce = "SteamSpring",
	FireStorm = "PlasmaCannon",
	IceStorm = "CrystalRain",
	IceWind = "AuroraSnow",
	StormWind = "ThunderSpout",
}

type Cooldown = { readyAt: number, total: number, castAt: number }
local cooldowns: { Cooldown } = {}
for i = 1, 3 do
	cooldowns[i] = { readyAt = 0, total = FALLBACK_COOLDOWN[i], castAt = 0 }
end
local pendingHandle: { [number]: any } = {}
local predictedAt: { [number]: number } = {} -- giờ server lúc mình đoán chiêu ở ô này
local castId = { 0, 0 } -- tăng mỗi lần tung hoặc bị từ chối, để bỏ nhịp trúng đã hẹn của lần cũ
local skillData: any = nil
local fusionRule = { minLevel = 20, minStage = 2 } -- Balance/Quests ghi đè
local lastDenied: { slot: number, reason: string, at: number }? = nil
local breathOn = false
local breathStarted, breathStopped, breathReady = 0, 0, 0 -- giờ server
local breathTimer, flashTimer = 0, 0

local function loadBalance()
	local shared = ReplicatedStorage:FindFirstChild("DBB")
	local balance = shared and shared:FindFirstChild("Balance")
	local module = balance and balance:FindFirstChild("Skills")
	if module and module:IsA("ModuleScript") then
		local ok, data = pcall(require, module)
		if ok and type(data) == "table" and type(data.skills) == "table" then
			skillData = data
		end
	end
	local quests = balance and balance:FindFirstChild("Quests")
	if quests and quests:IsA("ModuleScript") then
		local ok, data = pcall(require, quests)
		if ok and type(data) == "table" and type(data.fusion) == "table" then
			fusionRule = data.fusion
		end
	end
end

-- Chiêu của hệ này ở ô 1 hoặc 2
local function skillFor(element: string, slot: number): (string?, any)
	if skillData then
		for name, data in skillData.skills do
			if data.element == element and data.slot == slot then
				return name, data
			end
		end
	end
	return nil, nil
end

local function cooldownOf(slot: number): number
	local _, data = skillFor((player:GetAttribute("Element") :: string?) or "Fire", slot)
	return if data then data.cooldown else FALLBACK_COOLDOWN[slot]
end

function Predict.init()
	task.spawn(loadBalance)
	for i, attr in READY_ATTR do
		player:GetAttributeChangedSignal(attr):Connect(function()
			local value = player:GetAttribute(attr)
			local cd = cooldowns[i]
			if type(value) == "number" and value > Net.now() then
				cd.readyAt = value
				cd.total = math.max(0.5, value - math.min(cd.castAt, value - 0.5))
			else
				cd.readyAt = 0
			end
		end)
	end
	-- Server có tiếng nói cuối về lúc phun lại được
	player:GetAttributeChangedSignal("BreathReadyAt"):Connect(function()
		local value = player:GetAttribute("BreathReadyAt")
		if type(value) == "number" and not breathOn then
			breathReady = value
		end
	end)
	Net.on("SkillDenied", function(payload: Net.SkillDenied)
		Predict.onDenied(payload)
	end)
end

-- 0..1, 1 là sẵn sàng. Nhận số ô hoặc tên hành động ("Skill1", "Skill2", "Fusion", "Breath")
function Predict.cooldown(slot: number | string): number
	if slot == "Breath" then
		local state = Predict.breathState()
		return if state.phase == "Cooling" then state.ratio else 1
	end
	local cd = cooldowns[if type(slot) == "string" then ACTION_SLOT[slot] else slot]
	if not cd then
		return 1
	end
	return math.clamp(1 - (cd.readyAt - Net.now()) / cd.total, 0, 1)
end

function Predict.isDown(): boolean
	local untilAt = player:GetAttribute("DownUntil")
	return type(untilAt) == "number" and untilAt > Net.now()
end

-- Rồng phụ đủ sức Hợp Hơi chưa (cùng luật với FusionService trên server)
local function partnerReady(): boolean
	return player:GetAttribute("CompanionSpecies") ~= nil
		and ((player:GetAttribute("CompanionLevel") :: number?) or 0) >= fusionRule.minLevel
		and ((player:GetAttribute("CompanionStage") :: number?) or 0) >= fusionRule.minStage
end

-- Bước học Hợp Hơi: Hồn Rồng Cổ cho mượn rồng phụ một lần
local function borrowing(): boolean
	local profile = ProfileStore.get()
	return profile ~= nil and profile.quests.active.m03_fusion == 0
end

function Predict.fusionLock(): number
	return if skillData and skillData.fusion then skillData.fusion.lock else 45
end

-- Bấm được ngay bây giờ không: (được không, lý do nếu không)
function Predict.ready(action: string): (boolean, string?)
	local slot = ACTION_SLOT[action]
	if Predict.isDown() then
		return false, "Down"
	end
	if not slot then
		return true, nil
	end
	if (action == "Skill2" and player:GetAttribute("Stage") == "Baby") or (action == "Fusion" and not partnerReady() and not borrowing()) then
		return false, "Locked"
	end
	if cooldowns[slot].readyAt > Net.now() then
		return false, "Cooldown"
	end
	if slot <= 2 then
		local _, data = skillFor((player:GetAttribute("Element") :: string?) or "Fire", slot)
		if data and ((player:GetAttribute("Mana") :: number?) or math.huge) < data.mana then
			return false, "Mana"
		end
	end
	return true, nil
end

function Predict.lastDenied(): { slot: number, reason: string, at: number }?
	return lastDenied
end

local function mouthCf(): CFrame?
	return DragonController.getMouth(myKey)
end

local function setCooldown(slot: number, seconds: number)
	local cd = cooldowns[slot]
	local now = Net.now()
	cd.castAt, cd.readyAt, cd.total = now, now + seconds, seconds
end

-- Tâm quái gần điểm ngắm, cho chiêu cần danh sách mục tiêu
function Predict.targetsNear(point: Vector3, radius: number): () -> { Vector3 }
	return function()
		local list: { Vector3 } = {}
		for _, info in MobView.list() do
			if info.shown and (info.position - point).Magnitude <= radius and #list < 8 then
				table.insert(list, info.position)
			end
		end
		return list
	end
end

function Predict.onDenied(payload: Net.SkillDenied)
	local slot = payload.slot
	if castId[slot] then
		castId[slot] += 1
	end
	local handle = pendingHandle[slot]
	if handle then
		pendingHandle[slot] = nil
		pcall(handle.Stop, handle)
	end
	if cooldowns[slot] then
		cooldowns[slot].readyAt = 0 -- trả hồi chiêu; nếu server thật sự còn hồi, thuộc tính *ReadyAt sẽ đặt lại ngay
	end
	lastDenied = { slot = slot, reason = payload.reason, at = os.clock() }
	AudioBridge.cue("Deny", mouthCf() or CFrame.identity)
	if payload.reason == "NoTarget" then
		Net.hint("FusionNoTarget", "Chưa có quái nào ở gần để Hợp Hơi")
	end
end

-- Chiêu của mình đã được đoán trong 2 giây qua: SkillFired của server không phát lại
function Predict.wasPredicted(slot: number): boolean
	local at = predictedAt[slot]
	return at ~= nil and Net.now() - at < 2
end

---------------------------------------------------------------- phun hơi
function Predict.breathing(): boolean
	return breathOn
end

-- Firing: ratio là phần hơi còn lại 1 -> 0. Cooling: ratio là tiến độ hồi 0 -> 1.
export type BreathState = { phase: "Ready" | "Firing" | "Cooling", ratio: number }
function Predict.breathState(): BreathState
	local now = Net.now()
	if breathOn then
		return { phase = "Firing", ratio = math.clamp(1 - (now - breathStarted) / B.Burst, 0, 1) }
	elseif now < breathReady then
		return { phase = "Cooling", ratio = math.clamp((now - breathStopped) / math.max(breathReady - breathStopped, 0.01), 0, 1) }
	end
	return { phase = "Ready", ratio = 1 }
end

function Predict.breathStart(getPoint: () -> Vector3, point: Vector3)
	local element = player:GetAttribute("Element")
	if breathOn or type(element) ~= "string" then
		return
	end
	breathOn = true
	breathStarted = Net.now()
	breathTimer, flashTimer = 0, 0.12 -- nhịp trúng đầu tới sau 0,08 giây, bằng lúc hơi thở chạm quái
	EffectsController.startBreath(myKey, element, getPoint)
	AudioBridge.cue("BreathOn", mouthCf() or CFrame.identity)
	Net.fire("BreathStart", point)
end

function Predict.breathStop()
	if not breathOn then
		return
	end
	breathOn = false
	breathStopped = Net.now()
	local spent = math.min(breathStopped - breathStarted, B.Burst)
	breathReady = CombatRules.breathReadyAt(breathStarted, breathStopped, math.ceil(spent / B.Tick), B)
	EffectsController.stopBreath(myKey)
	AudioBridge.cue("BreathOff", mouthCf() or CFrame.identity)
	Net.fire("BreathStop")
end

-- Mỗi khung khi đang phun: gửi hướng 10 lần mỗi giây, đoán trúng mỗi 0,2 giây
function Predict.breathStep(dt: number, point: Vector3, targetId: string?)
	breathTimer += dt
	flashTimer += dt
	if breathTimer >= 0.1 then
		breathTimer = 0
		Net.fire("BreathAim", point)
	end
	if flashTimer >= 0.2 and targetId then
		flashTimer = 0
		local mouth = mouthCf()
		local info = MobView.get(targetId)
		if mouth and info and (info.position - mouth.Position).Magnitude <= B.ConeRange * (B.Element[player:GetAttribute("Element") :: string].range or 1) + info.radius then
			Feedback.foresee(targetId, "Breath", 0.35)
			Feedback.predictHit(targetId, mouth.Position, "Breath")
		end
	end
end

---------------------------------------------------------------- chiêu, Hợp Hơi
local function castSkill(slot: number, point: Vector3, targetId: string?)
	local element = player:GetAttribute("Element")
	local mouth = mouthCf()
	if type(element) ~= "string" or not mouth then
		return
	end
	local name, data = skillFor(element, slot)
	local origin = mouth.Position
	setCooldown(slot, cooldownOf(slot))
	predictedAt[slot] = Net.now()
	DragonController.cast(myKey, point, 0.55, 1.1)
	AudioBridge.cue("Cast" .. element .. slot, mouth)
	if name then
		pendingHandle[slot] = EffectsController.playSkill({
			key = myKey,
			skill = name,
			element = element,
			origin = origin,
			aim = point,
			getTargets = Predict.targetsNear(point, 24),
			seed = math.random(1, 1000000),
		})
	end
	Net.fire("SkillCast", slot, point, targetId)
	-- Đoán trúng: hình chạm quái thì phản hồi ngay lúc đó
	castId[slot] += 1
	local id = castId[slot]
	if data then
		for _, hit in Rules.skillHits(data, origin, point, MobView.candidates(origin, 80), targetId) do
			Feedback.foresee(hit.id, "Skill", hit.delay + 0.45)
			task.delay(hit.delay, function()
				if castId[slot] == id then
					Feedback.predictHit(hit.id, origin, "Skill")
				end
			end)
		end
	end
end

local function castFusion(point: Vector3, targetId: string?)
	local mouth = mouthCf()
	local main = Net.elementOfSpecies(player:GetAttribute("Species") :: string?)
	local companion = Net.elementOfSpecies(player:GetAttribute("CompanionSpecies") :: string?)
	if not mouth or not main then
		return
	end
	setCooldown(3, cooldownOf(3))
	DragonController.cast(myKey, point, 1.6, 0)
	Net.fire("FusionCast", point, targetId)
	if not companion or not partnerReady() then
		return -- rồng mượn: chỉ server biết là con nào, FusionStarted sẽ diễn
	end
	predictedAt[3] = Net.now()
	local pair = if main == companion then "Resonance" else (PAIRS[main .. companion] or PAIRS[companion .. main] or "Resonance")
	AudioBridge.cue("CastFusion", mouth)
	pendingHandle[3] = EffectsController.playFusion({
		key = myKey,
		pair = pair,
		element = main,
		companion = companion,
		origin = mouth.Position,
		aim = point,
		at = Net.now(),
		duet = false,
		getTargets = Predict.targetsNear(point, 14),
	})
end

-- action: "Skill1" | "Skill2" | "Fusion". point, targetId lấy từ Aim.
function Predict.fire(action: string, point: Vector3, targetId: string?)
	-- Bay mà nhìn thẳng xuống thì điểm ngắm nằm ngay dưới chân, không có hướng: bắn về phía trước mặt
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") and Vector3.new(point.X - root.Position.X, 0, point.Z - root.Position.Z).Magnitude < 1 then
		point += Vector3.new(root.CFrame.LookVector.X, 0, root.CFrame.LookVector.Z).Unit * 8
	end
	if action == "Skill1" then
		castSkill(1, point, targetId)
	elseif action == "Skill2" then
		castSkill(2, point, targetId)
	elseif action == "Fusion" then
		castFusion(point, targetId)
	end
end

-- Ngất hoặc mất rồng: bỏ hết phần đang đoán
function Predict.cancelAll()
	Predict.breathStop()
end

return Predict
