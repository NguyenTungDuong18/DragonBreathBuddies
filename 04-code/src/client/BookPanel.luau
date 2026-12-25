--!strict
-- BookPanel: Sổ Tay Rồng, hai trang: Loài (4 hệ x 5 độ hiếm, loài chưa gặp chỉ hiện bóng), Quái và boss.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.DBB.Config)
local Items = require(ReplicatedStorage.DBB.Balance.Items)
local Mobs = require(ReplicatedStorage.DBB.Balance.Mobs)
local Species = require(ReplicatedStorage.DBB.Species)
local Types = require(ReplicatedStorage.DBB.Types)
local AudioBridge = require(script.Parent.AudioBridge)
local DragonCard = require(script.Parent.DragonCard)
local DragonPreview = require(script.Parent.DragonPreview)
local Palette = require(script.Parent.Palette)
local PanelKit = require(script.Parent.PanelKit)
local ProfileStore = require(script.Parent.ProfileStore)
local Strings = require(script.Parent.Strings)
local UiKit = require(script.Parent.UiKit)
local Data = require(script.Parent.Ui.Data)

local C = Palette.Ui
local BookPanel = {}

local MOBS = { "MangTinh", "CuMoc", "TreGay", "TreTramDot", "MocTinh" }

local window: PanelKit.Window
local pages: { Frame } = {}
local showPage: (number) -> ()
local scroll: ScrollingFrame
local preview: DragonPreview.DragonPreview
local nameLabel: TextLabel
local infoLabel: TextLabel
local progress: UiKit.Meter
local mobPage: Frame
local pictures: { any } = {} -- quái đang dựng trong trang 2
local selected = Species.list[1].id
local page = 1

-- Xem được cả ba giai đoạn để trẻ biết rồng sẽ lớn thế nào
local stageLevel = 1
local stageButtons: { [number]: TextButton } = {}

local function refreshDetail()
	local view = ProfileStore.get()
	local info = Species.get(selected)
	if not view or not info then
		return
	end
	local known = view.discovered[selected] == true
	preview:Show(selected, stageLevel, known)
	nameLabel.Text = if known then ProfileStore.speciesName(selected) else "???"
	infoLabel.Text = `{Strings.get(info.rarity)} · {Strings.get(info.element)}\n`
		.. (if known then Strings.format("Power", info.basePower) else Strings.format("BookHint", Strings.get(info.element)))
	for level, button in stageButtons do
		button.Visible = known
		UiKit.choose(button, level == stageLevel)
	end
end

local function clearPictures()
	for _, mob in pictures do
		pcall(mob.Destroy, mob)
	end
	table.clear(pictures)
	mobPage:ClearAllChildren()
end

-- Hình quái thật trong khung nhỏ, đứng yên; không dựng được thì khung trống
local function picture(parent: Instance, kind: string, boss: boolean)
	local view = Instance.new("ViewportFrame")
	view.Size = UDim2.new(1, -4, 1, -4)
	view.SizeConstraint = Enum.SizeConstraint.RelativeYY
	view.Position = UDim2.fromOffset(6, 2)
	view.BackgroundTransparency = 1
	view.Ambient = Color3.fromRGB(190, 186, 200)
	view.LightColor = Color3.fromRGB(255, 246, 228)
	view.LightDirection = Vector3.new(-1, -1.4, 0.8)
	view.Parent = parent
	local world = Instance.new("WorldModel")
	world.Parent = view
	local camera = Instance.new("Camera")
	camera.FieldOfView = 30
	camera.Parent = view
	view.CurrentCamera = camera
	task.spawn(function()
		local ok, mob = pcall(function(): any
			local animator = (require :: any)((script.Parent :: any).Mobs[if boss then "BossAnimator" else "MobAnimator"])
			local new = animator.new(kind, world, "Light")
			new:SetPose(CFrame.identity)
			new:Update(0.1)
			return new
		end)
		if not ok then
			return
		elseif not view.Parent then -- đóng bảng trong lúc đang dựng
			pcall(mob.Destroy, mob)
			return
		end
		table.insert(pictures, mob)
		local tall = mob.height
		camera.CFrame = CFrame.lookAt(Vector3.new(tall * 0.9, tall * 0.8, -tall * 2.1), Vector3.new(0, tall * 0.5, 0))
	end)
end

