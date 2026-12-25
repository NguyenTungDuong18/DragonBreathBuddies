--!strict
-- EffectsController: phát hơi thở, chiêu, Hợp Hơi và vệt báo đòn cho mọi rồng trong tầm nhìn.
-- Của mình luôn đầy đủ; của người khác tối đa 8 hiệu ứng đầy đủ, còn lại bản nhẹ, theo Settings "othersFx".
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.DBB.Config)
local Bursts = require(script.Parent.Bursts)
local DragonController = require(script.Parent.DragonController)
local Net = require(script.Parent.Combat.Net)
local OptionalModules = require(script.Parent.OptionalModules)
local Palette = require(script.Parent.Palette)
local Placeholders = require(script.Parent.Placeholders)
local Settings = require(script.Parent.Settings)

local EffectsController = {}

type Playing = { handle: any, stopped: boolean, seen: number, mine: boolean }
local playing: { [string]: Playing } = {}
local boostUntil: { [string]: number } = {} -- Hợp Hơi cùng hệ (Cộng Hưởng): hơi thở to hơn tới lúc này
local BOOST = { scale = 1.7, delay = 1.6, seconds = 6 }
local BREATH_SIZE = { Baby = 0.7, Youth = 1, Adult = 1.5 } :: { [string]: number } -- đầu rồng to thì luồng hơi to theo
local heavy: { number } = {} -- hạn dùng của các hiệu ứng đầy đủ của người khác (chiêu, Hợp Hơi)
local mods: { breath: any, skills: any, fusion: any, telegraph: any } = { breath = nil, skills = nil, fusion = nil, telegraph = nil }

local MAX_FULL_OTHERS = 8
local HEARTBEAT = 1.5 -- hơi thở của người khác im quá chừng này thì coi như đã dừng
local SKILL_BUDGET_TIME = 3

local function localElement(): string?
	local element = Players.LocalPlayer:GetAttribute("Element")
	return if type(element) == "string" then element else nil
end

-- Có chạy ở thread riêng vì module hiệu ứng có thể phải dựng mesh lần đầu
function EffectsController.load(root: Instance)
	local vfx = root:FindFirstChild("Vfx")
	mods.breath = OptionalModules.load(vfx, "Breath", "start")
	mods.skills = OptionalModules.load(vfx, "Skills", "play")
	mods.fusion = OptionalModules.load(vfx, "FusionScene", "play")
	mods.telegraph = OptionalModules.load(vfx, "Telegraph", "show")
	-- Người mới chọn hệ sau khi vào: dựng trước mesh chiêu ngay lúc biết hệ, để lần bấm đầu không khựng
	local function preload()
		local element = localElement()
		if mods.skills and type(mods.skills.preload) == "function" and element then
			pcall(mods.skills.preload, element, Settings.quality())
		end
	end
	-- Rồng phụ cho màn Hợp Hơi: dựng trước mỗi khi đổi, để lần tung đầu có ngay
	local function preloadCompanion()
		local companion = Net.elementOfSpecies(Players.LocalPlayer:GetAttribute("CompanionSpecies") :: string?)
		if mods.fusion and type(mods.fusion.preload) == "function" and companion then
			pcall(mods.fusion.preload, Players.LocalPlayer, companion, Settings.quality())
		end
	end
	Players.LocalPlayer:GetAttributeChangedSignal("Element"):Connect(preload)
	Players.LocalPlayer:GetAttributeChangedSignal("CompanionSpecies"):Connect(preloadCompanion)
	Players.LocalPlayer:GetAttributeChangedSignal("CompanionStage"):Connect(preloadCompanion)
	preload()
	preloadCompanion()
	local common = vfx and vfx:FindFirstChild("Common")
	if common and (mods.breath or mods.skills) then
		local ok, err = pcall(function()
			(require :: any)(common).preload(Settings.quality())
		end)
		if not ok then
			warn("[DBB] Không dựng trước được hiệu ứng: " .. tostring(err))
		end
	end
