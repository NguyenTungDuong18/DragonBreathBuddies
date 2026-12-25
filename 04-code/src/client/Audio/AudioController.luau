--!strict
-- AudioController: đầu mối âm thanh. Tự nghe Remote và attribute của Player rồi phát tiếng; module khác chỉ cần:
--   init(), step(dt), ui("Click"|"Open"|"Close"|"Error"|"Buy"), play(tên, vị trí?), setMusic(on), setSound(on)
--   cue(kind, vị trí): nhận tên khoảnh khắc từ đội Cưỡi và đội Trứng để tiếng khớp đúng khung hình:
--     Cưỡi: MountRunStep, MountLeap, MountFlip, MountLand, DismountLand (cũ: YouthHop, YouthSit, AdultLeap, AdultLand, AdultRoar, Dismount)
--     Trứng: EggShake, EggCrack1, EggCrack2, EggCrack3, EggHold, EggBurst, BabyPeek, BabyShake, HatchReveal_Common|Rare|Epic|Legendary|Mythic
--   Đã nhận cue nhóm nào thì thôi tự đoán giờ nhóm đó (tránh kêu đôi); chưa từng nhận thì vẫn dùng cách cũ.
--   Chiến đấu (Mốc 6+7): nghe Remote SkillFired, Hits, MobAct, MobDown, PlayerHit, BossEvent, FusionStarted, LevelUp, SkillDenied và attribute của Player (DownUntil, Hp...).
--     cue của đội Combat (phản hồi tức thì trên máy mình, Remote tới sau bị bỏ nếu cue vừa kêu): HitBreath, HitSkill, HitStrong, MobPurify, PlayerHurt, PlayerDown, PlayerUp,
--     BreathOn, BreathOff, BreathEmpty, BreathReady, Deny, CastFire1/2, CastWind1/2, CastIce1/2, CastStorm1/2, CastFusion,
--     XpTick (mỗi hạt kinh nghiệm bay vào thanh), LevelUp, EvolveStart, EvolveReveal.
--   Âm lượng 5 nhóm (volMaster, volMusic, volSfx, volDragon, volUi) và muteUnfocused đọc từ Settings.get mỗi 0,1 giây.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Music = require(script.Parent.Music)
local Recipes = require(script.Parent.Recipes)
local SoundBook = require(script.Parent.SoundBook)
local SoundPool = require(script.Parent.SoundPool)

local AudioController = {}

type Breath = { element: string, voice: SoundPool.Voice?, startedAt: number, userId: number? }
type Later = { at: number, name: string, position: Vector3?, volume: number, legacyEgg: number?, speed: number?, mob: string?, evolve: boolean? }

local player = Players.LocalPlayer
local random = Random.new()
local breaths: { [string]: Breath } = {}
local queue: { Later } = {}
local clock, slowTimer = 0, 0
local soundOn, focused = true, true
local dragons: any, ride: any, layout: any = nil, nil, nil
local settings: any, mobView: any = nil, nil
local cuedAt: { [string]: number } = {} -- lần gần nhất đội Combat gọi cue từng nhóm: Remote tới sau (cùng việc) bị bỏ để khỏi kêu đôi
local heardLevelUp = false
local LADDER = { 0, 2, 4, 7, 9, 12, 14, 16, 19, 21, 24 } -- ngũ cung, tính bằng nửa cung
local xpCombo, xpAt = 0, -100
local goldCombo, goldAt = 0, -100 -- nhặt vảy liên tiếp: cao độ leo thang ngũ cung
local beatAt = 0 -- nhịp tim máu thấp
local bossStepAt = 0
local readyAt: { [string]: number } = {} -- tên attribute -> giờ server chiêu sẵn sàng (chờ kêu)
local lastVolumes = ""
local lastBoss: Instance? = nil
local bossScanAt = 0
local burnAt = -100
local heardHitAt = -100 -- lần gần nhất Remote Hits tự phát tiếng: cue cùng khung hình thì im
local cuedBreath = false -- đội Combat đã gọi BreathOn/BreathOff thì hơi của mình theo cue (không trễ mạng), bỏ Remote
local skills: any = nil -- Balance.Skills.skills
local cuedMount = false -- có người gọi cue của cưỡi rồng thì thôi tự đoán giờ lên rồng
local everEggCue = false -- đã từng nhận cue Egg* thì bỏ hẳn cách bắt sự kiện cũ của trứng
local eggCueAt = -100 -- lần cue trứng gần nhất, để loại tiếng cũ đang xếp hàng
local lastActive = 0

-- vùng và chuyến bay
local zone = "Plaza"
local fastTime, slowTime, isFast = 0, 0, false
local flying, speed, landedFrom = false, 0, 0
local turning, swooshAt = 0, 0 -- tốc độ quay (radian mỗi giây), giờ được vút tiếp
local stride = 0
local sea: SoundPool.Voice?, windLo: SoundPool.Voice?, windHi: SoundPool.Voice?, cave: SoundPool.Voice? = nil, nil, nil, nil
local areaLoop: SoundPool.Voice?, areaName: string? = nil, nil -- nền riêng của khu rừng đang đứng
local eggHold: SoundPool.Voice? = nil
local eggHoldUntil = 0
local seaLevel, windLevel, hiLevel, caveLevel = 0, 0, 0, 0
local bellAt, dripAt, callAt, birdAt, breatheAt = 6, 3, 14, 9, 12

-- Khớp với HatchScene và MomentChoreo (cách cũ, khi chưa có cue)
local CRACK_AT, OPEN_AT = { 1.5, 2.7, 3.8 }, 5.2
local ASCEND_REVEAL = 3.1

---------------------------------------------------------------- tiện ích
local function play(name: string, position: Vector3?, volume: number?, pitch: number?, seek: number?)
	if soundOn then
		SoundPool.play(name, position, volume, pitch, seek)
	end
end

-- Giờ server (Workspace:GetServerTimeNow); không có thì dùng đồng hồ cục bộ (bài kiểm tra)
local function serverNow(): number
	local ok, now = pcall(function()
		return Workspace:GetServerTimeNow()
	end)
	return if ok and type(now) == "number" then now else clock
end

local function setting(key: string, default: any): any
	if settings then
		local ok, value = pcall(settings.get, key)
		if ok and value ~= nil then
			return value
		end
	end
	return default
end

local function later(seconds: number, name: string, position: Vector3?, volume: number?, legacyEgg: number?, speed: number?, mob: string?, evolve: boolean?)
	table.insert(queue, { at = clock + math.max(0, seconds - SoundPool.lead(name)), name = name, position = position, volume = volume or 1, legacyEgg = legacyEgg, speed = speed, mob = mob, evolve = evolve })
end

local function active()
	lastActive = clock
end

local function rootOf(who: Player?): BasePart?
	local character = who and who.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root else nil
end

local function placeOf(userId: number): Vector3?
	local root = rootOf(Players:GetPlayerByUserId(userId))
	return if root then root.Position else nil
end

