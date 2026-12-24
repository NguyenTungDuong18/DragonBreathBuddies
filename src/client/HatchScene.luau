--!strict
-- HatchScene: cảnh nở trứng. Trứng rung ba lần, mỗi lần một vết nứt sáng màu độ hiếm hơn, rồi vỡ bung và rồng con hiện ra.
-- Kết quả đã do server quyết định từ trước; đây chỉ là phần trình diễn nên bỏ qua lúc nào cũng được.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Remotes = require(ReplicatedStorage.DBB.Remotes)
local Species = require(ReplicatedStorage.DBB.Species)
local Types = require(ReplicatedStorage.DBB.Types)
local AudioBridge = require(script.Parent.AudioBridge)
local Bursts = require(script.Parent.Bursts)
local DragonCard = require(script.Parent.DragonCard)
local DragonFactory = require(script.Parent.DragonFactory)
local OptionalModules = require(script.Parent.OptionalModules)
local Palette = require(script.Parent.Palette)
local RideCamera = require(script.Parent.RideCamera)
local Settings = require(script.Parent.Settings)
local Strings = require(script.Parent.Strings)
local UiKit = require(script.Parent.UiKit)

local HatchScene = {}

type Scene = {
	payload: Types.Hatched,
	mine: boolean,
	t: number,
	pose: CFrame, -- đáy trứng, quay mặt về phía chủ
	egg: any,
	baby: any,
	cracks: number,
	opened: boolean,
	carded: boolean,
	closed: boolean,
}

local player = Players.LocalPlayer
local CRACK_AT = { 0.9, 1.9, 2.9 }
local OPEN_AT, CARD_AT = 3.8, 4.9
local OTHERS_LEAVE = 8 -- rồng con của người khác đứng thêm chút rồi thôi
local MINE_LEAVE = 25
local SEE_DISTANCE = 160
local TOP_RANK = 4

local screen: ScreenGui
local folder: Folder
local scenes: { Scene } = {}
local card: Frame? = nil
local skipButton: TextButton
local eggView: any = nil
local hatchFx: any = nil

function HatchScene.init(gui: ScreenGui)
	screen = gui
	folder = Instance.new("Folder")
	folder.Name = "DBBHatch"
	folder.Parent = Workspace
	skipButton = UiKit.button(gui, Strings.get("Skip"), 20, UDim2.fromOffset(130, 52), UDim2.new(1, -20, 1, -20), Palette.Cream, Palette.Brown)
	skipButton.Name = "NutBoQua"
	skipButton.AnchorPoint = Vector2.new(1, 1)
	skipButton.Visible = false
	skipButton.Activated:Connect(function()
		for _, scene in scenes do
			if scene.mine and scene.t < CARD_AT then
				scene.t = CARD_AT -- step chạy bù mọi mốc còn lại trong một khung hình
			end
		end
	end)
end

-- Có yield
function HatchScene.load(root: Instance)
	eggView = OptionalModules.load(root:FindFirstChild("Species"), "EggView", "new")
	hatchFx = OptionalModules.load(root:FindFirstChild("Vfx"), "HatchFx", "burst")
end

local function options(): { quality: string, reduced: boolean }
	return { quality = Settings.quality(), reduced = Settings.reduced() }
end

local function fx(name: string, ...: any)
	if hatchFx and type(hatchFx[name]) == "function" then
		local ok, err = pcall(hatchFx[name], ...)
		if not ok then
			warn(`[DBB] HatchFx.{name} lỗi: {err}`)
		end
	end
end

-- Dựng sẵn mesh hiệu ứng của hệ này khi người chơi đang ngắm bảng trứng, để lúc nở không bị khựng
function HatchScene.preload(element: string)
	task.spawn(function()
		fx("preload", element)
	end)
end

-- Trứng tạm bằng khối tròn, có đủ hàm của EggView
local function simpleEgg(element: string): any
	local colors = Palette.of(element)
	local shell = Bursts.block("TrungTam", Vector3.new(2.6, 3.4, 2.6), colors.light)
	shell.Anchored = true
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Sphere
	mesh.Parent = shell
	shell.Parent = folder
	local egg = { base = CFrame.identity, shake = 0, clock = 0 }
	function egg.SetPose(self: any, cf: CFrame)
		self.base = cf
	end
	function egg.SetCrack(_: any, step: number)
		shell.Color = colors.light:Lerp(colors.core, step / 3)
	end
	function egg.Wobble(self: any, strength: number)
		self.shake = strength
	end
	function egg.Glow(_: any, color: Color3, amount: number)
		shell.Color = colors.light:Lerp(color, amount * 0.7)
	end
	function egg.Open(_: any)
		shell.Transparency = 1
	end
	function egg.Update(self: any, dt: number)
		self.clock += dt
		self.shake *= math.exp(-3 * dt)
		shell.CFrame = self.base * CFrame.Angles(0, 0, math.sin(self.clock * 22) * 0.25 * self.shake) * CFrame.new(0, 1.7, 0)
	end
	function egg.Destroy(_: any)
		shell:Destroy()
	end
	return egg
