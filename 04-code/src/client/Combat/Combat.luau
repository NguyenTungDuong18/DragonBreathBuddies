--!strict
-- Combat: cửa chính của combat phía client. Nối nhập liệu, ngắm, đoán trước, cảm giác trúng đòn và mọi sự kiện mạng.
-- GIAODIEN gọi: Combat.press/release(action), Combat.cooldown(action), Combat.isHolding(), Combat.target(), Combat.view().
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BambooLayout = require(ReplicatedStorage.DBB.BambooLayout)
local GrowthRules = require(ReplicatedStorage.DBB.GrowthRules)
local AudioBridge = require(script.Parent.Parent.AudioBridge)
local Bursts = require(script.Parent.Parent.Bursts)
local DragonController = require(script.Parent.Parent.DragonController)
local EffectsController = require(script.Parent.Parent.EffectsController)
local Palette = require(script.Parent.Parent.Palette)
local RideCamera = require(script.Parent.Parent.RideCamera)
local RideController = require(script.Parent.Parent.RideController)
local Aim = require(script.Parent.Aim)
local CombatInput = require(script.Parent.CombatInput)
local Feedback = require(script.Parent.Feedback)
local MobView = require(script.Parent.MobView)
local Net = require(script.Parent.Net)
local Predict = require(script.Parent.Predict)
local Rules = require(script.Parent.Rules)

local Combat = {}

local player = Players.LocalPlayer
local myKey = Net.myKey()
local ACTIONS_BUFFERED = { "Skill1", "Skill2", "Fusion" }
local SLOT_OF: { [string]: number } = { Skill1 = 1, Skill2 = 2, Fusion = 3 }

local GUARD_RANGE = 26 -- quái đang nhắm gần hơn chừng này thì rồng vào thế đánh

local pending: { [string]: number } = {}
local holdBreath = false -- đang giữ nút phun
local toggledBreath = false -- chế độ "bấm để phun"
local breathCooling = false -- khung trước còn đang hồi hơi
local blockedUntil = 0 -- server vừa ngắt hơi thở của mình: chưa phun lại ngay
local canAct = false
local wasDown = false
local aims: { [string]: Vector3 } = {} -- hướng phun của người khác
local foughtAt = -10 -- lần cuối mình ra đòn
local lastDenyCue = -10
local boundSaved: { speed: number, jump: number }? = nil
local noticeBound = -10
local faceId: string?, faceUntil = nil, -10 -- vừa Hợp Hơi: quay mặt về con này

local function playerOfKey(key: string): Player?
	return Players:GetPlayerByUserId(tonumber(string.sub(key, 2)) or -1)
end

local function elementOfKey(key: string): string
	local other = playerOfKey(key)
	local element = other and other:GetAttribute("Element")
	return if type(element) == "string" then element else "Fire"
end

local function wantsBreath(): boolean
	return holdBreath or toggledBreath
end

-- Rồng từ Thiếu niên: phải ngồi trên lưng mới đánh được
local function needMount(): boolean
	return GrowthRules.needMount((player:GetAttribute("Stage") :: string?) or "Baby", player:GetAttribute("Mounted") == true)
end

-- Chưa ngồi xong trên lưng rồng
local function boarding(): boolean
	return needMount() or (player:GetAttribute("Mounted") == true and not RideController.isRiding()) or DragonController.isMounting(myKey)
end

---------------------------------------------------------------- nhận lệnh bấm
local function deny(reason: string, slot: number)
	local now = os.clock()
	if now - lastDenyCue > 0.25 then
		lastDenyCue = now
		Predict.onDenied({ slot = slot, reason = reason })
	end
end

local function tryFire(action: string)
	if not canAct or not pending[action] or boarding() then
		return
	end
	local ready, reason = Predict.ready(action)
	if Rules.bufferStep(pending, action, os.clock(), ready) then
		local point, target = Aim.point(), Aim.target()
		if action == "Fusion" then -- chiêu hồi 45 giây: luôn rơi vào một con, không bao giờ vào khoảng không
			local character = player.Character
			local root = character and character:FindFirstChild("HumanoidRootPart")
			target = if root and root:IsA("BasePart") then Rules.fusionTarget(MobView.list() :: any, root.Position, Predict.fusionLock(), target) else nil
			local info = if target then MobView.get(target) else nil
			if not info then
				deny("NoTarget", SLOT_OF[action])
				return
			end
			point = info.position
			faceId, faceUntil = target, os.clock() + 1.8 -- người quay theo mục tiêu tới lúc chiêu giáng
			RideCamera.turnTo(function(): Vector3?
				return MobView.positionOf(info.id)
			end, 1.5)
		end
		Predict.fire(action, point, target)
		foughtAt = os.clock()
	elseif not ready and (reason == "Locked" or reason == "Mana") then
		pending[action] = nil
		deny(reason :: string, SLOT_OF[action])
	end