local function mouthOf(key: string, userId: number?): Vector3?
	if dragons then
		local ok, mouth = pcall(dragons.getMouth, key)
		if ok and typeof(mouth) == "CFrame" then
			return mouth.Position
		end
	end
	return if userId then placeOf(userId) else nil
end

local function nearCamera(position: Vector3, within: number): boolean
	local camera = Workspace.CurrentCamera
	return camera ~= nil and (camera.CFrame.Position - position).Magnitude < within
end

---------------------------------------------------------------- hơi thở
local function endBreath(key: string)
	local breath = breaths[key]
	if breath then
		breaths[key] = nil
		if breath.voice then
			SoundPool.release(breath.voice, 0.22)
			play("BreathEnd" .. breath.element, mouthOf(key, breath.userId))
		end
	end
end

local function beginBreath(payload: any)
	local key, element = payload.key, payload.element
	if type(key) ~= "string" or type(element) ~= "string" then
		return
	end
	endBreath(key)
	local userId = tonumber((string.match(key, "^%a(%-?%d+)$")))
	local breath: Breath = { element = element, voice = nil, startedAt = clock, userId = userId }
	breaths[key] = breath
	local position = mouthOf(key, userId)
	if userId == player.UserId then
		active()
		Music.burst(2.5) -- hơi của mình: bộ gõ bùng lên
	end
	if position and soundOn then
		play("BreathStart" .. element, position)
		breath.voice = SoundPool.hold("BreathLoop" .. element, position, 0.18)
		-- Rồng lớn gừ nhẹ trước khi thổi
		local who = if userId then Players:GetPlayerByUserId(userId) else nil
		if who and who:GetAttribute("Stage") == "Adult" and random:NextNumber() < 0.4 then
			play("AdultGrowl", position, 0.55)
		end
	end
end

-- Phun giữ bao lâu cũng được. Sau tiếng mồi, vòng lặp lắng xuống để nhường chỗ cho tiếng trúng đòn và đỡ mệt tai.
-- Phòng khi không có BreathEnded: chủ rồng rời game hoặc ngất thì tự tắt.
local function stepBreaths()
	for key, breath in breaths do
		local owner = if breath.userId then Players:GetPlayerByUserId(breath.userId) else nil
		if breath.userId and (not owner or owner:GetAttribute("DownUntil") ~= nil) then
			endBreath(key)
		elseif breath.voice then
			SoundPool.setLevel(breath.voice, 1 - 0.35 * math.clamp(clock - breath.startedAt - 0.5, 0, 1))
			local position = mouthOf(key, breath.userId)
			if position then
				SoundPool.move(breath.voice, position)
			end
		end
	end
end

local function isMyKey(key: any): boolean
	return type(key) == "string" and tonumber((string.match(key, "^p(%-?%d+)$"))) == player.UserId
end

---------------------------------------------------------------- chiến đấu
local MOB_PREFIX: { [string]: string } = { MangTinh = "Mang", CuMoc = "CuMoc", TreGay = "TreGay", TreTramDot = "TreTramDot", MocTinh = "Boss" }
local PURIFY_PITCH: { [string]: number } = { MangTinh = 1.18, CuMoc = 1, TreGay = 1.05, TreTramDot = 0.9 }
-- Tên cue của đội Combat -> chiêu
local CAST_CUES: { [string]: string } = {
	CastFire1 = "FireBall", CastFire2 = "FireCoil", CastWind1 = "WindBlade", CastWind2 = "WindVortex",
	CastIce1 = "IceLance", CastIce2 = "IceGarden", CastStorm1 = "StormChain", CastStorm2 = "StormStep",
}

local function mobsFolder(): Instance?
	return ReplicatedStorage:FindFirstChild("DBBMobs")
end

local function mobOf(id: any): Instance?
	local folder = mobsFolder()
	return if folder and type(id) == "string" then folder:FindFirstChild(id) else nil
end

local function kindOfMob(id: any): string?
	local mob = mobOf(id)
	local kind = if mob then mob:GetAttribute("Kind") else nil
	return if type(kind) == "string" then kind else nil
end

local function positionOfMob(id: any): Vector3?
	if mobView then
		local ok, at = pcall(mobView.positionOf, id)
		if ok and typeof(at) == "Vector3" then
			return at
		end
	end
	local mob = mobOf(id)
	if mob then
		local x, y, z = mob:GetAttribute("X"), mob:GetAttribute("Y"), mob:GetAttribute("Z")
		if type(x) == "number" and type(y) == "number" and type(z) == "number" then
			return Vector3.new(x, y, z)
		end
	end
	return nil
end

-- Loại quái gần một điểm nhất (cue MobPurify không mang tên quái)
local function kindNear(at: Vector3?): string
	local best, bestKind = math.huge, "MangTinh"
	local folder = mobsFolder()
	if folder and at then
		for _, mob in folder:GetChildren() do
			local p = positionOfMob(mob.Name)
			local kind = mob:GetAttribute("Kind")
			if p and type(kind) == "string" and (p - at).Magnitude < best then
				best, bestKind = (p - at).Magnitude, kind
			end
		end
	end
	return bestKind
end

local function myElement(): string
	local element = player:GetAttribute("Element")
	return if type(element) == "string" and table.find(SoundBook.ELEMENTS, element) then element else "Fire"
end

-- true: cue của đội Combat vừa kêu, Remote cùng việc tới sau nên im
local function fromCue(group: string, window: number?): boolean
	return clock - (cuedAt[group] or -100) < (window or 0.6)
end

local function combat()
	Music.combat()
	active()
end

local function userOf(key: any): number?
	return if type(key) == "string" then tonumber((string.match(key, "^%a(%-?%d+)$"))) else nil
end

-- Tung chiêu: Blast đúng lúc đạn tới. Số (tốc độ, tầm, trễ) đọc từ Balance.Skills; Cast do người gọi phát
local function castSkill(skill: string, origin: Vector3, aim: Vector3?, targets: { any }?, mine: boolean, lateness: number)
	local info = skills and skills[skill]
	if not info then
		return
	end
	local volume = if mine then 1 else 0.7
	local delta = if aim then aim - origin else Vector3.zero
	-- aim có thể là điểm hoặc hướng: gần gốc quá thì coi là hướng
	local isPoint = delta.Magnitude > 1.5
	local dir = if isPoint then delta.Unit elseif aim and aim.Magnitude > 0.01 then aim.Unit else Vector3.new(0, 0, -1)
	local reach = math.min(info.range, if isPoint then delta.Magnitude else info.range)
	local function blast(delay: number, at: Vector3, scale: number?)
		later(math.max(0, delay - lateness), skill .. "Blast", at, volume * (scale or 1))
	end
	if info.kind == "Burst" then
		blast(info.delay, origin)
	elseif info.kind == "Vortex" then
		blast(info.duration, origin + dir * reach)
	elseif info.kind == "Step" then
		blast(info.delay, origin, 0.8)
		blast(info.delay + 0.02, origin + dir * reach, 1)
	elseif info.kind == "Chain" then
		local n = 0
		for _, id in targets or {} do
			local at = positionOfMob(id)
			if at and n < info.hops then
				blast(0.05 + info.step * n, at, 0.85 ^ n)
				n += 1
			end
		end
		if n == 0 then
			blast(0.1, origin + dir * reach)
		end
	else
		blast(reach / info.speed, origin + dir * reach) -- Ball, Beam: nổ ở cuối đường
	end