-- Năm dòng: hình, tên, cấp và đồ rớt, bậc hoặc số lần đã hạ
local function showMobs(view: Types.ProfileView)
	clearPictures()
	for i, kind in MOBS do
		local mob = (Mobs :: any)[kind]
		local boss = mob.tier == "boss"
		local step = if window.wide then 98 else 58
		local row = UiKit.row(mobPage, UDim2.new(1, 0, 0, step - 6), UDim2.fromOffset(0, (i - 1) * step))
		local left = step + 8
		if boss then
			(row:FindFirstChildOfClass("UIStroke") :: UIStroke).Color = C.Gold
		end
		picture(row, kind, boss)
		local names: { string } = {}
		for _, drop in Items.mobDrops[kind] or {} do
			table.insert(names, Strings.get("Item_" .. drop.id))
		end
		if boss then
			table.insert(names, Strings.get("Seal_RenThieng"))
			table.insert(names, Strings.get("Item_NhuaThieng"))
		end
		UiKit.oneLine(UiKit.title(row, Data.mobName(kind), 20, if boss then C.Gold else C.Text, UDim2.new(1, -left - 130, 0, 26), UDim2.new(0, left, 0.5, -25)))
		local note = `{Data.levels(mob.level.min, mob.level.max)} · {Strings.format("Drops", table.concat(names, ", "))}`
		UiKit.oneLine(UiKit.label(row, note, 16, C.Dim, UDim2.new(1, -left - 126, 0, 22), UDim2.new(0, left, 0.5, 2)))
		local right = if boss then Strings.format("BossKills", view.bossKills[kind] or 0) else Strings.get(if mob.tier == "elite" then "TierElite" else "TierNormal")
		local extra = UiKit.label(row, right, 16, C.Text, UDim2.new(0, 110, 1, 0), UDim2.new(1, -122, 0, 0))
		extra.TextXAlignment = Enum.TextXAlignment.Right
	end
end

local function refresh()
	local view = ProfileStore.get()
	if not view or not PanelKit.isOpen(window) then
		return
	end
	for _, child in scroll:GetChildren() do
		if child:IsA("TextButton") then
			child:Destroy()
		end
	end
	local found = 0
	for i, info in Species.list do
		local known = view.discovered[info.id] == true
		if known then
			found += 1
		end
		local card = DragonCard.new(scroll, {
			species = info.id,
			known = known,
			caption = if known then Strings.pick(info.name) else "???",
			order = i,
		})
		card.Activated:Connect(function()
			AudioBridge.ui("Click")
			selected = info.id
			refreshDetail()
		end)
	end
	progress.text.Text = Strings.format("BookProgress", found, #Species.list)
	progress.set(found / #Species.list)
	refreshDetail()
	if page == 2 then
		showMobs(view)
	end
end

function BookPanel.init(gui: ScreenGui)
	window = PanelKit.window(gui, "BangSoTay", "BookTitle", 640, 358, 960, 560)
	for i = 1, 2 do
		pages[i] = PanelKit.page(window, i)
	end
	showPage = PanelKit.tabs(window, { "TabSpecies", "TabMobs" }, 150, pages, function(index)
		page = index
		clearPictures()
		local view = ProfileStore.get()
		if index == 2 and view then
			showMobs(view)
		end
	end)
	local body = pages[1]
	scroll = PanelKit.grid(body, Vector2.new(98, 110), 8)
	preview = DragonPreview.new(body)
	nameLabel = UiKit.title(body, "", 24, C.Text, UDim2.new(), UDim2.new())
	infoLabel = UiKit.label(body, "", 16, C.Dim, UDim2.new(), UDim2.new())
	for _, stage in Config.Growth.Stages do
		local button = UiKit.button(body, "", 17, UDim2.new(), UDim2.new(), C.Button, C.Text)
		Strings.bind(button, "Level", stage.from)
		stageButtons[stage.from] = button
		button.Activated:Connect(function()
			AudioBridge.ui("Click")
			stageLevel = stage.from
			refreshDetail()
		end)
	end
	progress = UiKit.meter(body, C.Xp, 16)
	PanelKit.arrange(window, function(wide)
		local tall = if wide then 488 else 286
		local x = if wide then 540 else 342
		local room = (if wide then 928 else 608) - x
		UiKit.place(scroll, 0, 0, x - 12, tall)
		local layout = scroll:FindFirstChildOfClass("UIGridLayout") :: UIGridLayout
		layout.CellSize = if wide then UDim2.fromOffset(96, 112) else UDim2.fromOffset(98, 110) -- bản rộng: mỗi hệ một hàng năm con
		local viewTall = tall - 170
		preview.frame.Position, preview.frame.Size = UDim2.fromOffset(x, 0), UDim2.fromOffset(room, viewTall)
		UiKit.place(nameLabel, x, viewTall + 4, room, 30)
		UiKit.place(infoLabel, x, viewTall + 34, room, 44)
		local cell = math.floor((room - 12) / 3)
		for i, stage in Config.Growth.Stages do
			UiKit.place(stageButtons[stage.from], x + (i - 1) * (cell + 6), viewTall + 82, cell, 48)
		end
		UiKit.place(progress.root, x, tall - 26, room, 24)
		if page == 2 and PanelKit.isOpen(window) then
			refresh()
		end
	end)
	mobPage = pages[2]
	window.onOpen = function()
		showPage(1)
		refresh()
	end
	window.onClose = function()
		preview:Clear()
		clearPictures()
	end
	ProfileStore.onChanged(refresh)
	Strings.onChanged(refresh)
end

function BookPanel.toggle()
	PanelKit.toggle(window)
end

function BookPanel.step(dt: number)
	if PanelKit.isOpen(window) and page == 1 then
		preview:Step(dt)
	end
end

return BookPanel
