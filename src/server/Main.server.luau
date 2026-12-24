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
local ProfileRepository = require(Root.Repositories.ProfileRepository)
local ProfileSchema = require(Root.Rules.ProfileSchema)
local BreathService = require(Root.Services.BreathService)
local BuddyService = require(Root.Services.BuddyService)
local CrystalService = require(Root.Services.CrystalService)
local DragonService = require(Root.Services.DragonService)
local EggService = require(Root.Services.EggService)
local FusionService = require(Root.Services.FusionService)
local GrowthService = require(Root.Services.GrowthService)
local MotionService = require(Root.Services.MotionService)
local MountService = require(Root.Services.MountService)
local NestService = require(Root.Services.NestService)
local PlayerService = require(Root.Services.PlayerService)
local ProfileService = require(Root.Services.ProfileService)
local RewardService = require(Root.Services.RewardService)
local WorldResult = require(Root.WorldResult)
local ZoneService = require(Root.Services.ZoneService)
local WorldBuilder = require(Root.World.WorldBuilder)
local YardBuilder = require(Root.World.YardBuilder)

Players.RespawnTime = 3
local yard, spawnLocation, yardCrystals = YardBuilder.build()
local world = WorldResult.read(yardCrystals, (WorldBuilder.build :: any)(yard))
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
local rewards = RewardService.new(players, growth)
local crystals = CrystalService.new(world.crystals, yard, function(position, zone, contributors, now)
	rewards:CrystalBroken(position, zone, contributors, now)
end)
local fusion = FusionService.new(players, crystals, rewards)
local buddies = BuddyService.new(players, crystals, fusion)
local breath = BreathService.new(players, crystals, fusion, buddies)
local mounts = MountService.new(players)
local zones = ZoneService.new(players, profiles)
local motion = MotionService.new(players, rewards, WorldBuilder.RINGS, spawnLocation.CFrame.Position)
local nests = NestService.new(players, mounts, motion, world.nests, WorldResult.nestKit(Root.World))
local dragons = DragonService.new({
	players = players,
	profiles = profiles,
	growth = growth,
	mounts = mounts,
	breath = breath,
	buddies = buddies,
})
local eggs = EggService.new(players, profiles, dragons, nests, zones)

RemoteHandlers.bind({
	players = players,
	crystals = crystals,
	fusion = fusion,
	buddies = buddies,
	breath = breath,
	growth = growth,
	mounts = mounts,
	zones = zones,
	dragons = dragons,
	eggs = eggs,
	nests = nests,
})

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
	zones:Restore(userId)
	dragons:ShowMain(userId)
	nests:Assign(userId)
	dragons:Sync(userId)
end

local function onPlayerRemoving(player: Player)
	local userId = player.UserId
	profiles:Release(userId) -- lấy số cuối cùng ngay lập tức, rồi mới yield để ghi
end

local function forget(userId: number)
	breath:RemovePlayer(userId, Workspace:GetServerTimeNow())
	buddies:RemovePlayer(userId)
	fusion:RemovePlayer(userId)
	crystals:RemovePlayer(userId)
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
	crystals:Step(now)
	fusion:Step(now)
	breath:Step(now)
	slowTimer += dt
	if slowTimer >= 0.1 then -- việc không gấp chỉ cần 10 lần mỗi giây
		slowTimer = 0
		buddies:Step(now)
		players:Step(now)
		mounts:Step()
		motion:Step(now)
		eggs:Step(now)
		profiles:Step()
	end
end)