end

local function hitSound(kind: string, strong: boolean, at: Vector3?, volume: number)
	local element = myElement()
	if kind == "Burn" then
		play("HitFireLight", at, volume * 0.45)
	elseif strong or kind == "Skill" or kind == "Fusion" then
		play("Hit" .. element .. "Heavy", at, volume)
	else
		play("Hit" .. element .. "Light", at, volume)
	end
end

local function onHits(list: any)
	combat()
	local cued = fromCue("hit", 0.35) -- cue đã lo tiếng trúng: ở đây chỉ thêm tiếng quái kêu
	if not cued then
		heardHitAt = clock
	end
	local light, heavy, burn = 0, 0, false
	for _, hit in list do
		if type(hit) == "table" then
			local strong = hit.strong == true or hit.kind == "Skill" or hit.kind == "Fusion"
			local at = positionOfMob(hit.id)
			-- Gộp tiếng dày: mỗi lượt gửi tối đa 2 tiếng nhẹ + 1 tiếng nặng + 1 tiếng cháy; còn lại im
			if hit.kind == "Burn" then
				if not burn and clock - burnAt > 0.4 then -- lửa cháy gây thương 10 lần mỗi giây: chỉ xèo khẽ 0,4 giây một lần
					burn = true
					if not cued then
						burnAt = clock
						hitSound("Burn", false, at, 1)
					end
				end
			elseif strong then
				if heavy < 1 then
					heavy += 1
					if not cued then
						hitSound(hit.kind, true, at, if hit.strong == true then 1 else 0.85)
					end
					local prefix = MOB_PREFIX[kindOfMob(hit.id) or ""]
					if prefix and prefix ~= "Boss" then
						play(prefix .. "Hurt", at, 0.9)
					end
				end
			elseif light < 2 then
				light += 1
				if not cued then
					hitSound(hit.kind, false, at, if light == 1 then 1 else 0.6)
				end
				local prefix = MOB_PREFIX[kindOfMob(hit.id) or ""]
				if light == 1 and prefix and prefix ~= "Boss" and random:NextNumber() < 0.5 then
					play(prefix .. "Hurt", at, 0.6)
				end
			end
		end
	end
end

-- Quái đã tan, choáng hoặc đóng băng lúc đang gồng thì đòn không ra: tiếng ra đòn cũng im
local function interrupted(id: string): boolean
	local mob = mobOf(id)
	local state = mob and mob:GetAttribute("State")
	local frozen = mob and mob:GetAttribute("FrozenUntil")
	return mob == nil or state == "Purify" or state == "Stagger" or (type(frozen) == "number" and frozen > serverNow())
end

local function onMobAct(payload: any)
	local kind = kindOfMob(payload.id)
	local id = tostring(payload.id)
	local prefix = MOB_PREFIX[kind or ""]
	if not prefix then
		return
	end
	local origin = payload.origin
	local at: Vector3? = if typeof(origin) == "Vector3" then origin else positionOfMob(payload.id)
	if at and nearCamera(at, 80) then
		combat()
	end
	local now = serverNow()
	local startIn = math.max(0, (tonumber(payload.at) or now) - now)
	local hitIn = math.max(0, (tonumber(payload.hitAt) or now) - now)
	if prefix == "Boss" then
		-- Tên đòn do BossService đặt. Appear (BossEvent lo) và Dazed (State "Stagger" lo) không có tiếng ở đây
		local act = payload.act
		if act == "Ring" then
			later(startIn, "BossThorns", at, 1, nil, nil, id)
		elseif act == "Root" or act == "Roots" then
			later(math.max(startIn, hitIn - 0.9), "BossRoots", at, 1, nil, nil, id) -- trong tiếng: ì ầm 0,9 giây rồi trồi
		elseif act == "Rage" then
			later(startIn, "BossRoar", at, 0.8)
		elseif act == "Sweep" then
			later(math.max(0, hitIn - 0.18), "BossSlam", at, 1, nil, nil, id) -- trong tiếng: vút 0,18 giây rồi nện
		end
	else
		later(startIn, prefix .. "Windup", at, 1)
		later(hitIn, prefix .. "Strike", at, 1, nil, nil, id)
	end
end

local function onMobDown(payload: any)
	local at: Vector3? = if typeof(payload.position) == "Vector3" then payload.position else positionOfMob(payload.id)
	local mine = false
	for _, who in if type(payload.by) == "table" then payload.by else {} do
		if who == player.UserId or (type(who) == "table" and who.userId == player.UserId) then
			mine = true
		end
	end
	if mine then
		combat()
	end
	if payload.kind ~= "MocTinh" and not fromCue("purify", 0.1) then -- Mộc Tinh: BossEvent Down lo
		play("MobPurify", at, if mine then 1 else 0.6, PURIFY_PITCH[tostring(payload.kind)] or 1)
	end
end

local function onPlayerHit(payload: any)
	combat()
	if fromCue("hurt", 0.4) then
		return
	end
	local hpMax = player:GetAttribute("HpMax")
	local ratio = math.clamp((tonumber(payload.amount) or 0) / (if type(hpMax) == "number" and hpMax > 0 then hpMax else 100), 0, 1)
	play("PlayerHurt", nil, 0.85 + 0.15 * ratio, if ratio > 0.15 then 0.92 else 1)
	if ratio > 0.15 then
		Music.duck(0.6, 0.5)
	end
end

local function onBossEvent(payload: any)
	local kind = payload.kind
	-- Người ở sân boss nghe đủ; người ở xa chỉ nghe cồng vọng lại
	local here = player:GetAttribute("Area") == payload.area
	if kind == "Soon" then
		for i = 0, 2 do
			later(i * 0.9, "BossGong", nil, if here then 0.8 else 0.5)
		end
	elseif kind == "Appear" then
		play("BossGong", nil, if here then 1 else 0.5)
	elseif kind == "Down" then
		play("BossPurify", nil, if here then 1 else 0.35)
	elseif here and (kind == "Low" or kind == "Reset") then
		play("BossGong", nil, 0.55)
	end
	if here and (kind == "Appear" or kind == "Phase") then
		later(if kind == "Appear" then 0.5 else 0, "BossRoar", nil, 1)
	end
	if here and kind ~= "Soon" and kind ~= "Low" then
		Music.duck(0.35, 4)
	end
end

