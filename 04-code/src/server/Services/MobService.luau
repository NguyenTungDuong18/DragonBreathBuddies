--!strict
-- MobService: quái. Server chỉ giữ số và vị trí, KHÔNG tạo Part nào; client dựng hình từ Configuration trong ReplicatedStorage.DBBMobs
-- và nội suy theo remote MobMove. Hàm cho đội khác gọi: Spawn, Damage, Heal, OnDown, Get, Nearby, Slow, Freeze, Burn, Pull, Remove.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local CombatRules = require(ReplicatedStorage.DBB.CombatRules)
local Config = require(ReplicatedStorage.DBB.Config)
local MobCodec = require(ReplicatedStorage.DBB.MobCodec)
local Remotes = require(ReplicatedStorage.DBB.Remotes)
local Types = require(ReplicatedStorage.DBB.Types)
local MobBrain = require(ServerScriptService.DBB.Rules.MobBrain)
local CombatService = require(ServerScriptService.DBB.Services.CombatService)
local PlayerService = require(ServerScriptService.DBB.Services.PlayerService)

local MobService = {}
MobService.__index = MobService

export type Layout = {
	Spawns: { { area: string, kind: string, x: number, y: number, z: number, radius: number, count: number, levelMin: number, levelMax: number } },
	groundAt: (number, number) -> number,
	walkable: (number, number) -> boolean,
	Gates: { [string]: CombatService.Gate },
}
export type Options = {
	home: Vector3?,
	element: string?,
	immune: boolean?, -- boss miễn nhiễm: Damage trả 0
	hp: number?, -- máu tuyệt đối (boss, gốc ma); bỏ trống thì theo bảng và cấp
	yaw: number?,
}
export type Entry = {
	id: string,
	n: number,
	kind: string,
	level: number,
	tier: string,
	element: string?,
	brain: MobBrain.Mob,
	inst: Configuration,
	contrib: CombatRules.Contrib,
	dead: boolean,
	immune: boolean,
	static: boolean, -- boss, vật thể: không chạy AI, đội Story tự đặt tư thế
	takenMult: number, -- choáng: nhận thêm sát thương
	vuln: { mult: number, untilAt: number }?,
	paid: { [number]: { gold: number, xp: number } }?, -- RewardService ghi trước khi gọi OnDown của người khác
	dirty: boolean,
	slot: number?, -- chỉ số hàng sinh ra (rows), để sinh lại đúng chỗ
	removeAt: number?,
	burn: { [number]: { dps: number, untilAt: number } },
	hist: { { t: number, x: number, z: number } },
	sent: { x: number, z: number },
	shown: string, -- State đã ghi lên Instance
}
type Respawn = { at: number, row: number }
type State = {
	players: PlayerService.PlayerService,
	combat: CombatService.CombatService,
	layout: Layout,
	folder: Folder,
	mobs: { [string]: Entry },
	count: number,
	nextN: number,
	attackers: { [number]: number },
	respawns: { Respawn },
	listeners: { (Entry, { number }) -> () },
	feed: { [number]: { [string]: Types.Hit } },
	feedAt: number,
	rng: Random,
	env: MobBrain.Env,
	lastStep: number,
	rows: { { kind: string, x: number, z: number, radius: number, low: number, high: number } },
	targets: { MobBrain.Target },
}
export type MobService = typeof(setmetatable({} :: State, MobService))

local C = Config.Combat
local RULES: MobBrain.Rules = { HighAltitude = C.HighAltitude }
local SIGHT = 100 -- xa hơn mọi tầm nhìn, tầm bắn và tầm chiêu
local HISTORY = 4 -- giữ vài mẫu vị trí để bù trễ

local function mobOf(self: MobService, brain: MobBrain.Mob): Entry
	return self.mobs[brain.id]
end

local SPAWN_CLEAR, SPAWN_WAIT = 25, 8 -- mọc lại cách người chơi chừng này stud; đợi tối đa chừng này giây để có chỗ như thế

local function nearGate(layout: Layout, x: number, z: number, radius: number): boolean
	for _, gate in layout.Gates do
		if (x - gate.x) ^ 2 + (z - gate.z) ^ 2 < radius * radius then
			return true
		end
	end
	return false
