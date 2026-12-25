--!strict
-- CompanionService: rồng phụ (từ cấp 8 của rồng chính) và tiến hóa lần 1 của từng con rồng.
-- Chia 50% kinh nghiệm và thuộc tính Companion* do GrowthService lo khi session.companion có giá trị.
local Load = (require :: any)(if script then (script :: any).Parent.Load else "./Load")
local Quests = Load.shared("Balance/Quests")
local Evolution = Load.shared("Balance/Evolution")

local CompanionService = {}
CompanionService.__index = CompanionService

type State = { ctx: any }
export type CompanionService = typeof(setmetatable({} :: State, CompanionService))

function CompanionService.new(ctx: any): CompanionService
	return setmetatable({ ctx = ctx } :: State, CompanionService)
end

local function find(profile: any, id: string?): any
	for _, dragon in profile.dragons do
		if dragon.id == id then
			return dragon
		end
	end
	return nil
end

function CompanionService.Set(self: CompanionService, userId: number, dragonId: string?)
	local ctx = self.ctx
	local session = ctx.session(userId)
	if not session or not session.main then
		return
	end
	local dragon = if dragonId then find(session.profile, dragonId) else nil
	if dragonId and (not dragon or dragon == session.main) then
		return
	elseif dragon and session.main.level < Quests.companion.minMainLevel then
		return ctx.notice(userId, "CompanionLevel")
	end
	session.profile.companionId = dragonId
	ctx.setCompanion(userId, dragon)
	ctx.sync(userId)
end

-- Giữ phiên chơi khớp hồ sơ: vào game, đổi rồng chính
function CompanionService.Apply(self: CompanionService, userId: number)
	local session = self.ctx.session(userId)
	if session and session.main then
		local dragon = find(session.profile, session.profile.companionId)
		if dragon == session.main then
			session.profile.companionId, dragon = nil, nil
		end
		if session.companion ~= dragon then
			self.ctx.setCompanion(userId, dragon)
		end
	end
end

-- Đếm quái cho nhiệm vụ tiến hóa. Rồng phụ chỉ đếm khi đã đủ cấp 20: nhiệm vụ riêng của nó. Trả về true nếu có đổi.
function CompanionService.CountKill(self: CompanionService, userId: number, elite: boolean): boolean
	local session = self.ctx.session(userId)
	if not session then
		return false
	end
	local changed = false
	for _, dragon in { session.main or false, session.companion or false } :: { any } do
		if dragon and dragon.stage == 1 and (dragon == session.main or dragon.level >= Evolution.LEVEL) then
			local kills, elites = dragon.kills or 0, dragon.elites or 0
			dragon.kills = math.min(kills + 1, Quests.evolve.kills)
			dragon.elites = math.min(elites + (if elite then 1 else 0), Quests.evolve.elites)
			changed = changed or dragon.kills ~= kills or dragon.elites ~= elites
		end
	end
	return changed
end

function CompanionService.Evolve(self: CompanionService, userId: number, dragonId: string)
	local ctx = self.ctx
	local session = ctx.session(userId)
	local dragon = session and find(session.profile, dragonId)
	if not dragon then
		return
	elseif not Evolution.requirements(dragon, session.profile).ok then
		return ctx.notice(userId, "EvolveNotReady")
	elseif not ctx.evolve(userId, dragon) then -- GrowthRules kiểm lại cấp; hỏng thì chưa trừ gì
		return
	end
	local items = session.profile.items
	for _, item in Quests.evolve.materials do
		items[item.id] -= item.count
	end
	ctx.sync(userId)
	ctx.save(userId)
end

return CompanionService
