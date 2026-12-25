--!strict
-- WorldView: điều phối phần nhìn của thế giới: cảnh vật (World/Scenery), cử động (World/Ambience), ánh sáng động,
-- vòng sáng kế tiếp nổi bật hơn.
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")

local Bursts = require(script.Parent.Bursts)
local Applier = require(script.Parent.Quality.Applier)
local Settings = require(script.Parent.Settings)
local Aim = require(script.Parent.Combat.Aim)
local MobView = require(script.Parent.Combat.MobView)
local Ambience = require(script.Parent.World.Ambience)
local IsleGates = require(script.Parent.World.IsleGates)
local LightRig = require(script.Parent.World.LightRig)
local NestDress = require(script.Parent.World.NestDress)
local SeaView = require(script.Parent.World.SeaView)
local TerraceDress = require(script.Parent.World.TerraceDress)
local Scenery = require(script.Parent.World.Scenery)

local WorldView = {}

local player = Players.LocalPlayer
local NEXT, REST = Color3.fromRGB(255, 176, 46), Color3.fromRGB(196, 178, 140)
local rings: { [number]: { segments: { BasePart }, center: Vector3 } } = {}
local shownNext, shownRiding = -1, false
local scanTimer = 0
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
		local ok, err = pcall(function()
			Scenery.build()
			Ambience.build()
			NestDress.build()
			IsleGates.build()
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
	end
end

function WorldView.step(dt: number, riding: boolean, position: Vector3?)
	if not started then
		start()
	end
	clock += dt
	local camera = Workspace.CurrentCamera
	local eye = if camera then camera.CFrame.Position else position or Vector3.zero
	Settings.step(dt, not Scenery.settled())
	Applier.step()
	LightRig.step(dt, eye, Settings.level())
	Scenery.step(eye)
	TerraceDress.step(eye, Settings.get("viewDistance"))
	local aimed = Aim.target()
	optional("step", dt, eye, if aimed then MobView.positionOf(aimed) else nil)
	SeaView.step(dt, eye, position, riding)
	Ambience.step(clock, eye, LightRig.amount())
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