end

function Combat.press(action: string)
	if action == "Breath" then
		if Net.setting("holdBreath", true) == false then
			toggledBreath = not toggledBreath
		else
			holdBreath = true
		end
		return
	end
	if SLOT_OF[action] then
		Rules.bufferPress(pending, action, os.clock(), if boarding() then Rules.MOUNT_BUFFER else nil)
		tryFire(action)
	end
end

function Combat.release(action: string)
	if action == "Breath" and Net.setting("holdBreath", true) ~= false then
		holdBreath = false
	end
end

function Combat.isHolding(): boolean
	return wantsBreath() and Predict.breathing()
end

-- 1 = sẵn sàng. slot: "Breath", "Skill1", "Skill2", "Fusion" hoặc số ô 1, 2, 3
function Combat.cooldown(slot: number | string): number
	return Predict.cooldown(slot)
end

function Combat.target(): string?
	return Aim.target()
end

function Combat.lastDenied(): { slot: number, reason: string, at: number }?
	return Predict.lastDenied()
end

function Combat.view(): { [string]: any }
	return {
		hp = (player:GetAttribute("Hp") :: number?) or 0,
		hpMax = (player:GetAttribute("HpMax") :: number?) or 1,
		mana = (player:GetAttribute("Mana") :: number?) or 0,
		manaMax = (player:GetAttribute("ManaMax") :: number?) or 1,
		targetId = Aim.target(),
		down = Predict.isDown(),
		breath = Predict.breathState(),
		needMount = needMount(),
	}
end

---------------------------------------------------------------- ngất, trói
local function enterDown()
	toggledBreath = false -- còn GIỮ nút phun thì để nguyên holdBreath: tỉnh dậy là phun tiếp
	table.clear(pending)
	Predict.cancelAll()
	local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	local root = humanoid and humanoid.Parent and humanoid.Parent:FindFirstChild("HumanoidRootPart")
	if humanoid and root and root:IsA("BasePart") then
		humanoid.PlatformStand = true -- khóa điều khiển
		local _, yaw = root.CFrame:ToOrientation()
		root.AssemblyLinearVelocity = Vector3.zero
		root.CFrame = CFrame.new(root.Position - Vector3.new(0, 1.5, 0)) * CFrame.Angles(0, yaw, 0) * CFrame.Angles(math.pi / 2, 0, 0) -- nằm ngửa nghỉ
	end
end

local function leaveDown()
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if humanoid and root and root:IsA("BasePart") then
		humanoid.PlatformStand = false
		local position = root.Position + Vector3.new(0, 2, 0)
		local _, yaw = root.CFrame:ToOrientation()
		root.CFrame = CFrame.new(position) * CFrame.Angles(0, yaw, 0) -- đứng dậy
		humanoid:ChangeState(Enum.HumanoidStateType.GettingUp)
	end
end

-- Bị trói: đứng yên, nhắc người chơi phun vào rễ
local function stepBound(now: number)
	local untilAt = player:GetAttribute("Stunned")
	local bound = type(untilAt) == "number" and untilAt > now
	local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if not humanoid then
		return
	end
	if bound and not boundSaved then
		boundSaved = { speed = humanoid.WalkSpeed, jump = humanoid.JumpHeight }
		humanoid.WalkSpeed = 0
		humanoid.JumpHeight = 0
		RideController.setOverride(Vector3.zero) -- đang cưỡi cũng đứng yên
		if os.clock() - noticeBound > 4 then
			noticeBound = os.clock()
			Net.hint("BoundHint", "Bị trói! Nhờ bạn phun vào rễ")
		end
	elseif not bound and boundSaved then
		humanoid.WalkSpeed = boundSaved.speed
		humanoid.JumpHeight = boundSaved.jump
		RideController.setOverride(nil)
		boundSaved = nil
	end
end