end

-- Chế độ hiệu ứng của người khác: "Full" | "Reduced" | "Off"
local function othersMode(): string
	local mode = Net.setting("othersFx", "Full")
	if mode == "Full" and Net.potato() then
		return "Reduced"
	end
	return if type(mode) == "string" then mode else "Full"
end

local function isNear(position: Vector3): boolean
	local camera = Workspace.CurrentCamera
	return camera ~= nil and (camera.CFrame.Position - position).Magnitude <= Config.Client.EffectDistance
end

local function stopHandle(handle: any)
	local ok, err = pcall(handle.Stop, handle)
	if not ok then
		warn("[DBB] Lỗi khi tắt hiệu ứng: " .. tostring(err))
	end
end

local function fullCount(now: number): number
	local n = 0
	for _, entry in playing do
		if not entry.mine then
			n += 1
		end
	end
	for i = #heavy, 1, -1 do
		if heavy[i] <= now then
			table.remove(heavy, i)
		end
	end
	return n + #heavy
end

-- Của mình luôn đầy đủ. Của người khác: (có dựng không, bản đầy đủ không)
local function budget(mine: boolean, position: Vector3?): (boolean, boolean)
	if mine then
		return true, true
	end
	local mode = othersMode()
	if mode == "Off" or (position and not isNear(position)) then
		return false, false
	end
	return true, mode == "Full" and fullCount(os.clock()) < MAX_FULL_OTHERS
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