end

local function eggCall(scene: Scene, method: string, ...: any)
	local egg = scene.egg
	if egg and type(egg[method]) == "function" then
		local ok, err = pcall(egg[method], egg, ...)
		if not ok then
			warn(`[DBB] EggView.{method} lỗi, dùng trứng tạm: {err}`)
			pcall(egg.Destroy, egg)
			scene.egg = if scene.opened then nil else simpleEgg(scene.payload.element)
			if scene.egg then
				scene.egg:SetPose(scene.pose)
			end
		end
	end
end

local function removeBaby(scene: Scene)
	if scene.baby then
		pcall(scene.baby.Destroy, scene.baby)
		scene.baby = nil
	end
end

local function finish(scene: Scene)
	if scene.closed then
		return
	end
	scene.closed = true
	removeBaby(scene)
	eggCall(scene, "Destroy")
	scene.egg = nil
	if scene.mine then
		skipButton.Visible = false
		if card then
			card:Destroy()
			card = nil
		end
	end
end

local function choose(scene: Scene)
	AudioBridge.ui("Click")
	Remotes.get("SelectDragon"):FireServer(scene.payload.dragonId)
	finish(scene)
end

local function showCard(scene: Scene)
	local payload = scene.payload
	local info = Species.get(payload.species) :: Species.Info
	local frame = UiKit.frame(screen, UDim2.fromOffset(420, 172), UDim2.new(0.5, 0, 1, -16), Palette.Cream, 22)
	frame.Name = "TheNoTrung"
	frame.AnchorPoint = Vector2.new(0.5, 1)
	frame.Active = true
	DragonCard.paint(UiKit.stroke(frame, Color3.new(1, 1, 1), 7), payload.rarity)
	card = frame
	local ribbon = UiKit.frame(frame, UDim2.fromOffset(190, 34), UDim2.new(0.5, -95, 0, -18), Color3.new(1, 1, 1), 12)
	DragonCard.paint(ribbon, payload.rarity)
	UiKit.stroke(ribbon, Palette.Brown, 3)
	UiKit.label(ribbon, Strings.get(payload.rarity), 20, Palette.Brown, UDim2.fromScale(1, 1), UDim2.new())
	UiKit.icon(frame, payload.element :: UiKit.Icon, 44, UDim2.fromOffset(18, 28))
	UiKit.label(frame, Strings.pick(info.name), 32, Palette.Brown, UDim2.new(1, -140, 0, 44), UDim2.fromOffset(70, 26))
	DragonCard.pips(frame, payload.rarity, 11, UDim2.new(0.5, 0, 0, 80))
	if payload.isNew then
		local tag = UiKit.frame(frame, UDim2.fromOffset(72, 32), UDim2.new(1, -78, 0, 12), Palette.Heart, 10)
		tag.Rotation = 8
		UiKit.label(tag, Strings.get("New"), 20, Palette.Cream, UDim2.fromScale(1, 1), UDim2.new())
	end
	if payload.isFirst then
		local go = UiKit.button(frame, Strings.get("FirstGo"), 24, UDim2.new(1, -40, 0, 56), UDim2.fromOffset(20, 100), Palette.Gold, Palette.Brown)
		go.Name = "DiThoi"
		go.Activated:Connect(function()
			choose(scene)
		end)
		return
	end
	local later = UiKit.button(frame, Strings.get("Later"), 20, UDim2.fromOffset(120, 56), UDim2.fromOffset(20, 100), Palette.Sand, Palette.Brown)
	later.Name = "DeSau"
	later.Activated:Connect(function()
		AudioBridge.ui("Close")
		finish(scene)
	end)
	local main = UiKit.button(frame, Strings.get("MakeMain"), 20, UDim2.fromOffset(248, 56), UDim2.fromOffset(152, 100), Palette.Gold, Palette.Brown)
	main.Name = "ChonChinh"
	main.Activated:Connect(function()
		choose(scene)
	end)
end

local function addBaby(scene: Scene)
	local payload = scene.payload
	-- Dựng mesh có thể mất vài khung hình nên chạy riêng
	task.spawn(function()
		local ok, baby = pcall(DragonFactory.new :: any, payload.element, "Baby", folder, Settings.quality(), payload.species)
		if not ok or not baby then
			return
		elseif scene.closed then
			pcall(baby.Destroy, baby)
			return
		end
		baby:SetTarget(if scene.mine then scene.pose * CFrame.Angles(0, 4.3, 0) else scene.pose)
		-- Trạng thái "Hatch" (ngáp, giũ mình) chỉ có ở animator mới
		local hasHatch = type(baby.weight) == "table" and baby.weight.Hatch ~= nil
		baby:SetState(if hasHatch then "Hatch" else "Happy")
		scene.baby = baby
	end)
end

