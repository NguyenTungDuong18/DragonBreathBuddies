--!strict
-- QuestService: chuỗi nhiệm vụ chính, từng bước một. Bước đang làm nằm ở quests.active[id] = tiến độ, xong thì ở quests.done.
-- "kill" và "elite" được đếm khi hạ quái; các loại khác đọc thẳng từ hồ sơ mỗi giây.
local Load = (require :: any)(if script then (script :: any).Parent.Load else "./Load")
local Quests = Load.shared("Balance/Quests")
local StatRules = Load.shared("StatRules")

local QuestService = {}
QuestService.__index = QuestService

type State = { ctx: any }
export type QuestService = typeof(setmetatable({} :: State, QuestService))

function QuestService.new(ctx: any): QuestService
	return setmetatable({ ctx = ctx } :: State, QuestService)
end

function QuestService.current(profile: any): any
	for _, step in Quests.chain do
		if not profile.quests.done[step.id] then
			return step
		end
	end
	return nil
end

local function goal(step: any): number
	return step.cond.n or 1
end

-- Bước hướng dẫn cho phép làm trước tuổi: mượn Hợp Hơi, thử Còi
function QuestService.Allows(self: QuestService, userId: number, cond: string): boolean
	local session = self.ctx.session(userId)
	local step = session and QuestService.current(session.profile)
	return step ~= nil and step.cond.t == cond and (session.profile.quests.active[step.id] or 0) < goal(step)
end

local READ: { [string]: (cond: any, session: any, ctx: any, userId: number) -> number } = {
	dragons = function(_, session)
		return #session.profile.dragons
	end,
	level = function(_, session)
		return if session.main then session.main.level else 0
	end,
	spent = function(_, session)
		return if session.main then StatRules.spent(session.main.stats) else 0
	end,
	fusionTry = function(_, session)
		return if session.profile.tutorial.FusionTry then 1 else 0
	end,
	whistleTour = function(_, session)
		return if session.profile.tutorial.WhistleTour then 1 else 0
	end,
	companion = function(_, session)
		return if session.companion then 1 else 0
	end,
	area = function(cond, _, ctx, userId)
		local p = ctx.position(userId)
		return if p and ctx.areaAt(p.x, p.z) == cond.id then 1 else 0
	end,
	evolved = function(_, session)
		for _, dragon in session.profile.dragons do
			if dragon.stage >= 2 then
				return 1
			end
		end
		return 0
	end,
	boss = function(cond, session)
		return session.profile.bossKills[cond.id] or 0
	end,
}

-- Cập nhật tiến độ bước hiện tại. Trả về true nếu có gì đổi (cần gửi hồ sơ).
function QuestService.Update(self: QuestService, userId: number): boolean
	local session = self.ctx.session(userId)
	if not session then
		return false
	end
	local quests = session.profile.quests
	local step = QuestService.current(session.profile)
	if not step then
		local had = next(quests.active) ~= nil
		quests.active, quests.tracked = {}, nil
		return had
	end
	local old = quests.active[step.id]
	local read = READ[step.cond.t]
	local value = math.min(goal(step), math.max(old or 0, if read then read(step.cond, session, self.ctx, userId) else 0))
	if old == value and quests.tracked == step.id then
		return false
	end
	quests.active = { [step.id] = value }
	quests.tracked = step.id
	return true
end

function QuestService.CountKill(self: QuestService, userId: number, kind: string, elite: boolean): boolean
	local session = self.ctx.session(userId)
	local step = session and QuestService.current(session.profile)
	if not step or not (step.cond.t == "kill" and step.cond.kind == kind or step.cond.t == "elite" and elite) then
		return false
	end
	local active = session.profile.quests.active
	local old = active[step.id] or 0
	active[step.id] = math.min(goal(step), old + 1)
	return active[step.id] ~= old
end

-- Nhận thưởng bước hiện tại khi đã đủ
function QuestService.Claim(self: QuestService, userId: number, questId: string)
	local session = self.ctx.session(userId)
	local step = session and QuestService.current(session.profile)
	if not step or step.id ~= questId then
		return
	end
	self:Update(userId)
	local quests = session.profile.quests
	if quests.active[questId] < goal(step) then
		return
	end
	quests.done[questId] = true
	self.ctx.grant(userId, step.reward, "Quest")
	self:Update(userId)
	self.ctx.sync(userId)
	self.ctx.save(userId)
end

-- Bỏ qua phần hướng dẫn (không có thưởng). Phải có rồng rồi mới bỏ được.
function QuestService.SkipTutorial(self: QuestService, userId: number)
	local session = self.ctx.session(userId)
	if session and #session.profile.dragons > 0 then
		session.profile.tutorial.Skipped = true -- bong bóng chỉ nút cũng thôi
		for _, step in Quests.chain do
			if step.tutorial then
				session.profile.quests.done[step.id] = true
			end
		end
		self:Update(userId)
		self.ctx.sync(userId)
	end
end

-- Hồ sơ cũ đã chơi qua đoạn đầu thì không bắt học lại
function QuestService.Join(self: QuestService, userId: number)
	local profile = self.ctx.session(userId).profile
	if next(profile.quests.done) or next(profile.quests.active) then
		return
	end
	for _, dragon in profile.dragons do
		if dragon.level >= Quests.legacyLevel then
			return self:SkipTutorial(userId)
		end
	end
end

return QuestService
