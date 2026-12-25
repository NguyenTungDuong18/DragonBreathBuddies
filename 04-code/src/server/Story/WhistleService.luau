--!strict
-- WhistleService: Còi Rồng Cổ. Từ cấp 10 (hoặc đang ở bước hướng dẫn), Rồng Cổ chở bay 60 giây, chờ 5 phút kể từ lúc thổi.
-- Thuộc tính BorrowedDragon = giờ hết chuyến; client thấy nó cùng Mounted thì cho cưỡi Rồng Cổ thay rồng của mình.
local Load = (require :: any)(if script then (script :: any).Parent.Load else "./Load")
local Quests = Load.shared("Balance/Quests")

local WhistleService = {}
WhistleService.__index = WhistleService

type State = { ctx: any, canTry: (userId: number) -> boolean, rides: { [number]: number } }
export type WhistleService = typeof(setmetatable({} :: State, WhistleService))

function WhistleService.new(ctx: any, canTry: (userId: number) -> boolean): WhistleService
	return setmetatable({ ctx = ctx, canTry = canTry, rides = {} } :: State, WhistleService)
end

function WhistleService.Use(self: WhistleService, userId: number, now: number)
	local ctx, rule = self.ctx, Quests.whistle
	local session = ctx.session(userId)
	local p = ctx.position(userId)
	if not session or not session.main or not p or self.rides[userId] or ctx.combat.isDown(userId) then
		return
	end
	local try = self.canTry(userId)
	if not try and session.main.level < rule.minLevel then
		return ctx.notice(userId, "WhistleLevel")
	elseif now < session.profile.whistleAt + rule.wait then
		return ctx.notice(userId, "WhistleWait")
	elseif ctx.areaAt(p.x, p.z) == "SanMocTinh" then
		return ctx.notice(userId, "BossNoRide")
	end
	local untilAt = now + rule.ride
	session.profile.whistleAt = now
	session.borrowUntil = untilAt
	self.rides[userId] = untilAt
	ctx.mount(userId, false) -- đang cưỡi rồng mình thì đổi con
	ctx.setAttr(userId, "BorrowedDragon", untilAt) -- trước Mounted để client biết đang lên con nào
	ctx.mount(userId, true)
	if try then
		session.profile.tutorial.WhistleTour = true
	end
	ctx.sync(userId)
end

-- Hết giờ, hoặc người chơi tự xuống
function WhistleService.Step(self: WhistleService, now: number)
	for userId, untilAt in self.rides do
		local mounted = self.ctx.attr(userId, "Mounted")
		if now >= untilAt or not mounted then
			self.rides[userId] = nil
			local session = self.ctx.session(userId)
			if session then
				session.borrowUntil = nil
			end
			if mounted then
				self.ctx.mount(userId, false)
			end
			self.ctx.setAttr(userId, "BorrowedDragon", nil)
		end
	end
end

function WhistleService.Leave(self: WhistleService, userId: number)
	self.rides[userId] = nil
end

return WhistleService