local function onFusion(payload: any)
	local userId = payload.userId
	local mine = userId == player.UserId
	local origin: Vector3? = if typeof(payload.origin) == "Vector3" then payload.origin else placeOf(userId)
	if not mine and not origin then
		return
	end
	-- Mình đã bấm (cue CastFusion) thì tính giờ từ lúc bấm, để tiếng cặp hệ khớp với cảnh đang phát
	local cued = mine and fromCue("fusion", 1.5)
	local lateness = if cued then clock - cuedAt.fusion else math.clamp(serverNow() - (tonumber(payload.at) or serverNow()), 0, 1.5)
	local volume = if mine then 1 else 0.8
	if not cued then
		play("FusionScene", if mine then nil else origin, volume, 1, lateness)
	end
	local pair = "FusionPair_" .. tostring(payload.pair)
	if SoundBook.entries[pair] then
		if lateness >= 1.6 then
			play(pair, origin, volume, 1, lateness - 1.6)
		else
			later(1.6 - lateness, pair, origin, volume)
		end
	end
	if mine or (origin and nearCamera(origin, 160)) then
		Music.duck(0.4, 3.4 - lateness)
		Music.burst(3.5)
	end
	if mine then
		combat()
	end
end

local function onSkillFired(payload: any)
	local skill = tostring(payload.skill)
	local userId = userOf(payload.key)
	local mine = userId == player.UserId
	local origin: Vector3? = if typeof(payload.origin) == "Vector3" then payload.origin elseif userId then placeOf(userId) else nil
	if not origin or not SoundBook.entries[skill .. "Cast"] then
		return
	end
	if mine then
		combat()
	end
	local lateness = math.clamp(serverNow() - (tonumber(payload.at) or serverNow()), 0, 1)
	if not (mine and fromCue("skill", 0.8)) then
		play(skill .. "Cast", origin, if mine then 1 else 0.7)
	end
	castSkill(skill, origin, if typeof(payload.aim) == "Vector3" then payload.aim else nil, if type(payload.targets) == "table" then payload.targets else nil, mine, lateness)
end

-- Remote LevelUp và cue LevelUp cùng báo một việc: cái nào tới trước thì kêu
local function levelUp()
	if not fromCue("level", 1.5) then
		cuedAt.level = clock
		play("LevelUp")
		Music.duck(0.35, 2.4)
	end
end

local function onLevelUp(payload: any)
	heardLevelUp = true
	active()
	if payload.userId == player.UserId then
		levelUp()
	else
		local at = placeOf(payload.userId)
		if at then
			play("LevelUp", at, 0.5)
		end
	end
end

local function onSkillDenied(payload: any)
	if fromCue("deny", 0.4) then
		return
	end
	if payload.reason == "Mana" or payload.reason == "Cooldown" then
		play("NoMana", nil, if payload.reason == "Mana" then 1 else 0.6)
	else
		play("UiError")
	end
end

---------------------------------------------------------------- trứng nở
local function startHatchMusic()
	if Music.sceneName() == nil then
		Music.scene("Hatch")
	end
end

local function releaseEggHold()
	if eggHold then
		SoundPool.release(eggHold, 0.25)
		eggHold = nil
	end
end

-- Nạp trước đúng thứ sắp dùng: máy yếu không giữ gần 300 bản thu. Tiếng ngoài danh sách vẫn tự nạp lúc kêu, chỉ trễ lần đầu
local ELEMENTS = { "Fire", "Wind", "Ice", "Storm" }
local loadedFor = ""
local function preloadFor(groups: { [string]: boolean }, element: string?)
	local names = {}
	for _, name in Recipes.names do
		if groups[Recipes.book[name].group] then
			local other = false
			for _, e in ELEMENTS do
				local its = string.find(name, "^" .. e) or string.find(name, "^Hit" .. e) or string.find(name, "^Breath") and string.find(name, e .. "$")
				other = other or its ~= nil and e ~= element
			end
			if not other then
				table.insert(names, name)
			end
		end
	end
	task.spawn(SoundPool.preload, names)
end

---------------------------------------------------------------- sự kiện
local HANDLERS: { [string]: (any) -> () } = {
	BreathBegan = function(payload)
		if not (cuedBreath and isMyKey(payload.key)) then
			beginBreath(payload)
		end
	end,
	BreathEnded = function(payload)
		if not (cuedBreath and isMyKey(payload.key)) then
			endBreath(payload.key)
		end
	end,
	SkillFired = onSkillFired,
	Hits = onHits,
	MobAct = onMobAct,
	MobDown = onMobDown,
	PlayerHit = onPlayerHit,
	BossEvent = onBossEvent,
	FusionStarted = onFusion,
	LevelUp = onLevelUp,
	SkillDenied = onSkillDenied,
	Reward = function(reward)
		active()
		local coins = math.clamp(math.ceil((reward.gold or 0) / 6), if (reward.gold or 0) > 0 then 1 else 0, 4)
		-- Nhặt vảy liên tiếp (cách nhau dưới 1,3 giây): cao độ leo thang ngũ cung, tối đa hai quãng tám
		if clock - goldAt > 1.3 then
			goldCombo = 0
		end
		for i = 1, coins do
			local step = LADDER[math.min(goldCombo + 1, 11)]
			goldCombo += 1
			later((i - 1) * 0.075, "Gold", nil, 1, nil, 2 ^ (step / 12))
		end
		if coins > 0 then
			goldAt = clock + 0.075 * coins
		end
		if (reward.hearts or 0) > 0 then
			later(0.3, "Heart")
		end
	end,
	Evolved = function(payload)
		active()
		local mine = payload.userId == player.UserId
		local at = if mine then nil else placeOf(payload.userId)
		if not mine and not at then
			return
		end
		-- Dâng lên từ từ rồi nổ đúng lúc thân mới hiện ra, sau đó rồng cất tiếng. Đã có cue EvolveStart, EvolveReveal thì theo cue
		local adult = payload.stage == "Adult"
		local reveal = if adult then ASCEND_REVEAL else 2.2
		if not (mine and fromCue("evolveStart", 2)) then
			play("EvolveStart", at)
		end
		later(reveal, "EvolveReveal", at, 1, nil, nil, nil, mine)
		later(reveal + 0.5, if adult then "AdultRoar" else "YouthCall", placeOf(payload.userId))
		if mine then
			Music.duck(0.15, reveal + 2)
		end
	end,
	Hatched = function(payload)
		preloadFor({ Egg = true })
		active()
		-- Đã có đội Trứng gọi cue thì chỉ làm phần nhạc nền, không tự đoán tiếng nữa (kẻo kêu đôi)
		if everEggCue then
			return
		end
		local mine = payload.userId == player.UserId
		local at: Vector3 = payload.position
		local egg = at + Vector3.new(0, 2, 0)
		local from = clock
		if mine then
			startHatchMusic()
		end
		for i, seconds in CRACK_AT do
			later(seconds - 0.12, "EggShake", egg, 1, from)
			later(seconds, "EggCrack" .. i, egg, 1, from)
		end
		later(OPEN_AT, "EggBurst", egg, 1, from)
		later(OPEN_AT + 0.05, "HatchReveal_" .. tostring(payload.rarity), if mine then nil else egg, 1, from)
		later(OPEN_AT + 0.9, "BabyChirp", egg, 1, from)
		if mine then
			later(OPEN_AT, "_EndHatchMusic", nil, 1, from)
			Music.duck(0.3, OPEN_AT + 2.5)
		end
	end,
}

