--!strict
-- SealService: đeo, gỡ, ghép, đổi Ấn và chỉ số của Ấn. Mỗi rồng một Ấn, mỗi Ấn một rồng. Mọi lệnh kiểm đủ rồi mới đổi, nên lỗi không mất Ấn.
local Load = (require :: any)(if script then (script :: any).Parent.Load else "./Load")
local Config = Load.shared("Config")

local SealService = {}
SealService.__index = SealService

local ITEMS = Config.Items
local BIND_SECONDS = 1 -- Ấn Rễ Thiêng bậc Vàng: chiêu 1 trói mục tiêu 1 giây (boss chỉ bị chậm)

type State = { ctx: any, applied: { [number]: string } } -- applied: Ấn đang tính vào chỉ số, để biết khi nào phải tính lại
export type SealService = typeof(setmetatable({} :: State, SealService))

local function sealOf(profile: any, dragon: any): any
	if dragon and dragon.sealId then
		for _, seal in profile.seals do
			if seal.id == dragon.sealId then
				return seal
			end
		end
	end
	return nil
end

local function wearer(profile: any, sealId: string): any
	for _, dragon in profile.dragons do
		if dragon.sealId == sealId then
			return dragon
		end
	end
	return nil
end

function SealService.new(ctx: any): SealService
	local self = setmetatable({ ctx = ctx, applied = {} } :: State, SealService)
	ctx.onCast(function(userId, slot, targets)
		local session = ctx.session(userId)
		local seal = session and sealOf(session.profile, session.main)
		if slot == 1 and seal and seal.kind == "RenThieng" and seal.tier == 3 then
			for _, id in targets do
				if ctx.mobs.get(id) then
					ctx.mobs.freeze(id, BIND_SECONDS)
				end
			end
		end
	end)
	return self
end

-- Đổi rồng chính, đổi Ấn: tính lại phần cộng (StatRules pha loãng)
function SealService.Apply(self: SealService, userId: number)
	local session = self.ctx.session(userId)
	if not session or not session.main then
		return
	end
	local seal = sealOf(session.profile, session.main)
	local key = if seal then seal.id else ""
	if self.applied[userId] == key then
		return
	end
	self.applied[userId] = key
	local bonus = { hp = 0, atk = 0, skill = 0, mana = 0 }
	local info = seal and ITEMS.seals[seal.kind]
	if info then
		local pct = info.pct[seal.tier]
		for _, stat in if info.stat == "both" then { "atk", "skill" } else { info.stat } do
			(bonus :: any)[stat] = pct
		end
	end
	session.bonus = bonus
	self.ctx.refresh(userId)
end

local function done(self: SealService, userId: number)
	self:Apply(userId)
	self.ctx.sync(userId)
	self.ctx.save(userId)
end

function SealService.Equip(self: SealService, userId: number, dragonId: string, sealId: string?)
	local session = self.ctx.session(userId)
	if not session then
		return
	end
	local profile = session.profile
	local dragon, seal = nil, nil
	for _, d in profile.dragons do
		dragon = if d.id == dragonId then d else dragon
	end
	for _, s in profile.seals do
		seal = if s.id == sealId then s else seal
	end
	if not dragon or (sealId and not seal) then
		return
	end
	if sealId then
		local old = wearer(profile, sealId)
		if old then
			old.sealId = nil
		end
	end
	dragon.sealId = sealId
	done(self, userId)
end

-- Ghép 3 Ấn cùng loại cùng bậc. Lấy Ấn đang rảnh trước; Ấn đang đeo bị ghép thì rồng đó đeo luôn Ấn mới.
function SealService.Merge(self: SealService, userId: number, kind: string, tier: number)
	local session = self.ctx.session(userId)
	if not session or not ITEMS.seals[kind] or tier % 1 ~= 0 or tier < 1 or tier >= ITEMS.sealTiers then
		return
	end
	local profile = session.profile
	local picked, worn = {}, {}
	for _, seal in profile.seals do
		if seal.kind == kind and seal.tier == tier then
			table.insert(if wearer(profile, seal.id) then worn else picked, seal)
		end
	end
	table.move(worn, 1, #worn, #picked + 1, picked)
	if #picked < ITEMS.mergeCount then
		return self.ctx.notice(userId, "SealNeedThree")
	end
	local new = { id = "s" .. profile.nextId, kind = kind, tier = tier + 1 }
	profile.nextId += 1
	local dressed = false
	for i = 1, ITEMS.mergeCount do
		local owner = wearer(profile, picked[i].id)
		if owner then
			owner.sealId = if dressed then nil else new.id
			dressed = true
		end
		table.remove(profile.seals, table.find(profile.seals, picked[i]) :: number)
	end
	table.insert(profile.seals, new)
	done(self, userId)
end

-- Đủ 60 Mảnh của một boss thì đổi lấy Ấn Vàng của boss đó
function SealService.Exchange(self: SealService, userId: number, kind: string)
	local session, info, cost = self.ctx.session(userId), ITEMS.seals[kind], Config.Boss.rewards.shardsToExchange
	if not session or not info then
		return
	end
	local profile = session.profile
	local have = profile.bossShards[info.boss] or 0
	if have < cost then
		return self.ctx.notice(userId, "ShardsNotEnough")
	end
	profile.bossShards[info.boss] = have - cost
	table.insert(profile.seals, { id = "s" .. profile.nextId, kind = kind, tier = ITEMS.sealTiers })
	profile.nextId += 1
	done(self, userId)
end

function SealService.Leave(self: SealService, userId: number)
	self.applied[userId] = nil
end

return SealService
