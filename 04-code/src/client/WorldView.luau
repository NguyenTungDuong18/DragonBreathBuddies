--!strict
-- WorldView: điều phối phần nhìn của thế giới: cảnh vật (World/Scenery), cử động (World/Ambience), ánh sáng động,
-- vòng sáng kế tiếp nổi bật hơn, và màn sương cửa động tan với người đã mở vùng.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local ZoneRules = require(ReplicatedStorage.DBB.ZoneRules)
local Bursts = require(script.Parent.Bursts)
local Applier = require(script.Parent.Quality.Applier)
local Settings = require(script.Parent.Settings)
local Ambience = require(script.Parent.World.Ambience)
local CaveLight = require(script.Parent.World.CaveLight)
local NestDress = require(script.Parent.World.NestDress)
local TerraceDress = require(script.Parent.World.TerraceDress)
local Scenery = require(script.Parent.World.Scenery)

local WorldView = {}

local player = Players.LocalPlayer
local NEXT, REST = Color3.fromRGB(255, 176, 46), Color3.fromRGB(196, 178, 140)
local rings: { [number]: { segments: { BasePart }, center: Vector3 } } = {}
local shownNext, shownRiding = -1, false
local scanTimer = 0
local puffs: { Part } = {} -- mây hiện ra ngay chỗ người chơi chạm vào tường
local mist = 0
local clock = 0
local started = false

local bamboo: any = nil -- World/BambooDress của đội Rừng; thiếu thì bỏ qua

-- Gọi hàm của module tùy chọn, lỗi cũng không làm hỏng vòng lặp chính
local function optional(name: string, ...: any)
	local fn = bamboo and bamboo[name]
	if type(fn) == "function" then
		local ok, err = pcall(fn, ...)
		if not ok then
			warn("[DBB] BambooDress." .. name .. ": " .. tostring(err))
			bamboo = nil
		end
	end
end

-- Dựng cảnh ở nền sau khi vòng lặp đã chạy, để giao diện và rồng hiện trước
local function start()
	started = true
	task.spawn(function()
		task.wait(0.3)
		local module = script.Parent.World:FindFirstChild("BambooDress")
		local loaded, result = pcall(require :: any, module)
		bamboo = if loaded and type(result) == "table" then result else nil
		Applier.init(bamboo) -- cài đặt hình ảnh có hiệu lực trước khi dựng
		local level = Settings.quality()
		local ok, err = pcall(function()
			Scenery.build()
			Ambience.build()
			NestDress.buildEggs(level)
			TerraceDress.build(Workspace.CurrentCamera and Workspace.CurrentCamera.CFrame.Position)
			optional("build", Settings.level())
		end)
		if not ok then
			warn("[DBB] Cảnh vật dựng dở: " .. tostring(err))
		end
	end)
end

local function scan()
	local world = Workspace:FindFirstChild("DBBWorld")
	if not world then
		return
	end
	for _, item in world:GetChildren() do
		local index = item:GetAttribute("Index")
		local center = item:GetAttribute("Center")
		if type(index) == "number" and typeof(center) == "Vector3" and not rings[index] then
			local segments: { BasePart } = {}
			for _, child in item:GetChildren() do
				if child:IsA("BasePart") then
					table.insert(segments, child)
				end
			end
			if #segments > 0 then
				rings[index] = { segments = segments, center = center }
				shownNext = -1 -- tô lại màu
			end
		end
		local zoneId = item:GetAttribute("ZoneId")
		if type(zoneId) == "string" and player:GetAttribute("Zone_" .. zoneId) == true and item:GetAttribute("Opened") ~= true then
			item:SetAttribute("Opened", true)
			for _, cloud in item:GetChildren() do
				if cloud:IsA("BasePart") then
					cloud.Transparency = 1
				end
			end
		end
	end
end

local function stepMist(dt: number, zone: ZoneRules.Zone?, position: Vector3?)
	mist += ((if zone and position then 1 else 0) - mist) * (1 - math.exp(-4 * dt))
	if mist < 0.01 and not zone then
		for _, puff in puffs do
			puff.Parent = nil
		end
		return
	end
	if not zone or not position then
		for _, puff in puffs do
			puff.Transparency = 1 - mist * 0.75
		end
		return
	end
	local x, z = math.clamp(position.X, zone.minX, zone.maxX), math.clamp(position.Z, zone.minZ, zone.maxZ)
	for i = 1, 9 do
		local puff = puffs[i]
		if not puff then
			puff = Bursts.block("MayGan", Vector3.one, Color3.fromRGB(250, 252, 255))
			puff.Shape = Enum.PartType.Ball
			puff.Anchored = true
			puffs[i] = puff
		end
		local column, row = (i - 1) % 3 - 1, math.floor((i - 1) / 3) - 1
		local size = 24 + (i * 7 % 5) * 2.5
		local drift = Vector3.new(math.sin(clock * 0.5 + i) * 2, math.cos(clock * 0.6 + i * 2) * 1.5, 0)
		puff.Size = Vector3.one * size
		puff.CFrame = CFrame.new(Vector3.new(x + column * 19, position.Y + row * 16, z - 14) + drift)
		puff.Transparency = 1 - mist * 0.75
		puff.Parent = Workspace
	end
end

function WorldView.step(dt: number, riding: boolean, zone: ZoneRules.Zone?, position: Vector3?)
	if not started then
		start()
	end
	stepMist(dt, zone, position)
	clock += dt
	local camera = Workspace.CurrentCamera
	local eye = if camera then camera.CFrame.Position else position or Vector3.zero
	Settings.step(dt)
	Applier.step()
	CaveLight.step(dt, eye, Settings.level())
	Scenery.step(eye)
	optional("step", dt, eye)
	Ambience.step(clock, eye, CaveLight.amount())
	NestDress.step(dt, clock, eye)
	scanTimer -= dt
	if scanTimer <= 0 then
		scanTimer = 1
		scan()
	end
	local nextRing = (player:GetAttribute("RingNext") :: number?) or 1
	if nextRing ~= shownNext or riding ~= shownRiding then
		local passed = rings[shownNext]
		if passed and riding and shownRiding and nextRing ~= 1 then
			Bursts.sparkle(passed.center, NEXT, 24, 30)
		end
		shownNext, shownRiding = nextRing, riding
		for index, ring in rings do
			local active = riding and index == nextRing
			for _, segment in ring.segments do
				segment.Color = if active then NEXT else REST
				segment.Transparency = if active then 0 elseif riding then 0.45 else 0.7
			end
		end
	end
	local current = rings[nextRing]
	if current and riding then
		local glow = 0.12 + 0.12 * math.sin(clock * 5)
		for _, segment in current.segments do
			segment.Transparency = glow
		end
	end
end

return WorldView