---------------------------------------------------------------- mỗi khung
-- Đi bộ: người xoay mượt về hướng đánh khi phun hoặc vừa ra chiêu, thôi đánh thì trả cho Roblox tự xoay
local turning = false
local function faceAim(dt: number, root: BasePart?, fighting: boolean, toward: Vector3?)
	local humanoid = root and root.Parent and root.Parent:FindFirstChildOfClass("Humanoid")
	if not root or not humanoid then
		turning = false
		return
	end
	if not fighting then
		if turning then
			turning = false
			humanoid.AutoRotate = true
		end
		return
	end
	turning = true
	humanoid.AutoRotate = false
	local to = (toward or Aim.point()) - root.Position
	if to.X * to.X + to.Z * to.Z > 1 then
		local _, yaw = root.CFrame:ToOrientation()
		local turn = (math.atan2(-to.X, -to.Z) - yaw + math.pi) % (2 * math.pi) - math.pi
		root.CFrame = CFrame.new(root.Position) * CFrame.Angles(0, yaw + turn * (1 - math.exp(-14 * dt)), 0)
	end
end

local CEILING = 10 -- trong sân boss chỉ bay cao chừng này so với mặt sân
local function stepOutOfBoss(dt: number, root: BasePart, riding: boolean)
	local ceiling: number? = nil
	for _, info in MobView.list() do
		if info.boss and info.alive then
			local at, arena = root.Position, BambooLayout.Arena
			if (at.X - arena.x) ^ 2 + (at.Z - arena.z) ^ 2 < (arena.radius + BambooLayout.ArenaRim) ^ 2 then
				ceiling = arena.y + CEILING
			end
			local x, z = Rules.pushOut(at.X, at.Z, info.ground.X, info.ground.Z, info.radius + (if riding then 3 else 0), dt)
			if x ~= 0 or z ~= 0 then
				root.CFrame += Vector3.new(x, 0, z)
			end
		end
	end
	RideController.setCeiling(ceiling)
end

function Combat.step(dt: number, root: BasePart?, riding: boolean, active: boolean)
	local now = Net.now()
	local down = Predict.isDown()
	if down ~= wasDown then
		wasDown = down
		if down then
			enterDown()
		else
			leaveDown()
		end
	end
	stepBound(now)
	canAct = active and not down and root ~= nil and ((player:GetAttribute("Stunned") :: number?) or 0) <= now
	if not canAct or not root then
		if Predict.breathing() then
			Predict.breathStop()
		end
		table.clear(pending)
		Aim.step(dt, nil, riding)
		DragonController.setFoe(myKey, nil)
		RideCamera.setFoe(nil)
		faceAim(dt, root, false)
		return
	end
	Aim.step(dt, root, riding)
	local target = Aim.target()
	local close = target ~= nil and root ~= nil and (Aim.point() - root.Position).Magnitude < GUARD_RANGE
	DragonController.setFoe(myKey, if target and (close or os.clock() - foughtAt < 4) then Aim.point() else nil)
	for _, action in ACTIONS_BUFFERED do
		tryFire(action)
	end
	local want = wantsBreath() and os.clock() >= blockedUntil
	if boarding() then
		-- Bấm đánh lúc còn dưới đất: tự nhảy lên rồng rồi đánh tiếp. Đang leo thong thả thì leo gấp.
		if want or next(pending) then
			if needMount() then
				RideController.quickMount()
			elseif DragonController.mountCamera(myKey) then
				DragonController.skipMount(myKey)
			end
		end
		want = false
	end
	local breath = Predict.breathState()
	if breath.phase == "Firing" and (not want or breath.ratio <= 0) then
		if want then
			AudioBridge.cue("BreathEmpty", CFrame.new(Combat.mouth() or root.Position))
		end
		Predict.breathStop()
	elseif breath.phase == "Ready" then
		if want then
			Predict.breathStart(Aim.point, Aim.point())
		elseif breathCooling then
			AudioBridge.cue("BreathReady", CFrame.new(Combat.mouth() or root.Position))
		end
	end
	breathCooling = breath.phase == "Cooling"
	if Predict.breathing() then
		Predict.breathStep(dt, Aim.point(), Aim.target())
		foughtAt = os.clock()
	end
	local toward = if faceId and os.clock() < faceUntil then MobView.positionOf(faceId) else nil
	faceAim(dt, root, not riding and (toward ~= nil or Predict.breathing() or os.clock() - foughtAt < 0.6), toward)
	stepOutOfBoss(dt, root, riding)
	RideCamera.setFoe(if target and os.clock() - foughtAt < 3 then Aim.point() else nil)
end

function Combat.mouth(): Vector3?
	local mouth = DragonController.getMouth(myKey)
	return if mouth then mouth.Position else nil
end

