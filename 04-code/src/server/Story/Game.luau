--!strict
-- Game: ghép mọi service của Mốc 7 trên một ctx. Không đụng API Roblox nên bài kiểm tra chạy đúng bản này.
local Load = (require :: any)(if script then (script :: any).Parent.Load else "./Load")
local function part(name: string): any
	return (require :: any)(if script then (script :: any).Parent[name] else "./" .. name)
end
local AdminService = part("AdminService")
local BlessService = part("BlessService")
local BossService = part("BossService")
local CompanionService = part("CompanionService")
local QuestService = part("QuestService")
local SealService = part("SealService")
local WhistleService = part("WhistleService")
local FusionService = (require :: any)(if script then (script :: any).Parent.Parent.Services.FusionService else "../Services/FusionService")
local Config = Load.shared("Config")

local Game = {}
Game.__index = Game

type State = {
	ctx: any,
	bless: any,
	boss: any,
	seals: any,
	companions: any,
	quests: any,
	fusion: any,
	whistle: any,
	admin: any,
	known: { [number]: boolean },
	dirty: { [number]: boolean }, -- tiến độ đổi, gửi hồ sơ ở nhịp chậm kế tiếp
	slowAt: number,
}
export type Game = typeof(setmetatable({} :: State, Game))

function Game.new(ctx: any): Game
	local bless = BlessService.new(ctx)
	local boss = BossService.new(ctx, bless)
	local quests = QuestService.new(ctx)
	local self = setmetatable({
		ctx = ctx,
		bless = bless,
		boss = boss,
		quests = quests,
		seals = SealService.new(ctx),
		companions = CompanionService.new(ctx),
		fusion = FusionService.new(ctx, function(userId)
			return quests:Allows(userId, "fusionTry")
		end),
		whistle = WhistleService.new(ctx, function(userId)
			return quests:Allows(userId, "whistleTour")
		end),
		admin = AdminService.new(ctx, boss),
		known = {},
		dirty = {},
		slowAt = 0,
	} :: State, Game)
	ctx.mobs.onDown(function(down)
		self:MobDown(down)
	end)
	return self
end

-- Quái thường và tinh anh: đếm nhiệm vụ, vùng sáng cộng thêm 25% kinh nghiệm và vật phẩm
function Game.MobDown(self: Game, down: any)
	if down.tier ~= "normal" and down.tier ~= "elite" then
		return
	end
	local ctx, elite = self.ctx, down.tier == "elite"
	local bonus = self.bless:Bonus(ctx.areaAt(down.x, down.z), ctx.now())
	for _, userId in down.winners do
		local paid = down.paid[userId]
		if not paid then
			continue -- treo máy hoặc đã thoát: không thưởng, không đếm
		end
		local quest = self.quests:CountKill(userId, down.kind, elite)
		local evolve = self.companions:CountKill(userId, elite)
		if quest or evolve then
			self.dirty[userId] = true
		end
		if bonus > 0 then
			local items = {}
			for _, drop in Config.Items.mobDrops[down.kind] or {} do
				if ctx.random() < drop.chance * bonus then
					table.insert(items, { id = drop.id, count = 1 })
				end
			end
			ctx.grant(userId, { xp = math.floor(paid.xp * bonus), items = items }, "Bless", { x = down.x, y = down.y, z = down.z })
		end
	end
end

local function join(self: Game, userId: number, now: number)
	self.admin:Join(userId)
	self.boss:Join(userId, now)
	self.bless:Replay(userId, now)
	self.quests:Join(userId)
end

function Game.Leave(self: Game, userId: number)
	self.known[userId] = nil
	self.dirty[userId] = nil
	self.boss:Leave(userId)
	self.seals:Leave(userId)
	self.whistle:Leave(userId)
	self.admin:Leave(userId)
end

-- Gọi 10 lần mỗi giây
function Game.Step(self: Game, now: number)
	local ctx = self.ctx
	for userId in table.clone(self.known) do
		if not ctx.session(userId) then
			self:Leave(userId)
		end
	end
	for _, userId in ctx.userIds() do
		if not self.known[userId] then
			self.known[userId] = true
			join(self, userId, now)
		end
	end
	self.boss:Step(now)
	self.fusion:Step(now)
	self.whistle:Step(now)
	if now - self.slowAt < 1 then
		return
	end
	self.slowAt = now
	self.admin:Step()
	for _, userId in ctx.userIds() do
		self.companions:Apply(userId)
		self.seals:Apply(userId)
		if self.quests:Update(userId) or self.dirty[userId] then
			self.dirty[userId] = nil
			ctx.sync(userId)
		end
	end
end

return Game