end

-- Số con được ra đòn, được đuổi cùng lúc, theo cấp rồng của người đó
local function crowdOf(session: PlayerService.Session): { strike: number, chase: number }
	local level = if session.main then session.main.level else 1
	for _, row in C.Crowd do
		if level < row.below then
			return row
		end
	end
	return C.Crowd[#C.Crowd]
end

local function hits(strike: MobBrain.Strike, mobY: number, p: MobBrain.Target): boolean
	local a = strike.attack
	if a.act ~= "Shoot" and p.y - mobY > C.HighAltitude then
		return false -- người bay cao thì chỉ đòn bắn tới được
	elseif a.shape == "Circle" then
		return CombatRules.circleHit(strike.tx, strike.tz, a.radius or 4, p.x, p.z, p.radius)
	end
	local dx, dz = CombatRules.dirOfYaw(strike.yaw)
	if a.shape == "Cone" then
		return CombatRules.coneHit(strike.ox, strike.oz, dx, dz, a.range, (a.angle or 90) / 2, p.x, p.z, p.radius)
	end
	return CombatRules.lineHit(strike.ox, strike.oz, dx, dz, a.range, a.width or 3, p.x, p.z, p.radius)
end

-- Hỏi bản đồ tốn 0,04 ms (độ cao) tới 0,2 ms (đi được không). Quái chỉ quanh quẩn trong trảng nên nhớ lại theo lưới 2 stud.
local function remember<T>(ask: (number, number) -> T): (number, number) -> T
	local known: { [number]: T } = {}
	return function(cx, cz)
		local key = (cx + 32768) * 65536 + cz + 32768
		local value = known[key]
		if value == nil then
			value = ask(cx * 2, cz * 2)
			known[key] = value
		end
		return value
	end
end

-- Độ cao nội suy giữa bốn góc ô, nên quái đi trên dốc vẫn mượt
local function smoothGround(groundAt: (number, number) -> number): (number, number) -> number
	local corner = remember(groundAt)
	return function(x, z)
		local cx, cz = math.floor(x / 2), math.floor(z / 2)
		local fx, fz = x / 2 - cx, z / 2 - cz
		local low = corner(cx, cz) * (1 - fx) + corner(cx + 1, cz) * fx
		local high = corner(cx, cz + 1) * (1 - fx) + corner(cx + 1, cz + 1) * fx
		return low * (1 - fz) + high * fz
	end
end

local function newEnv(self: MobService): MobBrain.Env
	local layout = self.layout
	local walkable = remember(layout.walkable)
	return {
		ground = smoothGround(layout.groundAt),
		walkable = function(x, z)
			return walkable(math.round(x / 2), math.round(z / 2))
		end,
		players = {},
		neighbors = {},
		requestSlot = function(userId)
			local n = self.attackers[userId] or 0
			local session = self.players:Get(userId)
			if not session or n >= crowdOf(session).strike then
				return false
			end
			self.attackers[userId] = n + 1
			return true
		end,
		releaseSlot = function(userId)
			local n = (self.attackers[userId] or 1) - 1
			self.attackers[userId] = if n > 0 then n else nil
		end,
		random = function()
			return self.rng:NextNumber()
		end,
		announce = function(mob, strike, hitAt)
			local a = strike.attack
			local circle = a.shape == "Circle"
			local ox, oz = if circle then strike.tx else mob.x, if circle then strike.tz else mob.z
			local act: Types.MobAct = {
				id = mob.id,
				act = a.act or "Attack",
				at = workspace:GetServerTimeNow(),
				hitAt = hitAt,
				shape = a.shape :: any,
				origin = Vector3.new(ox, self.env.ground(ox, oz), oz),
				yaw = strike.yaw,
				range = if circle then (a.radius or 4) else a.range,
				radius = if a.shape == "Line" then (a.width or 3) else (a.radius or 0),
				angle = a.angle or 0,
			}
			Remotes.get("MobAct"):FireAllClients(act)
		end,
		resolve = function(mob, strike, now)
			local entry = mobOf(self, mob)
			for _, p in self.targets do
				if hits(strike, mob.y, p) then
					local session = self.players:Get(p.userId)
					local level = if session and session.main then session.main.level else mob.level
					local amount = CombatRules.atLevel(mob.def.damage, mob.level, Config.Stats.LevelGrowth) * CombatRules.levelTaken(mob.level, level, C)
					self.combat:DamagePlayer(p.userId, amount, Vector3.new(mob.x, mob.y, mob.z), "Mob", now, if entry then entry.id else nil)
				end
			end
		end,
	}
end

function MobService.new(players: PlayerService.PlayerService, combat: CombatService.CombatService, layout: Layout): MobService
	local folder = ReplicatedStorage:FindFirstChild("DBBMobs") :: Folder?
	if not folder then
		folder = Instance.new("Folder")
		folder.Name = "DBBMobs"
		folder.Parent = ReplicatedStorage
	end
	local state: State = {
		players = players,
		combat = combat,
		layout = layout,
		folder = folder :: Folder,
		mobs = {},
		count = 0,
		nextN = 1,
		attackers = {},
		respawns = {},
		listeners = {},
		feed = {},
		feedAt = 0,
		rng = Random.new(),
		env = nil :: any,
		lastStep = 0,
		rows = {},
		targets = {},
	}
	local self = setmetatable(state, MobService)
	state.env = newEnv(self)
	return self
end

function MobService.OnDown(self: MobService, listener: (Entry, { number }) -> ())
	table.insert(self.listeners, listener)
end

function MobService.Get(self: MobService, id: string): Entry?
	return self.mobs[id]
end

function MobService.Position(self: MobService, id: string): Vector3?
	local entry = self.mobs[id]
	return if entry then Vector3.new(entry.brain.x, entry.brain.y, entry.brain.z) else nil
end

local function publish(entry: Entry, now: number)
	entry.shown = entry.brain.state
	local inst, b = entry.inst, entry.brain
	inst:SetAttribute("Hp", math.ceil(b.hp))
	inst:SetAttribute("State", b.state)
	inst:SetAttribute("SlowUntil", if b.slowUntil > now then b.slowUntil else 0)
	inst:SetAttribute("FrozenUntil", if b.frozenUntil > now then b.frozenUntil else 0)
	if b.state ~= "Walk" then -- vị trí chỉ ghi lúc đứng yên; lúc đi đã có MobMove
		inst:SetAttribute("X", b.x)
		inst:SetAttribute("Y", b.y)
		inst:SetAttribute("Z", b.z)
		inst:SetAttribute("Yaw", b.yaw)
	end
	entry.dirty = false
end

-- Sinh một con quái. Trả về id ("m12") hoặc nil nếu hết chỗ hay loại không có.
function MobService.Spawn(self: MobService, kind: string, position: Vector3, level: number, options: Options?): string?
	local def = Config.Mobs[kind]
	if not def or self.count >= C.MaxMobs then
		return nil
	end
	local opts: Options = options or {}
	local n = self.nextN
	while self.mobs["m" .. n] do -- số quay vòng sau 65535 con
		n = n % 65535 + 1
	end
	self.nextN = n % 65535 + 1
	local id = "m" .. n
	local static = def.tier == "boss" or def.tier == "object"
	local hpMax = opts.hp or if static then def.hp else CombatRules.atLevel(def.hp, level, Config.Stats.LevelGrowth)
	local now = workspace:GetServerTimeNow()
	local home = opts.home or position
	local brain = MobBrain.new(id, kind, level, def :: any, hpMax, position.X, position.Y, position.Z, now)
	brain.homeX, brain.homeZ = home.X, home.Z
	brain.yaw = opts.yaw or 0
	local inst = Instance.new("Configuration")
	inst.Name = id
	inst:SetAttribute("Kind", kind)
	inst:SetAttribute("Level", level)
	inst:SetAttribute("HpMax", hpMax)
	inst:SetAttribute("Element", opts.element)
	local entry: Entry = {
		id = id,
		n = n,
		kind = kind,
		level = level,
		tier = def.tier,
		element = opts.element,
		brain = brain,
		inst = inst,
		contrib = CombatRules.newContrib(),
		dead = false,
		immune = opts.immune == true,
		static = static,
		takenMult = 1,
		dirty = false,
		burn = {},
		hist = {},
		sent = { x = position.X, z = position.Z },
		shown = "Spawn",
	}
	self.mobs[id] = entry
	self.count += 1
	publish(entry, now)
	inst.Parent = self.folder
	return id
end

function MobService.Remove(self: MobService, id: string)
	local entry = self.mobs[id]
	if entry then
		MobBrain.purify(entry.brain, 0, 0, self.env)
		entry.inst:Destroy()
		self.mobs[id] = nil
		self.count -= 1
	end
end

-- Mốc hồi máu: phần đã gây bị trừ tương ứng
function MobService.Heal(self: MobService, id: string, amount: number)
	local entry = self.mobs[id]
	if entry and not entry.dead and amount > 0 then
		local gain = math.min(amount, entry.brain.hpMax - entry.brain.hp)
		entry.brain.hp += gain
		CombatRules.heal(entry.contrib, gain)
		entry.dirty = true
	end
end

function MobService.SetImmune(self: MobService, id: string, on: boolean)
	local entry = self.mobs[id]
	if entry then
		entry.immune = on
		entry.inst:SetAttribute("Immune", on)
	end
end

local function kill(self: MobService, entry: Entry, now: number)
	entry.dead = true
	MobBrain.purify(entry.brain, now, C.Purify, self.env)
	entry.removeAt = now + C.Purify
	entry.inst:SetAttribute("State", "Purify")
	local def = Config.Mobs[entry.kind]
	local winners = CombatRules.qualified(entry.contrib, entry.brain.hpMax, def.threshold, def.maxRewarded)
	local position = Vector3.new(entry.brain.x, entry.brain.y, entry.brain.z)
	local payload: Types.MobDown = { id = entry.id, kind = entry.kind, position = position, by = winners }
	Remotes.get("MobDown"):FireAllClients(payload)
	for _, listener in self.listeners do
		listener(entry, winners)
	end
	if entry.slot then -- chỉ quái sinh theo bảng mới sinh lại; quái do Spawn gọi tay thì không
		local range = def.respawn or C.Respawn
		table.insert(self.respawns, { at = now + range[1] + self.rng:NextNumber() * (range[2] - range[1]), row = entry.slot })
	end
end

local function feed(self: MobService, userId: number, id: string, amount: number, kind: string, strong: boolean)
	local list = self.feed[userId]
	if not list then
		list = {}
		self.feed[userId] = list
	end
	local key = id .. kind
	local hit = list[key]
	if hit then
		hit.amount += amount
		hit.strong = hit.strong or strong
	else
		list[key] = { id = id, amount = amount, kind = kind :: any, strong = strong }
	end
end

-- Trừ máu quái. userId nil là môi trường (không tính đóng góp). Trả về máu thật bị trừ.
function MobService.Damage(self: MobService, id: string, amount: number, userId: number?, kind: string): number
	local entry = self.mobs[id]
	if not entry or entry.dead or entry.immune or entry.brain.state == "Spawn" or amount ~= amount or amount <= 0 then
		return 0
	end
	local b = entry.brain
	local now = workspace:GetServerTimeNow()
	amount *= entry.takenMult * (if entry.vuln and now < entry.vuln.untilAt then entry.vuln.mult else 1)
	local dealt = math.min(b.hp, amount)
	b.hp -= dealt
	entry.dirty = true
	if userId then
		CombatRules.credit(entry.contrib, userId, dealt)
		b.foe, b.foeUntil = userId, now + 6
		feed(self, userId, id, dealt, kind, kind == "Skill" or kind == "Fusion")
	end
	if b.hp <= 0 then
		kill(self, entry, now)
	elseif kind == "Skill" and entry.tier == "normal" and dealt >= b.hpMax * 0.08 then
		MobBrain.stagger(b, 0.35, now, self.env)
	end
	return dealt
end

function MobService.List(self: MobService): { Entry }
	local list = {}
	for _, entry in self.mobs do
		table.insert(list, entry)
	end
	return list
end

function MobService.Contributions(self: MobService, id: string): { [number]: number }
	local entry = self.mobs[id]
	return if entry then entry.contrib.by else {}
end

-- Đội Story đặt tư thế cho boss và vật thể (không có AI)
function MobService.SetPose(self: MobService, id: string, x: number, y: number, z: number, yaw: number)
	local entry = self.mobs[id]
	if entry then
		local b = entry.brain
		b.x, b.y, b.z, b.yaw = x, y, z, yaw
		entry.dirty = true
	end
end

function MobService.SetAttr(self: MobService, id: string, name: string, value: any)
	local entry = self.mobs[id]
	if entry then
		if name == "State" and not entry.dead then
			entry.brain.state, entry.shown = value, value -- để lần đẩy sau không ghi đè
		end
		entry.inst:SetAttribute(name, value)
	end
end

function MobService.SetTakenMult(self: MobService, id: string, mult: number)
	local entry = self.mobs[id]
	if entry then
		entry.takenMult = mult
	end
end

-- Phá giáp: nhận thêm sát thương tới hết giờ
function MobService.Vuln(self: MobService, id: string, mult: number, untilAt: number)
	local entry = self.mobs[id]
	if entry then
		entry.vuln = { mult = mult, untilAt = untilAt }
	end
end

function MobService.Slow(self: MobService, id: string, pct: number, seconds: number, now: number)
	local entry = self.mobs[id]
	if entry and not entry.dead then
		local b = entry.brain
		if now + seconds >= b.slowUntil then
			b.slowPct, b.slowUntil = math.clamp(pct, 0, 0.9), now + seconds
			entry.dirty = true
		end
	end
end

-- Đóng băng. Boss chỉ bị làm chậm.
function MobService.Freeze(self: MobService, id: string, seconds: number, now: number)
	local entry = self.mobs[id]
	if entry and not entry.dead then
		if entry.tier == "boss" then
			self:Slow(id, 0.5, seconds, now)
		else
			entry.brain.frozenUntil = math.max(entry.brain.frozenUntil, now + seconds)
			entry.dirty = true
		end
	end
end

function MobService.Burn(self: MobService, id: string, userId: number, dps: number, seconds: number, now: number)
	local entry = self.mobs[id]
	if entry and not entry.dead then
		entry.burn[userId] = { dps = dps, untilAt = now + seconds }
	end
end

-- Hút một bước về tâm (Bão Cuốn). Boss không bị hút.
function MobService.Pull(self: MobService, id: string, cx: number, cz: number, distance: number)
	local entry = self.mobs[id]
	if not entry or entry.dead or entry.tier ~= "normal" and entry.tier ~= "elite" then
		return
	end
	local b = entry.brain
	local dx, dz = cx - b.x, cz - b.z
	local length = math.sqrt(dx * dx + dz * dz)
	if length > 1 then
		local step = math.min(distance, length - 1)
		local nx, nz = b.x + dx / length * step, b.z + dz / length * step
		if self.env.walkable(nx, nz) then
			b.x, b.z = nx, nz
			b.y = self.layout.groundAt(nx, nz) + (b.def.fly or 0)
		end
	end
end

-- Quái còn sống, đã trồi lên xong, trong bán kính (tính cả bán kính quái). Mỗi phần tử { entry, distance }.
-- Có y thì bỏ con lệch cao quá C.MaxHeight, để người bay thật cao không đánh xuống an toàn được.
function MobService.Nearby(self: MobService, x: number, z: number, radius: number, y: number?): { { entry: Entry, distance: number } }
	local list = {}
	for _, entry in self.mobs do
		if not entry.dead and entry.brain.state ~= "Spawn" then
			local b = entry.brain
			local d = math.sqrt((b.x - x) ^ 2 + (b.z - z) ^ 2)
			if d <= radius + b.def.radius and (not y or math.abs(b.y - y) <= C.MaxHeight) then
				table.insert(list, { entry = entry, distance = d })
			end
		end
	end
	return list
end

-- Vị trí quái cách đây `ago` giây (bù trễ, tối đa 0,2 giây)
function MobService.PositionAt(self: MobService, entry: Entry, ago: number, now: number): (number, number)
	local want = now - math.clamp(ago, 0, C.LagCompensation)
	for i = #entry.hist, 1, -1 do
		local sample = entry.hist[i]
		if sample.t <= want then
			return sample.x, sample.z
		end
	end
	return entry.brain.x, entry.brain.z
end

-- Bảng sinh quái theo BambooLayout.Spawns: mỗi con một hàng, chết thì sinh lại đúng hàng đó
function MobService.SpawnAll(self: MobService)
	for _, row in self.layout.Spawns do
		for _ = 1, row.count do
			table.insert(self.rows, { kind = row.kind, x = row.x, z = row.z, radius = row.radius, low = row.levelMin, high = row.levelMax })
			self:SpawnRow(#self.rows)
		end
	end
end

-- Khoảng cách ngang tới người còn sống gần nhất
local function awayFromPlayers(self: MobService, x: number, z: number, now: number): number
	local best = math.huge
	for userId in self.players.sessions do
		local p = self.players:GetPosition(userId)
		if p and not self.combat:IsDown(userId, now) then
			best = math.min(best, math.sqrt((p.X - x) ^ 2 + (p.Z - z) ^ 2))
		end
	end
	return best
end

-- late: chỉ có khi mọc lại, là số giây đã quá hẹn. Chưa quá SPAWN_WAIT thì thà chưa mọc (trả về false) còn hơn mọc sát người chơi.
function MobService.SpawnRow(self: MobService, index: number, now: number?, late: number?): boolean
	local row = self.rows[index]
	local def = Config.Mobs[row.kind]
	local x, z, away = row.x, row.z, -1
	for _ = 1, 8 do
		local angle, radius = self.rng:NextNumber() * math.pi * 2, math.sqrt(self.rng:NextNumber()) * row.radius
		local px, pz = row.x + math.cos(angle) * radius, row.z + math.sin(angle) * radius
		if self.layout.walkable(px, pz) and not nearGate(self.layout, px, pz, C.GateSafe + 10) then
			local d = if now then awayFromPlayers(self, px, pz, now) else math.huge
			if d > away then
				x, z, away = px, pz, d
			end
			if d >= SPAWN_CLEAR then
				break
			end
		end
	end
	if late and late < SPAWN_WAIT and away < SPAWN_CLEAR then
		return false
	end
	local level = self.rng:NextInteger(row.low, row.high)
	local y = self.layout.groundAt(x, z) + (def.fly or 0)
	local id = self:Spawn(row.kind, Vector3.new(x, y, z), level)
	local entry = if id then self.mobs[id] else nil
	if entry then
		entry.slot = index
	end
	return entry ~= nil
end

-- viewers: mọi người có nhân vật (kể cả đang ngất) và chỗ đứng của họ ở nhịp này
local function sendMoves(viewers: { [Player]: Vector3 }, moved: { MobCodec.Entry })
	if #moved == 0 then
		return
	end
	local remote = Remotes.unreliable("MobMove")
	for player, position in viewers do
		local px, pz = position.X, position.Z
		local list: { MobCodec.Entry } = {}
		for _, b in moved do
			local dx, dz = b.x - px, b.z - pz
			if dx * dx + dz * dz <= C.MobMoveRange * C.MobMoveRange then
				table.insert(list, b)
			end
		end
		if #list > 0 then
			remote:FireClient(player, MobCodec.encode(list))
		end
	end
end

local function flushFeed(self: MobService)
	for userId, list in self.feed do
		local session = self.players:Get(userId)
		if session then
			local out = {}
			for _, hit in list do
				table.insert(out, hit)
			end
			Remotes.unreliable("Hits"):FireClient(session.player, out)
		end
	end
	table.clear(self.feed)
end

-- Gọi 10 lần mỗi giây. Chỉ chạy não cho quái có người trong MobActiveRange.
function MobService.Step(self: MobService, now: number)
	local dt = math.clamp(now - self.lastStep, 0.02, 0.5)
	self.lastStep = now
	local targets = self.targets
	table.clear(targets)
	local viewers: { [Player]: Vector3 } = {}
	local chasers: { [number]: number } = {}
	for _, entry in self.mobs do
		local target = entry.brain.target
		if target then
			chasers[target] = (chasers[target] or 0) + 1
		end
	end
	for userId, session in self.players.sessions do
		local p = self.players:GetPosition(userId)
		if p then
			viewers[session.player] = p
		end
		if p and not self.combat:IsDown(userId, now) and not (nearGate(self.layout, p.X, p.Z, C.GateSafe) and not self.combat:Attacked(userId, now, C.HpRegenIdleAfter)) then
			table.insert(targets, { userId = userId, x = p.X, y = p.Y, z = p.Z, radius = 1.5, chasers = chasers[userId] or 0, maxChasers = crowdOf(session).chase })
		end
	end
	local env = self.env
	local alive: { MobBrain.Mob } = {}
	for _, entry in self.mobs do
		if not entry.dead then
			table.insert(alive, entry.brain)
		end
	end
	env.neighbors = alive

	local range2 = C.MobActiveRange ^ 2
	local moved: { MobCodec.Entry } = {}
	for _, entry in self:List() do -- bản chép: hạ quái giữa vòng có thể làm Story sinh thêm con mới
		local id, b = entry.id, entry.brain
		if entry.dead then
			if entry.removeAt and now >= entry.removeAt then
				self:Remove(id)
			end
			continue
		end
		local active = false -- có người ở gần, kể cả người đang ngất hay ở cổng: họ vẫn phải thấy quái bỏ về
		for _, position in viewers do
			local dx, dz = position.X - b.x, position.Z - b.z
			if dx * dx + dz * dz <= range2 then
				active = true
				break
			end
		end
		local near: { MobBrain.Target } = {} -- não chỉ cần xét người trong tầm nhìn
		if active then
			for _, p in targets do
				local dx, dz = p.x - b.x, p.z - b.z
				if dx * dx + dz * dz <= SIGHT * SIGHT then
					table.insert(near, p)
				end
			end
		end
		env.players = near
		if active or entry.static then
			if not entry.static then
				local hp = b.hp
				MobBrain.step(b, dt, now, env, RULES)
				if b.hp > hp then -- vừa về chỗ vừa hồi máu: phần đã gây bị trừ tương ứng
					CombatRules.heal(entry.contrib, b.hp - hp)
					entry.dirty = true
				end
			elseif b.state == "Spawn" and now >= b.stateUntil then
				b.state = "Idle"
			end
			for userId, burn in entry.burn do
				if now >= burn.untilAt then
					entry.burn[userId] = nil
				else
					self:Damage(id, burn.dps * dt, userId, "Burn")
				end
			end
			local hist = entry.hist
			local sample = if #hist >= HISTORY then table.remove(hist, 1) :: any else {} -- dùng lại mẫu cũ, khỏi cấp phát mỗi nhịp
			sample.t, sample.x, sample.z = now, b.x, b.z
			table.insert(hist, sample)
			if (b.x - entry.sent.x) ^ 2 + (b.z - entry.sent.z) ^ 2 > 0.0025 then
				entry.sent.x, entry.sent.z = b.x, b.z
				table.insert(moved, { n = entry.n, x = b.x, y = b.y, z = b.z, yaw = b.yaw })
			end
		end
		if entry.dirty or entry.shown ~= b.state then
			publish(entry, now)
		end
	end
	sendMoves(viewers, moved)

	for i = #self.respawns, 1, -1 do
		local respawn = self.respawns[i]
		if now >= respawn.at and self:SpawnRow(respawn.row, now, now - respawn.at) then
			table.remove(self.respawns, i)
		end
	end
	if now - self.feedAt >= 0.1 then
		self.feedAt = now
		flushFeed(self)
	end
end

-- Người rời server: nhả suất ra đòn, quên đóng góp và vết đốt (quái không ai hạ thì giữ mãi, tăng dần theo số người ra vào)
function MobService.RemovePlayer(self: MobService, userId: number)
	self.attackers[userId] = nil
	for _, entry in self.mobs do
		entry.contrib.by[userId], entry.burn[userId] = nil, nil
		if entry.brain.target == userId then
			entry.brain.target = nil
		end
	end
	self.feed[userId] = nil
end

return MobService