---------------------------------------------------------------- sự kiện mạng
local function fallbackPoint(key: string): Vector3
	local mouth = DragonController.getMouth(key)
	return if mouth then mouth.Position + DragonController.getAim(key) * 18 else Vector3.zero
end

local function targetPositions(ids: { string }?): (() -> { Vector3 })?
	if not ids then
		return nil
	end
	return function()
		local list: { Vector3 } = {}
		for _, id in ids do
			local at = MobView.positionOf(id)
			if at then
				table.insert(list, at)
			end
		end
		return list
	end
end

local function connect()
	Net.on("BreathBegan", function(p: Net.BreathBegan)
		if p.key == myKey then
			return -- đã phun ngay lúc bấm
		end
		DragonController.refresh()
		aims[p.key] = p.aim
		EffectsController.startBreath(p.key, p.element, function(): Vector3
			return aims[p.key] or fallbackPoint(p.key)
		end)
	end)
	Net.on("BreathAims", function(list: { Net.Aim })
		for _, a in list do
			if a.key ~= myKey then
				aims[a.key] = a.aim
				EffectsController.touchBreath(a.key)
			end
		end
	end)
	Net.on("BreathEnded", function(p: { key: string })
		if p.key == myKey then
			if Predict.breathing() then
				Predict.breathStop()
				blockedUntil = os.clock() + 0.3
			end
		else
			EffectsController.stopBreath(p.key)
			aims[p.key] = nil
		end
	end)
	Net.on("SkillFired", function(p: Net.SkillFired)
		if p.key == myKey then
			return -- chiêu của mình đã chạy từ lúc bấm
		end
		DragonController.cast(p.key, p.aim, 0.5, 1)
		EffectsController.playSkill({
			key = p.key,
			skill = p.skill,
			element = elementOfKey(p.key),
			origin = p.origin,
			aim = p.aim,
			getTargets = targetPositions(p.targets),
			seed = p.seed,
		})
	end)
	Net.on("Hits", function(list: { Net.Hit })
		local origin = Combat.mouth() or Vector3.zero
		for _, hit in list do
			Feedback.onHit(hit, origin)
		end
	end)
	Net.on("MobAct", function(act: Net.MobAct)
		MobView.act(act)
		EffectsController.telegraph(act)
	end)
	Net.on("PlayerHit", function(p: Net.PlayerHit)
		Feedback.onPlayerHit(p)
	end)
	Net.on("MobDown", function(p: Net.MobDown)
		local info = MobView.get(p.id)
		local mine = false
		local toward: (() -> Vector3)? = nil
		for _, userId in p.by do
			if userId == player.UserId then
				mine = true
			end
		end
		local first = p.by[1]
		local killer = if first then Players:GetPlayerByUserId(first) else nil
		local killerRoot = killer and killer.Character and killer.Character:FindFirstChild("HumanoidRootPart")
		if killerRoot and killerRoot:IsA("BasePart") then
			toward = function(): Vector3 -- đom đóm bay theo người đang chạy
				return killerRoot.Position
			end
		end
		Feedback.onKill(p.position, if info then info.height else 3, mine, toward)
	end)
	Net.on("FusionStarted", function(p: Net.FusionStarted)
		if p.userId == player.UserId and Predict.wasPredicted(3) then
			return
		end
		local key = Net.key(p.userId)
		DragonController.cast(key, p.aim, 1.6, 0)
		EffectsController.playFusion({
			key = key,
			pair = p.pair,
			element = Net.elementOfSpecies(p.main) or p.main,
			companion = Net.elementOfSpecies(p.companion) or p.companion,
			origin = p.origin,
			aim = p.aim,
			at = p.at,
			duet = p.duet,
			getTargets = Predict.targetsNear(p.aim, 14),
			partner = if p.partner then Net.key(p.partner) else nil,
		})
	end)
	Net.on("LevelUp", function(p: { userId: number, level: number, points: number })
		local key = Net.key(p.userId)
		Feedback.levelUp(key, elementOfKey(key))
	end)
	Net.on("Reward", function(r: { position: Vector3?, gold: number? })
		if r.position and (r.gold or 0) > 0 then
			-- vảy vàng nảy ra tại chỗ quái tan
			Bursts.shards(r.position, { Palette.Gold, Palette.Cream }, if Net.potato() then 1 else 3, 7)
		end
	end)
end

function Combat.init(root: Instance)
	MobView.init(root)
	Feedback.init(player:WaitForChild("PlayerGui"))
	Predict.init()
	CombatInput.init(Combat.press, Combat.release)
	connect()
	task.spawn(Feedback.loadVfx, root)
end

return Combat