-- Tiếng nhỏ gắn với từng cue: { trễ, tên, độ to }
local MOMENTS: { [string]: { { any } } } = {
	-- tên cũ của màn leo lên
	YouthHop = { { 0, "MountLeap", 1 } },
	YouthSit = { { 0, "YouthCall", 0.8 } },
	AdultLeap = { { 0, "MountLeap", 1 } },
	AdultLand = { { 0, "AdultLand", 1 } },
	AdultRoar = { { 0, "AdultRoar", 1 } },
	Dismount = { { 0, "DismountLand", 0.8 } },
	-- tên mới
	MountLeap = { { 0, "MountLeap", 1 } },
	MountFlip = { { 0, "MountFlip", 1 } },
	MountLand = { { 0, "MountLand", 1 } },
	DismountLand = { { 0, "DismountLand", 1 } },
	EggShake = { { 0, "EggShake", 1 } },
	EggCrack1 = { { 0, "EggCrack1", 1 } },
	EggCrack2 = { { 0, "EggCrack2", 1 } },
	EggCrack3 = { { 0, "EggCrack3", 1 } },
	BabyPeek = { { 0, "BabyPeek", 1 } },
	BabyShake = { { 0, "BabyShake", 1 } },
}

-- Cue của đội Combat: nhóm chống kêu đôi (với Remote tới sau) -> tiếng. Cue luôn phát NGAY (phản hồi dưới 0,1 giây)
local COMBAT_CUES: { [string]: { group: string, name: string? } } = {
	HitBreath = { group = "hit" }, HitSkill = { group = "hit" }, HitStrong = { group = "hit" },
	MobPurify = { group = "purify" },
	PlayerHurt = { group = "hurt" }, PlayerDown = { group = "down" }, PlayerUp = { group = "up" },
	BreathEmpty = { group = "empty" }, BreathReady = { group = "ready" }, Deny = { group = "deny", name = "NoMana" },
	CastFusion = { group = "fusion", name = "FusionScene" },
	XpTick = { group = "xp" }, EvolveStart = { group = "evolveStart" }, EvolveReveal = { group = "evolve" },
	PointsAdd = { group = "ui", name = "UiPoints" }, SealMerge = { group = "ui", name = "UiMerge" },
}

local function isEggCue(kind: string): boolean
	return string.find(kind, "^Egg") ~= nil or kind == "BabyPeek" or kind == "BabyShake" or string.find(kind, "^HatchReveal_") ~= nil
end

local function combatCue(kind: string, position: Vector3?): boolean
	if kind == "BreathOn" then
		cuedBreath = true
		beginBreath({ key = "p" .. player.UserId, element = myElement() })
		return true
	elseif kind == "BreathOff" then
		cuedBreath = true
		endBreath("p" .. player.UserId)
		return true
	end
	local skill = CAST_CUES[kind]
	if skill then
		cuedAt.skill = clock
		combat()
		play(skill .. "Cast", position)
		return true
	end
	if kind == "LevelUp" then
		levelUp()
		return true
	end
	local cue = COMBAT_CUES[kind]
	if not cue then
		return false
	end
	if cue.group == "hit" and clock - heardHitAt < 0.05 then
		return true -- Remote Hits của cùng khung hình đã kêu rồi
	end
	cuedAt[cue.group] = clock
	if cue.group == "hit" then
		combat()
		hitSound(if kind == "HitBreath" then "Breath" else "Skill", kind == "HitStrong", position, if kind == "HitSkill" then 0.85 else 1)
	elseif kind == "MobPurify" then
		local mob = kindNear(position)
		if mob ~= "MocTinh" then
			play("MobPurify", position, 1, PURIFY_PITCH[mob] or 1)
		end
	elseif kind == "PlayerHurt" then
		combat()
		play("PlayerHurt", nil, 0.9)
	elseif kind == "XpTick" then
		-- Hạt kinh nghiệm bay vào liên tiếp: cao độ leo thang
		xpCombo = if clock - xpAt > 0.8 then 0 else math.min(xpCombo + 1, 8)
		xpAt = clock
		play("XpTick", nil, 1, 2 ^ (LADDER[xpCombo + 1] / 12))
	elseif kind == "PlayerDown" then
		play("PlayerDown", nil)
		Music.duck(0.3, 3)
	elseif kind == "PlayerUp" then
		play("PlayerUp", nil)
	elseif kind == "CastFusion" then
		combat()
		play("FusionScene", nil)
	else
		play(cue.name or kind)
	end
	return true
end

local function moment(kind: string, position: Vector3?)
	if combatCue(kind, position) then
		return
	end
	local stage = player:GetAttribute("Stage")
	if kind == "MountRunStep" then
		-- Bước chân theo cỡ rồng: Trưởng thành nặng, Thiếu niên nhẹ hơn
		play("MountRunStep", position)
		if stage == "Adult" then
			play("FootHeavy", position, 0.7)
		elseif stage == "Youth" then
			play("FootYouth", position, 0.55)
		end
		return
	elseif kind == "EggHold" then
		startHatchMusic()
		if not eggHold and soundOn then
			eggHold = SoundPool.hold("EggHold", position, 0.5)
			eggHoldUntil = clock + 8
		end
		return
	elseif kind == "EggBurst" then
		releaseEggHold()
		play("EggBurst", position)
		Music.duck(0.4, 2.5)
		return
	elseif string.find(kind, "^HatchReveal_") then
		releaseEggHold()
		Music.scene(nil)
		play(kind, position)
		Music.duck(0.35, 4)
		return
	end
	for _, item in MOMENTS[kind] or {} do
		play(item[2], position, item[3])
	end
	if kind == "EggShake" then
		startHatchMusic()
	end
	if kind == "AdultRoar" and position and nearCamera(position, 90) then
		Music.duck(0.3, 1.6)
	elseif kind == "MountLand" and stage == "Adult" then
		play("AdultLand", position, 0.5)
	end
end

function AudioController.cue(kind: string, where: any)
	active()
	if isEggCue(kind) then
		everEggCue = true
		eggCueAt = clock
	elseif MOMENTS[kind] or kind == "MountRunStep" then
		cuedMount = true
	end
	moment(kind, if typeof(where) == "CFrame" then where.Position elseif typeof(where) == "Vector3" then where else nil)
end