function HatchScene.play(payload: Types.Hatched)
	local mine = payload.userId == player.UserId
	local camera = Workspace.CurrentCamera
	local far = not camera or (camera.CFrame.Position - payload.position).Magnitude > SEE_DISTANCE
	if not mine and far then
		-- Ở xa vẫn thấy cột sáng của rồng rất hiếm
		if Species.rank(payload.rarity) >= TOP_RANK then
			task.delay(OPEN_AT, function()
				fx("pillar", payload.position, payload.rarity, options())
			end)
		end
		return
	end
	if mine then
		for _, scene in scenes do
			if scene.mine then
				finish(scene) -- ấp liên tiếp: cảnh cũ nhường chỗ
			end
		end
	end
	local owner = Players:GetPlayerByUserId(payload.userId)
	local root = owner and owner.Character and owner.Character:FindFirstChild("HumanoidRootPart")
	local toOwner = if root and root:IsA("BasePart") then root.Position - payload.position else Vector3.zAxis
	local flat = Vector3.new(toOwner.X, 0, toOwner.Z)
	flat = if flat.Magnitude > 0.1 then flat.Unit else Vector3.zAxis
	local scene: Scene = {
		payload = payload,
		mine = mine,
		t = 0,
		pose = CFrame.lookAt(payload.position, payload.position + flat),
		egg = nil,
		baby = nil,
		cracks = 0,
		opened = false,
		carded = false,
		closed = false,
	}
	if eggView then
		-- Không truyền độ hiếm: trứng nhìn từ ngoài phải giống nhau, màu chỉ lộ dần qua vết nứt
		local ok, egg = pcall(eggView.new, payload.element, nil, folder, Settings.quality())
		if ok then
			scene.egg = egg
		else
			warn("[DBB] EggView lỗi, dùng trứng tạm: " .. tostring(egg))
		end
	end
	scene.egg = scene.egg or simpleEgg(payload.element)
	eggCall(scene, "SetPose", scene.pose)
	table.insert(scenes, scene)
	if mine then
		skipButton.Visible = not payload.isFirst
		pcall(RideCamera.showCloseUp, function(): Vector3
			return payload.position
		end, OPEN_AT + MINE_LEAVE, CFrame.Angles(0, 0.7, 0) * -flat, 11, function(): boolean
			-- cất cảnh, hoặc người chơi bỏ đi thì trả camera
			local character = player.Character
			local near = character ~= nil and (character:GetPivot().Position - payload.position).Magnitude < 14
			return not scene.closed and near
		end)
	end
end

local function advance(scene: Scene, dt: number)
	local payload = scene.payload
	local color = Species.rarityColor[payload.rarity]
	scene.t += dt
	while scene.cracks < 3 and scene.t >= CRACK_AT[scene.cracks + 1] do
		scene.cracks += 1
		local step = scene.cracks
		eggCall(scene, "Wobble", 0.4 + step * 0.2)
		eggCall(scene, "SetCrack", step)
		eggCall(scene, "Glow", color, step / 3)
		fx("crack", scene.pose, payload.element, payload.rarity, step, options())
	end
	if not scene.opened and scene.t >= OPEN_AT then
		eggCall(scene, "Open")
		scene.opened = true
		addBaby(scene)
		if hatchFx then
			fx("burst", scene.pose, payload.element, payload.rarity, options())
		else
			Bursts.ring(payload.position + Vector3.new(0, 0.4, 0), color, 9, 0.7)
			Bursts.sparkle(payload.position + Vector3.new(0, 2, 0), color, if Settings.reduced() then 12 else 40, 24)
		end
		if Species.rank(payload.rarity) >= TOP_RANK then
			fx("pillar", payload.position, payload.rarity, options())
		end
	end
	if scene.mine and not scene.carded and scene.t >= CARD_AT then
		scene.carded = true
		skipButton.Visible = false
		showCard(scene)
	end
	eggCall(scene, "Update", dt)
	if scene.baby then
		local ok = pcall(scene.baby.Update, scene.baby, dt)
		if not ok then
			removeBaby(scene)
		end
	end
	-- Trứng đầu tiên: hết giờ thì server tự cho rồng ra đi theo, khi đó cất rồng của cảnh này
	local followed = scene.mine and payload.isFirst and scene.opened and player:GetAttribute("Element") ~= nil
	if followed or scene.t > OPEN_AT + (if scene.mine then MINE_LEAVE else OTHERS_LEAVE) then
		finish(scene)
	end
end

-- Đang xem trứng của mình nở (Hud ẩn bớt nút)
function HatchScene.isPlaying(): boolean
	for _, scene in scenes do
		if scene.mine and not scene.closed then
			return true
		end
	end
	return false
end

function HatchScene.step(dt: number)
	for i = #scenes, 1, -1 do
		local scene = scenes[i]
		if not scene.closed then
			advance(scene, dt)
		end
		if scene.closed then
			table.remove(scenes, i)
		end
	end
end

return HatchScene