-- getPoint: điểm thế giới rồng đang phun tới (đã cập nhật mỗi khung). Gọi lại khi đang phun thì chỉ làm mới nhịp.
function EffectsController.startBreath(key: string, element: string, getPoint: () -> Vector3)
	local existing = playing[key]
	if existing then
		existing.seen = os.clock()
		return
	end
	local mine = key == Net.myKey()
	local first = DragonController.getMouth(key)
	local build, full = budget(mine, if first then first.Position else nil)
	if not first or not build then
		return
	end
	local lastMouth = first
	local function getMouth(): CFrame
		lastMouth = DragonController.getMouth(key) or lastMouth
		return lastMouth
	end
	local function getTarget(): Vector3
		-- reach giữ điểm ngắm trong tầm xoay của cổ rồng, hơi thở không bao giờ bắn ngược ra sau
		return DragonController.reach(key, getPoint())
	end
	local entry: Playing = { handle = nil, stopped = false, seen = os.clock(), mine = mine }
	playing[key] = entry
	DragonController.setBreathTarget(key, getTarget)
	local quality = if full then Settings.quality() else "Light"
	local reduced = Net.reduced() or not full
	task.spawn(function()
		local handle: any = nil
		if mods.breath then
			local ok, result = pcall(mods.breath.start, element, getMouth, getTarget, quality, reduced, function(): number
				return BREATH_SIZE[DragonController.lookOf(key)] * (if (boostUntil[key] or 0) > os.clock() then BOOST.scale else 1)
			end)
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

-- Gói BreathAims của người khác tới: còn đang phun
function EffectsController.touchBreath(key: string)
	local entry = playing[key]
	if entry then
		entry.seen = os.clock()
	end
end

function EffectsController.isBreathing(key: string): boolean
	return playing[key] ~= nil
end

export type SkillCtx = {
	key: string,
	skill: string,
	element: string,
	origin: Vector3,
	aim: Vector3, -- điểm ngắm
	getTargets: (() -> { Vector3 })?,
	seed: number,
}

-- Phát chiêu. Trả về handle có :Stop() (nil nếu không phát), dùng để tắt êm khi server từ chối.
function EffectsController.playSkill(ctx: SkillCtx): { Stop: (any) -> () }?
	local mine = ctx.key == Net.myKey()
	local build, full = budget(mine, ctx.origin)
	if not build then
		return nil
	end
	if not mine then
		table.insert(heavy, os.clock() + SKILL_BUDGET_TIME)
		DragonController.cheer(ctx.key, 0.6)
	end
	local key = ctx.key
	local mouthCf = CFrame.new(ctx.origin)
	local function getMouth(): CFrame
		mouthCf = DragonController.getMouth(key) or mouthCf
		return mouthCf
	end
	if mods.skills then
		local ok, result = pcall(mods.skills.play, ctx.skill, {
			origin = ctx.origin,
			aim = ctx.aim,
			getMouth = getMouth,
			getTargets = ctx.getTargets,
			element = ctx.element,
			quality = if full then Settings.quality() else "Light",
			reduced = Net.reduced() or not full,
			mine = mine,
			seed = ctx.seed,
		})
		if ok then
			return result
		end
		warn("[DBB] Chiêu " .. ctx.skill .. " bị lỗi, dùng bản tạm: " .. tostring(result))
	end
	-- Bản tạm: vòng lan và tia sáng tại điểm ngắm
	local color = Palette.of(ctx.element).mid
	Bursts.ring(ctx.aim - Vector3.new(0, 2, 0), color, 8, 0.5)
	Bursts.sparkle(ctx.aim, color, 14, 22)
	return nil
end

export type FusionCtx = { key: string, pair: string, element: string, companion: string, origin: Vector3, aim: Vector3, at: number, duet: boolean, partner: string?, getTargets: (() -> { Vector3 })? }

function EffectsController.playFusion(ctx: FusionCtx): { Stop: (any) -> () }?
	local mine = ctx.key == Net.myKey()
	local build, full = budget(mine, ctx.origin)
	if not build or not mods.fusion then
		return nil
	end
	if not mine then
		table.insert(heavy, os.clock() + 4)
	end
	local key = ctx.key
	if ctx.pair == "Resonance" then
		boostUntil[key] = os.clock() + BOOST.delay + BOOST.seconds
	end
	local last = CFrame.new(ctx.origin)
	local ok, result = pcall(mods.fusion.play, {
		pair = ctx.pair,
		mainKey = key,
		getMain = function(): CFrame
			last = DragonController.getMouth(key) or last
			return last
		end,
		main = ctx.element,
		companion = ctx.companion,
		aim = ctx.aim,
		at = ctx.at,
		duet = ctx.duet,
		getTargets = ctx.getTargets,
		getPose = function(): CFrame?
			return DragonController.standPose(key)
		end,
		hideMain = function(hidden: boolean)
			DragonController.setHidden(key, hidden)
		end,
		moveMain = function(offset: CFrame?)
			DragonController.setStage(key, offset)
		end,
		getPartner = if ctx.partner then function(): Vector3? -- rồng của bạn cùng Hợp Hơi, để nối dải sáng
			local mouth = DragonController.getMouth(ctx.partner :: string)
			return if mouth then mouth.Position else nil
		end else nil,
		quality = if full then Settings.quality() else "Light",
		reduced = Net.reduced() or not full,
	})
	if ok then
		return result
	end
	warn("[DBB] Hợp Hơi bị lỗi: " .. tostring(result))
	return nil
end

-- Vệt đỏ báo đòn của quái, đúng từ act.at tới act.hitAt
function EffectsController.telegraph(act: Net.MobAct)
	if not mods.telegraph or act.range <= 0 and act.radius <= 0 or not isNear(act.origin) then
		return
	end
	local ok, err = pcall(mods.telegraph.show, act, { strong = Net.setting("strongTelegraph", false) == true, reduced = Net.reduced(), safe = Net.setting("colorBlind", false) == true })
	if not ok then
		warn("[DBB] Vệt báo đòn lỗi: " .. tostring(err))
	end
end

function EffectsController.forget(key: string)
	boostUntil[key] = nil
	EffectsController.stopBreath(key)
end

function EffectsController.step()
	local clock = os.clock()
	for key, entry in playing do
		if not entry.mine and clock - entry.seen > HEARTBEAT then
			EffectsController.stopBreath(key)
		end
	end
end

return EffectsController