local function watchPlayer(who: Player)
	local level = who:GetAttribute("Level")
	who:GetAttributeChangedSignal("Level"):Connect(function()
		local now = who:GetAttribute("Level")
		-- Lên bậc mới đã có khúc hiệu riêng (Evolved); đã có Remote LevelUp thì không đoán theo attribute (kêu đôi)
		if not heardLevelUp and who == player and type(now) == "number" and type(level) == "number" and now > level and now ~= 10 and now ~= 25 then
			levelUp()
		end
		level = now
	end)
	-- Ngất và tỉnh: DownUntil có giờ thì ngất, nil thì tỉnh
	local down = who:GetAttribute("DownUntil") ~= nil
	who:GetAttributeChangedSignal("DownUntil"):Connect(function()
		local now = who:GetAttribute("DownUntil") ~= nil
		if now == down then
			return
		end
		down = now
		local mine = who == player
		if mine and fromCue(if now then "down" else "up", 1) then
			return
		end
		local at = if mine then nil else placeOf(who.UserId)
		if mine or at then
			play(if now then "PlayerDown" else "PlayerUp", at, if mine then 1 else 0.6)
			if mine and now then
				Music.duck(0.3, 3)
			end
		end
	end)
	if who == player then
		-- Chiêu hồi xong thì kêu "sẵn sàng" (chỉ khi có hồi chiêu thật đang chạy)
		for _, slot in { "Skill1ReadyAt", "Skill2ReadyAt", "FusionReadyAt" } do
			who:GetAttributeChangedSignal(slot):Connect(function()
				local value = who:GetAttribute(slot)
				readyAt[slot] = if type(value) == "number" and value > serverNow() + 0.4 then value else nil
			end)
		end
	end
	who:GetAttributeChangedSignal("Mounted"):Connect(function()
		active()
		local root = rootOf(who)
		if cuedMount or not root then
			return
		end
		local isMounted, adult = who:GetAttribute("Mounted") == true, who:GetAttribute("Stage") == "Adult"
		if not isMounted then
			moment("Dismount", root.Position)
		elseif adult then
			later(1.38, "MountLeap", root.Position)
			later(2.04, "AdultLand", root.Position, 0.7)
			later(2.15, "AdultRoar", root.Position + Vector3.new(0, 8, 0))
		else
			later(0.7, "MountLeap", root.Position)
			later(1.06, "YouthCall", root.Position, 0.8)
		end
	end)
end

---------------------------------------------------------------- vùng, bay, tiếng nền
local function stepZone(at: Vector3)
	local far = math.sqrt(at.X * at.X + at.Z * at.Z)
	local inside = -100
	if layout and at.Z < -200 then
		local ok, depth = pcall(layout.insideCave, at.X, at.Y, at.Z)
		inside = if ok and type(depth) == "number" then depth else -100
	end
	-- Vùng chiến đấu do server báo (Area) thắng cách đoán theo vị trí: sân Mộc Tinh và rừng tre có nhạc riêng
	local area = player:GetAttribute("Area")
	-- Có độ trễ hai chiều để đứng ở ranh giới nhạc không đổi qua đổi lại
	if area == "SanMocTinh" then
		zone = "Boss"
	elseif type(area) == "string" then
		zone = "Bamboo"
	elseif inside > (if zone == "Cave" then -14 else 0) then
		zone = "Cave"
	elseif far < (if zone == "Plaza" then 160 else 125) and not (flying and at.Y > 45) then
		zone = "Plaza"
	else
		zone = "Bay"
	end
	Music.setZone(zone)
	SoundPool.setSpace(if zone == "Cave" then "Cave" elseif area == "RungSau" then "Deep" elseif zone == "Bamboo" then "Forest" elseif zone == "Boss" then "Yard" else "Open")
end

local function readRide(root: BasePart?)
	local wasFlying = flying
	flying, speed, turning = false, 0, 0
	if ride then
		local ok, info = pcall(ride.info)
		if ok and type(info) == "table" then
			local now: any = info
			flying, speed, turning = now.flying == true, now.velocity.Magnitude, math.abs(now.yawRate)
		end
	elseif root and player:GetAttribute("Mounted") == true then
		speed = root.AssemblyLinearVelocity.Magnitude
		flying = root.Position.Y > 12
	end
	if speed < 1 and root and player:GetAttribute("Mounted") ~= true then
		speed = root.AssemblyLinearVelocity.Magnitude -- đi bộ cũng tính để chọn lớp nhạc
	end
	if wasFlying and not flying and clock - landedFrom > 1.2 then
		if not cuedMount and root and player:GetAttribute("Stage") == "Adult" and player:GetAttribute("Mounted") == true then
			play("MountLand", root.Position)
		end
	end
	if flying then
		landedFrom = if wasFlying then landedFrom else clock
	end
	if speed > 1 or flying or player:GetAttribute("Mounted") == true then
		active()
	end
end

