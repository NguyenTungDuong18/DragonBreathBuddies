--!strict
-- AdminService: nhóm Thử nghiệm của bảng admin. Server tự xét quyền ở TỪNG lệnh theo UserId; thuộc tính IsAdmin chỉ để máy người chơi vẽ nút.
-- Chỉ chạy trong Studio hoặc server thử (server riêng, và phải là chủ game). Danh sách nằm ở server, không gửi xuống client.
local Load = (require :: any)(if script then (script :: any).Parent.Load else "./Load")
local Config = Load.shared("Config")
local StatRules = Load.shared("StatRules")

local AdminService = {}
AdminService.__index = AdminService

local EXTRA: { [number]: boolean } = {} -- UserId người thử thêm, ngoài chủ game

type State = { ctx: any, boss: any, gods: { [number]: boolean } }
export type AdminService = typeof(setmetatable({} :: State, AdminService))

function AdminService.new(ctx: any, boss: any): AdminService
	return setmetatable({ ctx = ctx, boss = boss, gods = {} } :: State, AdminService)
end

function AdminService.Allowed(self: AdminService, userId: number): boolean
	local ctx = self.ctx
	return ctx.isStudio() or (ctx.isTestServer() and (userId == ctx.ownerId() or EXTRA[userId] == true))
end

local function whole(value: any, low: number, high: number): number?
	if type(value) ~= "number" or value ~= value then
		return nil
	end
	return math.clamp(math.floor(value), low, high)
end

-- Mỗi lệnh trả về mô tả "trước -> sau" để ghi nhật ký, hoặc nil nếu tham số hỏng
local ACTIONS: { [string]: (self: any, userId: number, args: any, session: any, now: number) -> string? } = {
	SetLevel = function(self, userId, args, session)
		local level, dragon = whole(args.value, 1, Config.Growth.MaxLevel), session.main
		if not level or not dragon then
			return nil
		end
		local before = dragon.level
		dragon.level, dragon.xp, dragon.overflowXp = level, 0, 0
		if level > Config.Growth.EvolveAt[1] then
			dragon.stage = math.max(dragon.stage, 2)
		end
		if StatRules.spent(dragon.stats) > Config.Stats.PerLevel * (level - 1) then
			dragon.stats = StatRules.empty()
		end
		self.ctx.refresh(userId)
		self.ctx.sync(userId)
		return `{before} -> {level}`
	end,
	AddGold = function(self, userId, args, session)
		local amount = whole(args.value, 1, 100000)
		if not amount then
			return nil
		end
		local before = session.gold.Value
		self.ctx.grant(userId, { gold = amount }, "Admin")
		return `{before} -> {session.gold.Value}`
	end,
	AddItem = function(self, userId, args, session)
		local amount = whole(args.value, 1, 999)
		if not amount or type(args.id) ~= "string" or not table.find(Config.Items.materials, args.id) then
			return nil
		end
		local before = session.profile.items[args.id] or 0
		self.ctx.grant(userId, { items = { { id = args.id, count = amount } } }, "Admin")
		self.ctx.sync(userId)
		return `{args.id} {before} -> {session.profile.items[args.id]}`
	end,
	SpawnBoss = function(self, _, _, _, now)
		return if self.boss:Spawn(now) then "MocTinh" else nil
	end,
	SpawnMob = function(self, userId, args)
		local count, p = whole(args.count, 1, 10), self.ctx.position(userId)
		local def = if type(args.kind) == "string" then Config.Mobs[args.kind] else nil
		if not count or not p or not def or def.tier ~= "normal" and def.tier ~= "elite" then
			return nil
		end
		for i = 1, count do
			local angle = i / count * math.pi * 2
			local x, z = p.x + math.cos(angle) * 12, p.z + math.sin(angle) * 12
			self.ctx.mobs.spawn(args.kind, { x = x, y = self.ctx.groundAt(x, z), z = z }, def.level.min)
		end
		return `{args.kind} x{count}`
	end,
	God = function(self, userId, args)
		if type(args.value) ~= "boolean" then
			return nil
		end
		self.gods[userId] = if args.value then true else nil
		return tostring(args.value)
	end,
	Teleport = function(self, userId, args)
		return if type(args.area) == "string" and self.ctx.travel(userId, args.area) then args.area else nil
	end,
	ShowHitboxes = function(self, userId, args)
		if type(args.value) ~= "boolean" then
			return nil
		end
		self.ctx.setAttr(userId, "ShowHitboxes", if args.value then true else nil) -- client tự vẽ
		return tostring(args.value)
	end,
}
AdminService.ACTIONS = ACTIONS

-- Trả về true nếu lệnh đã chạy
function AdminService.Run(self: AdminService, userId: number, action: any, args: any, now: number): boolean
	local ctx = self.ctx
	local run = if type(action) == "string" then ACTIONS[action] else nil
	local who = `{ctx.name(userId)} ({userId})`
	if not self:Allowed(userId) then
		ctx.log(`TỪ CHỐI {who}: {if run then action else "lệnh lạ"}`)
		return false
	end
	local session = ctx.session(userId)
	if not run or not session or type(args) ~= "table" then
		return false
	end
	local result = run(self, userId, args, session, now)
	ctx.log(`{math.floor(now)} {who}: {action} {result or "không chạy"}`)
	return result ~= nil
end

function AdminService.Step(self: AdminService)
	for userId in self.gods do
		self.ctx.combat.setImmune(userId, 2)
	end
end

function AdminService.Join(self: AdminService, userId: number)
	self.ctx.setAttr(userId, "IsAdmin", if self:Allowed(userId) then true else nil)
end

function AdminService.Leave(self: AdminService, userId: number)
	self.gods[userId] = nil
end

return AdminService
