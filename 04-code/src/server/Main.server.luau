--!strict
-- Main: giống Program.cs. Dựng thế giới, khởi tạo Service, nối sự kiện và chạy vòng lặp server.
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.DBB.Config)
local Root = ServerScriptService.DBB
local RemoteHandlers = require(Root.RemoteHandlers)
local DataStoreBackend = require(Root.Repositories.DataStoreBackend)
local BambooLayout = require(ReplicatedStorage.DBB.BambooLayout)
local ProfileRepository = require(Root.Repositories.ProfileRepository)
local ProfileSchema = require(Root.Rules.ProfileSchema)
local BreathService = require(Root.Services.BreathService)
local CombatService = require(Root.Services.CombatService)
local DragonService = require(Root.Services.DragonService)
local EggService = require(Root.Services.EggService)
local GrowthService = require(Root.Services.GrowthService)
local MobService = require(Root.Services.MobService)
local MotionService = require(Root.Services.MotionService)
local MountService = require(Root.Services.MountService)
local NestService = require(Root.Services.NestService)
local PlayerService = require(Root.Services.PlayerService)
local ProfileService = require(Root.Services.ProfileService)
local RewardService = require(Root.Services.RewardService)
local SkillService = require(Root.Services.SkillService)
local StatService = require(Root.Services.StatService)
local TravelService = require(Root.Services.TravelService)
local WorldResult = require(Root.WorldResult)
local WorldBuilder = require(Root.World.WorldBuilder)
local YardBuilder = require(Root.World.YardBuilder)

Players.RespawnTime = 3
local yard, spawnLocation = YardBuilder.build()
local world = WorldResult.read((WorldBuilder.build :: any)(yard))
WorldResult.markStands(world.stands, Workspace)

-- Kho lưu hồ sơ. Game chưa đăng thì backend là nil và mọi người chơi bằng hồ sơ tạm.
local backend = DataStoreBackend.new()
local lockId = if game.JobId ~= "" then game.JobId else HttpService:GenerateGUID(false)
local function clock(): number
	return os.time()
end
local function wait(seconds: number)
	task.wait(seconds)
end
local profiles = ProfileService.new({
	repository = if backend
		then ProfileRepository.new(backend, ProfileSchema, Config.Profile, lockId, clock, wait) :: any
		else nil,
	newProfile = ProfileSchema.new,
	autosave = Config.Profile.AutosaveSeconds,
	now = clock,
	wait = wait,
	spawn = function(job)
		task.spawn(job)
	end,
	warn = function(message)
		warn("[DBB] " .. message)
	end,
})

local players = PlayerService.new()
local growth = GrowthService.new(players)
local plaza = spawnLocation.CFrame + Vector3.new(0, 4, 0)
-- CombatService gọi ngược hai service này; chúng lại cần CombatService nên gán sau
local motion: MotionService.MotionService
local mobs: MobService.MobService
local combat = CombatService.new(players, {
	areaAt = BambooLayout.areaAt,
	gates = BambooLayout.Gates,
	fallback = plaza,
	place = function(userId, cf)
		motion:Place(userId, cf)
	end,
	allow = function(userId, studs, now)
		motion:Allow(userId, studs, now)
	end,
	kindOf = function(id)
		local entry = mobs:Get(id)
		return if entry then entry.kind else id
	end,
	refresh = function(userId)
		growth:Refresh(userId)
	end,
})
mobs = MobService.new(players, combat, BambooLayout :: any) -- Spawns có thể thiếu levelMin, levelMax
local rewards = RewardService.new(players, growth, mobs)
motion = MotionService.new(players, rewards, WorldBuilder.RINGS, spawnLocation.CFrame.Position)
local breath = BreathService.new(players, combat, mobs)
local skills = SkillService.new(players, combat, mobs, function(userId, cf)
	motion:Place(userId, cf)
end)
local mounts = MountService.new(players)
local nests = NestService.new(players, mounts, motion, world.nests, WorldResult.nestKit(Root.World))
local dragons = DragonService.new({
	players = players,
	profiles = profiles,
	growth = growth,
	mounts = mounts,
	breath = breath,
})
local stats = StatService.new(players, growth, dragons)
local travel = TravelService.new(players, combat, nests, BambooLayout.Gates, plaza)
local eggs = EggService.new(players, profiles, dragons, nests)