local function ambience(at: Vector3, root: BasePart?)
	local stage = player:GetAttribute("Stage") :: string?
	local isMounted = player:GetAttribute("Mounted") == true
	-- Sóng biển nhỏ dần theo độ cao, tắt hẳn trong động
	local wantSea = if zone == "Cave" then 0 else math.clamp(1 - (at.Y + 4) / 170, 0.1, 1) * (if zone == "Plaza" then 0.6 elseif zone == "Bamboo" or zone == "Boss" then 0.25 else 1)
	-- Gió bay hai tầng: nhẹ từ lúc bay chậm, ù dày khi nhanh; lên cao thì gió lộng hơn dù bay chậm
	local wantLo = if flying then math.clamp((speed - 8) / 24 + math.clamp((at.Y - 40) / 260, 0, 0.35), 0.12, 1) else 0
	local wantHi = if flying then math.clamp((speed - 26) / 26, 0, 1) else 0
	seaLevel += (wantSea - seaLevel) * 0.12
	windLevel += (wantLo - windLevel) * 0.2
	hiLevel += (wantHi - hiLevel) * 0.2
	caveLevel += ((if zone == "Cave" then 1 else 0) - caveLevel) * 0.1
	if soundOn and not sea then
		sea = SoundPool.hold("SeaLoop", nil, 2)
	end
	if soundOn and not windLo and wantLo > 0 then
		windLo = SoundPool.hold("FlightWindLo", nil, 0.6)
	end
	if soundOn and not windHi and wantHi > 0 then
		windHi = SoundPool.hold("FlightWindHi", nil, 0.8)
	end
	if soundOn and not cave and zone == "Cave" then
		cave = SoundPool.hold("CaveAir", nil, 2.5)
	end
	if sea then
		SoundPool.setLevel(sea, seaLevel)
	end
	local area = player:GetAttribute("Area")
	local wantArea = if type(area) == "string" and SoundBook.entries["Area" .. area] then "Area" .. area else nil
	if areaLoop and areaName ~= wantArea then
		SoundPool.release(areaLoop, 2.5)
		areaLoop = nil
	end
	if soundOn and wantArea and not areaLoop then
		areaLoop, areaName = SoundPool.hold(wantArea, nil, 2.5), wantArea
	end
	-- Gió giật nhẹ, hai tầng lệch nhau, để không nghe ra một dải đều
	local gustLo, gustHi = 1 + 0.35 * math.noise(clock * 0.5, 1.3), 1 + 0.45 * math.noise(clock * 0.7, 7.9)
	if windLo then
		SoundPool.setLevel(windLo, windLevel * gustLo)
		SoundPool.setPitch(windLo, 0.9 + 0.2 * windLevel)
		if windLevel < 0.02 and wantLo == 0 then
			SoundPool.release(windLo, 0.1)
			windLo = nil
		end
	end
	if windHi then
		SoundPool.setLevel(windHi, hiLevel * gustHi)
		SoundPool.setPitch(windHi, 0.94 + 0.12 * hiLevel) -- đổi ít thôi: cao độ lên nhiều thì gió thành tiếng rít
		if hiLevel < 0.02 and wantHi == 0 then
			SoundPool.release(windHi, 0.1)
			windHi = nil
		end
	end
	-- Ngoặt gấp khi đang nhanh: một tiếng vút
	if flying and speed > 18 and turning > 1.3 and clock > swooshAt then
		swooshAt = clock + random:NextNumber(1.1, 1.8)
		play("FlightSwoosh", nil, math.clamp(speed / 45, 0.4, 1))
	end
	if cave then
		SoundPool.setLevel(cave, caveLevel)
		if caveLevel < 0.02 and zone ~= "Cave" then
			SoundPool.release(cave, 0.1)
			cave = nil
		end
	end
	if zone == "Cave" and clock > dripAt then
		dripAt = clock + random:NextNumber(1.6, 5)
		play("CaveDrip", at + Vector3.new(random:NextNumber(-30, 30), random:NextNumber(4, 20), random:NextNumber(-30, 30)))
	elseif zone == "Plaza" and clock > bellAt then
		bellAt = clock + random:NextNumber(8, 20)
		play("LanternBell", at + Vector3.new(random:NextNumber(-34, 34), 12, random:NextNumber(-34, 34)))
	end
	-- Chim ở ngoài trời, gần mặt đất
	if zone ~= "Cave" and not flying and at.Y < 60 and clock > birdAt then
		birdAt = clock + random:NextNumber(7, 18)
		play(if area == "RungSau" and random:NextNumber() < 0.6 then "OwlCall" else "BirdCall", at + Vector3.new(random:NextNumber(-45, 45), random:NextNumber(6, 18), random:NextNumber(-45, 45)))
	end
	if root and clock > callAt then
		callAt = clock + random:NextNumber(26, 55)
		if player:GetAttribute("Element") ~= nil and not flying and stage ~= "Adult" then
			play(if stage == "Youth" then "YouthCall" else "BabyChirp", root.Position + root.CFrame.RightVector * 4, 0.55)
		end
	end
	-- Rồng lớn thở nặng khi đứng chờ
	if root and stage == "Adult" and isMounted and speed < 3 and not flying and clock > breatheAt then
		breatheAt = clock + random:NextNumber(9, 16)
		play("AdultBreathe", root.Position + Vector3.new(0, 4, 0))
	end
	-- Bước chân theo cỡ rồng khi cưỡi dưới đất. Chưa có cue MountRunStep thì tự đoán theo quãng đường
	if root and not cuedMount and not flying and speed > 5 and isMounted then
		stride += speed * 0.1
		local limit = if stage == "Adult" then 8 else 5
		if stride > limit then
			stride = 0
			play(if stage == "Adult" then "FootHeavy" else "FootYouth", root.Position - Vector3.new(0, if stage == "Adult" then 6 else 3, 0))
		end
	end
	-- Nhạc "Cưỡi mây" vào sau nửa giây bay nhanh, ra sau 2,5 giây bay chậm
	if flying and speed > 26 then
		fastTime += 0.1
		slowTime = 0
	else
		slowTime += 0.1
		fastTime = 0
	end
	if not isFast and fastTime > 0.5 or isFast and slowTime > 2.5 then
		isFast = not isFast
		Music.setFlight(isFast)
	end
	Music.setSituation(isMounted, speed, flying)
	Music.setIdle(clock - lastActive)
end

local function settingsSignature(): string
	local mute = setting("muteUnfocused", true) ~= true
	return `{tonumber(setting("volMaster", 1)) or 1}|{tonumber(setting("volMusic", 1)) or 1}|{tonumber(setting("volSfx", 1)) or 1}|{tonumber(setting("volDragon", 1)) or 1}|{tonumber(setting("volUi", 1)) or 1}|{tostring(focused or mute)}`
end

-- Âm lượng 5 nhóm: Tổng x (Nhạc, Tiếng động, Tiếng rồng, Giao diện). Rời cửa sổ thì im, trừ khi người chơi tắt muteUnfocused
local function setGroups()
	local master = math.clamp(tonumber(setting("volMaster", 1)) or 1, 0, 1)
	local volumes: { [string]: number } = {
		Music = math.clamp(tonumber(setting("volMusic", 1)) or 1, 0, 1),
		Sfx = math.clamp(tonumber(setting("volSfx", 1)) or 1, 0, 1),
		Ambient = math.clamp(tonumber(setting("volSfx", 1)) or 1, 0, 1),
		Dragon = math.clamp(tonumber(setting("volDragon", 1)) or 1, 0, 1),
		Ui = math.clamp(tonumber(setting("volUi", 1)) or 1, 0, 1),
	}
	local audible = focused or setting("muteUnfocused", true) ~= true
	local on = if soundOn and audible then 1 else 0
	for name, value in volumes do
		if name ~= "Music" and SoundPool.groups[name] then
			SoundPool.groups[name].Volume = master * value * on
		end
	end
	Music.setGain(master * (volumes.Music :: number))
	Music.setFocus(audible)
	lastVolumes = settingsSignature()
end

---------------------------------------------------------------- nhịp 0,1 giây của chiến đấu
-- Tìm Mộc Tinh đang sống (quét thưa, 0,5 giây một lần)
local function findBoss()
	local folder = mobsFolder()
	if lastBoss and lastBoss.Parent == nil then
		lastBoss = nil
	end
	if not folder or clock < bossScanAt then
		return
	end
	bossScanAt = clock + 0.5
	lastBoss = nil
	for _, mob in folder:GetChildren() do
		if mob:GetAttribute("Kind") == "MocTinh" then
			lastBoss = mob
			return
		end
	end
end

local function stepCombat(at: Vector3)
	-- Âm lượng và thiết lập: đổi là nghe ngay
	if settingsSignature() ~= lastVolumes then
		setGroups()
	end
	local hp, hpMax = player:GetAttribute("Hp"), player:GetAttribute("HpMax")
	local down = player:GetAttribute("DownUntil") ~= nil
	-- Máu thấp: nhịp tim rất khẽ, nhanh dần khi máu cạn
	if type(hp) == "number" and type(hpMax) == "number" and hpMax > 0 and not down then
		local ratio = hp / hpMax
		if ratio < 0.3 and ratio > 0 and clock >= beatAt then
			beatAt = clock + 0.55 + 0.5 * (ratio / 0.3)
			play("Heartbeat", nil, 0.6 + 0.4 * (1 - ratio / 0.3))
		end
	end
	-- Chiêu hồi xong: tiếng sẵn sàng (cao dần theo ô)
	for slot, due in readyAt do
		if serverNow() >= due then
			readyAt[slot] = nil
			play("SkillReady", nil, 1, if slot == "Skill1ReadyAt" then 1 elseif slot == "Skill2ReadyAt" then 1.12 else 1.26)
		end
	end
	-- Mộc Tinh: bước chân khi đi, nhạc giai đoạn 2 khi còn nửa máu
	findBoss()
	local boss = lastBoss
	if boss then
		local bossAt = positionOfMob(boss.Name)
		local bhp, bmax = boss:GetAttribute("Hp"), boss:GetAttribute("HpMax")
		if type(bhp) == "number" and type(bmax) == "number" and bmax > 0 then
			Music.setBossPhase(if bhp / bmax <= 0.5 then 2 else 1)
		end
		if bossAt and boss:GetAttribute("State") == "Walk" and clock >= bossStepAt and nearCamera(bossAt, 300) then
			bossStepAt = clock + 0.85
			play("BossStep", bossAt)
		end
		local state = boss:GetAttribute("State")
		if state == "Stagger" and bossAt and clock - (cuedAt.bossStun or -100) > 4 then
			cuedAt.bossStun = clock
			play("BossStun", bossAt)
		end
	end
end

---------------------------------------------------------------- API
local function optional(parent: Instance?, name: string): any
	local item = parent and parent:FindFirstChild(name)
	if item and item:IsA("ModuleScript") then
		local ok, result = pcall(require, item)
		return if ok then result else nil
	end
	return nil
end

local started = false
local function preloadStep()
	local element, area = player:GetAttribute("Element"), player:GetAttribute("Area")
	local paired = player:GetAttribute("CompanionSpecies") ~= nil
	local key = `{element}|{area}|{paired}`
	if key == loadedFor then
		return
	end
	loadedFor = key
	preloadFor({
		Ui = true,
		Egg = element == nil,
		Roar = true, Wind = element ~= nil, Hit = element ~= nil, Breath = element ~= nil, Skill = element ~= nil, Moment = element ~= nil, ["Bước chân"] = element ~= nil,
		["Hợp Hơi"] = paired,
		Mob = area ~= nil, Boss = area == "SanMocTinh",
	}, element :: string?)
end

function AudioController.init()
	if started then
		return
	end
	started = true
	SoundPool.init()
	Music.init()
	local client = script.Parent and script.Parent.Parent
	dragons = optional(client, "DragonController")
	ride = optional(client, "RideController")
	local shared = ReplicatedStorage:FindFirstChild("DBB")
	layout = optional(shared, "WorldLayout")
	local balance = optional(shared and shared:FindFirstChild("Balance"), "Skills")
	skills = balance and balance.skills
	settings = optional(client, "Settings")
	mobView = optional(client and client:FindFirstChild("Combat"), "MobView")
	-- Mỗi Remote đợi riêng tối đa 30 giây (đội khác thêm dần); không có thì thôi, không báo lỗi
	task.spawn(function()
		local folder = ReplicatedStorage:WaitForChild("DBBRemotes", 20)
		for name, handler in HANDLERS do
			task.spawn(function()
				local remote = folder and folder:WaitForChild(name, 30)
				if remote and (remote:IsA("RemoteEvent") or remote:IsA("UnreliableRemoteEvent")) then -- Hits là loại không tin cậy
					(remote :: RemoteEvent).OnClientEvent:Connect(function(payload: any)
						if type(payload) == "table" then
							handler(payload)
						end
					end)
				end
			end)
		end
	end)
	for _, who in Players:GetPlayers() do
		watchPlayer(who)
	end
	Players.PlayerAdded:Connect(watchPlayer)
	-- Rời cửa sổ game thì im, quay lại thì kêu tiếp. Chạm phím hay màn hình thì không còn là treo máy
	pcall(function()
		UserInputService.WindowFocusReleased:Connect(function()
			focused = false
			setGroups()
		end)
		UserInputService.WindowFocused:Connect(function()
			focused = true
			setGroups()
		end)
		UserInputService.InputBegan:Connect(active)
	end)
	setGroups()
	local names = { "UiClick", "MusicPlazaNen", "MusicPlazaGiaiDieu", "MusicPlazaTrong", "MusicBayNen", "MusicBayGiaiDieu", "MusicBayTrong" }
	task.spawn(SoundPool.preload, names)
end

function AudioController.step(dt: number)
	clock += dt
	SoundPool.step(dt)
	for i = #queue, 1, -1 do
		local item = queue[i]
		if clock >= item.at then
			table.remove(queue, i)
			-- Tiếng xếp hàng theo cách cũ của trứng: bỏ nếu cutscene mới đã tự gọi cue
			local stale = item.legacyEgg ~= nil and (everEggCue or eggCueAt >= item.legacyEgg)
			if item.name == "_EndHatchMusic" then
				if not stale then
					Music.scene(nil)
				end
			elseif not stale and not (item.mob and interrupted(item.mob)) and not (item.evolve and fromCue("evolve", 5)) then
				play(item.name, item.position, item.volume, item.speed)
			end
		end
	end
	if eggHold and clock > eggHoldUntil then
		releaseEggHold()
	end
	stepBreaths()
	slowTimer += dt
	if slowTimer >= 0.1 then
		slowTimer = 0
		local root, camera = rootOf(player), Workspace.CurrentCamera
		local at = if root then root.Position elseif camera then camera.CFrame.Position else Vector3.zero
		readRide(root)
		stepZone(at)
		ambience(at, root)
		stepCombat(at)
		preloadStep()
	end
	Music.step(dt)
end

function AudioController.ui(name: string)
	active()
	play("Ui" .. name)
end

function AudioController.play(name: string, position: Vector3?)
	play(name, position)
end

function AudioController.setMusic(on: boolean)
	Music.setOn(on)
end

function AudioController.setSound(on: boolean)
	soundOn = on
	SoundPool.setMuted(not on)
	setGroups()
end

-- Bảng admin "Âm A/B" (A mới, B cũ): đổi một nhóm rồi nghe thử ngay một tiếng của nhóm đó
AudioController.abGroups = Recipes.GROUPS
AudioController.abGet = Recipes.choice

function AudioController.abSet(group: string, pick: "A" | "B")
	Recipes.choose(group, pick)
	-- Tiếng nền đang chạy thì tắt, nhịp sau tự mở lại theo bản vừa chọn
	local old: { any } = {}
	if group == "Wind" then
		old = { windLo or false, windHi or false }
		windLo, windHi = nil, nil
	elseif group == "Rừng, nền" then
		old = { sea or false, cave or false, areaLoop or false }
		sea, cave, areaLoop = nil, nil, nil
	end
	for _, voice in old do
		if voice then
			SoundPool.release(voice, 0.3)
		end
	end
	local sample = Recipes.SAMPLE[group]
	local names = {}
	for _, name in Recipes.names do
		if Recipes.book[name].group == group then
			local entry = SoundBook.entries[name]
			if pick == "B" and entry and entry.variants > 1 then
				for i = 1, entry.variants do
					table.insert(names, name .. i) -- gói cũ đặt tên từng biến thể
				end
			else
				table.insert(names, name)
			end
		end
	end
	task.spawn(function()
		SoundPool.preload(names)
		if not SoundBook.entries[sample].loop then
			play(sample)
		elseif soundOn then
			local voice = SoundPool.hold(sample, nil, 0.2)
			if voice then
				task.delay(3.5, SoundPool.release, voice, 0.6)
			end
		end
	end)
end

-- Cho bài kiểm tra
function AudioController.state(): (string, boolean, number, number)
	return zone, isFast, windLevel, seaLevel
end

return AudioController