growth:OnChange(function(userId, grown)
	combat:Recompute(userId, Workspace:GetServerTimeNow())
	if grown then
		dragons:Sync(userId) -- cấp, điểm của rồng phụ và rồng tự cộng chỉ nằm trong hồ sơ
	end
end)
combat:OnDown(function(userId)
	breath:Stop(userId)
	mounts:Request(userId, false)
end)
mobs:SpawnAll()

local services = {
	players = players,
	combat = combat,
	mobs = mobs,
	skills = skills,
	breath = breath,
	rewards = rewards,
	growth = growth,
	mounts = mounts,
	dragons = dragons,
	stats = stats,
	travel = travel,
	eggs = eggs,
	nests = nests,
	motion = motion,
	profiles = profiles,
}
RemoteHandlers.bind(services)

-- Mốc 7 (boss, nhiệm vụ, tiến hóa) cắm vào đây; thiếu module hoặc module lỗi thì phần còn lại vẫn chạy
local story = Root:FindFirstChild("Story")
if story and story:IsA("ModuleScript") then -- Story/init.luau
	local ok, err = pcall(function()
		(require :: any)(story).start(services)
	end)
	if not ok then
		warn("[DBB] Story lỗi: " .. tostring(err))
	end
end

-- Có yield vì phải chờ đọc hồ sơ. Trước khi đọc xong, người chơi đi lại được nhưng chưa có phiên chơi.
local function onPlayerAdded(player: Player)
	local userId = player.UserId
	player.CharacterAdded:Connect(function()
		motion:Reset(userId)
	end)
	local profile = profiles:Load(userId)
	if not profile or not player.Parent then
		return
	end
	players:Add(player, profile, Workspace:GetServerTimeNow())
	profiles:SetCollector(userId, function()
		players:Collect(userId)
	end)
	combat:Recompute(userId, Workspace:GetServerTimeNow())
	dragons:ShowMain(userId)
	nests:Assign(userId)
	dragons:Sync(userId)
end

local function onPlayerRemoving(player: Player)
	local userId = player.UserId
	profiles:Release(userId) -- lấy số cuối cùng ngay lập tức, rồi mới yield để ghi
end

local function forget(userId: number)
	breath:RemovePlayer(userId)
	skills:RemovePlayer(userId)
	mobs:RemovePlayer(userId)
	combat:Remove(userId)
	motion:RemovePlayer(userId)
	eggs:RemovePlayer(userId)
	nests:RemovePlayer(userId)
	players:Remove(userId)
	RemoteHandlers.removePlayer(userId)
end

Players.PlayerAdded:Connect(onPlayerAdded)
Players.PlayerRemoving:Connect(function(player)
	task.spawn(onPlayerRemoving, player)
	forget(player.UserId)
end)
game:BindToClose(function()
	profiles:CloseAll()
end)

for _, player in Players:GetPlayers() do
	task.spawn(onPlayerAdded, player)
	-- Trong Studio nhân vật có thể xuất hiện trước khi sân dựng xong: đưa về chỗ xuất phát
	local character = player.Character
	if character then
		character:PivotTo(spawnLocation.CFrame + Vector3.new(0, 4, 0))
	end
end

local slowTimer = 0
RunService.Heartbeat:Connect(function(dt)
	local now = Workspace:GetServerTimeNow()
	breath:Step(now)
	skills:Step(now)
	slowTimer += dt
	if slowTimer >= 0.1 then -- quái nghĩ 10 lần mỗi giây; việc không gấp cũng vậy
		combat:Step(now, slowTimer)
		slowTimer = 0
		mobs:Step(now)
		players:Step(now)
		mounts:Step()
		motion:Step(now)
		eggs:Step(now)
		profiles:Step()
	end
end)
