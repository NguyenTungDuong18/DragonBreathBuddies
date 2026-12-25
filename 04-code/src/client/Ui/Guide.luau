--!strict
-- Guide: mũi tên và bong bóng ngắn trỏ vào một nút hoặc một điểm trên thế giới. Không che màn hình, bỏ qua được.
--   Guide.navigate(target): mũi tên chỉ đường tới một điểm (Vector3) hoặc một khu (id) cho tới khi tới nơi.
--   Hướng dẫn 5 phút đầu chạy tự động theo STEPS bên dưới; chỉ hiện khi không có bảng nào mở và không đang đánh.
-- Cần Guide.step(dt) mỗi khung (CombatHud.step gọi); việc nặng chạy mỗi 0,5 giây.
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Palette = require(script.Parent.Parent.Palette)
local PanelKit = require(script.Parent.Parent.PanelKit)
local ProfileStore = require(script.Parent.Parent.ProfileStore)
local Strings = require(script.Parent.Parent.Strings)
local UiKit = require(script.Parent.Parent.UiKit)
local Assign = require(script.Parent.Assign)
local Data = require(script.Parent.Data)
local Notices = require(script.Parent.Notices)
local Prefs = require(script.Parent.Prefs)
local Screen = require(script.Parent.Screen)

local Guide = {}

local ARRIVE = 18 -- tới gần hơn thế này thì thôi chỉ đường
local NAVIGATE_SECONDS = 180

local player = Players.LocalPlayer
local C = Palette.Ui
local set = Assign.set
local targets: { [string]: () -> GuiObject? } = {}
local root: Frame
local bubble: Frame
local bubbleText: TextLabel
local tail: Frame
local ring: Frame -- vòng vàng quanh nút đang được chỉ
local arrow: Frame
local arrowTip: Frame
local distance: TextLabel
local gui: ScreenGui
local navPoint: Vector3? = nil
local navUntil = 0
local current: string? = nil
local seen: { [string]: boolean } = {}
local accumulator = 0
local flags: { [string]: boolean } = {}

type Step = { id: string, key: string, target: string, when: () -> boolean, done: () -> boolean }

local function attr(name: string): number
	local value = player:GetAttribute(name)
	return if type(value) == "number" then value else 0
end

-- Năm phút đầu (06 mục 9), mỗi bước tự xong khi người chơi làm đúng việc
local function onQuest(id: string): boolean
	local profile = ProfileStore.get()
	return profile ~= nil and profile.quests.tracked == id and profile.quests.active[id] == 0
end
local function never(): boolean
	return false
end

local STEPS: { Step } = {
	{
		id = "Fusion", key = "GuideFusion", target = "Fusion",
		when = function() return onQuest("m03_fusion") end,
		done = never,
	},
	{
		id = "Whistle", key = "GuideWhistle", target = "Whistle",
		when = function() return onQuest("m05_tour") end,
		done = never,
	},
	{
		id = "Breath", key = "GuideBreath", target = "fire",
		when = function() return attr("Level") <= 3 end,
		done = function() return flags.breathed == true end,
	},
	{
		id = "Skill1", key = "GuideSkill1", target = "Skill1",
		when = function() return flags.breathed == true and attr("Level") <= 5 end,
		done = function() return attr("Skill1ReadyAt") > Workspace:GetServerTimeNow() or flags.skilled == true end,
	},
	{
		id = "Points", key = "GuidePoints", target = "Dragons",
		when = function() return Data.points() > 0 end,
		done = function() return Data.points() == 0 or flags.statsOpened == true end,
	},
	{
		id = "Map", key = "GuideMap", target = "Map",
		when = function() return attr("Level") >= 5 and flags.mapOpened ~= true end,
		done = function() return flags.mapOpened == true end,
	},
}

-- Nơi khác báo việc đã làm (mở bảng, bấm chiêu...) để bước hướng dẫn tự xong
function Guide.mark(flag: string)
	flags[flag] = true
end

function Guide.setTarget(name: string, getter: () -> GuiObject?)
	targets[name] = getter
end

local function hideBubble()
	current = nil
	bubble.Visible = false
	ring.Visible = false
end

function Guide.skip()
	if current then
		seen[current] = true
	end
	hideBubble()
end

local function placeBubble(object: GuiObject)
	local screen = gui.AbsoluteSize
	local center = object.AbsolutePosition + object.AbsoluteSize / 2
	local width, height = math.min(260, screen.X - 16), 56
	local above = center.Y > screen.Y * 0.5
	local top = object.AbsolutePosition.Y
	if above then -- đứng trên cả cụm nút đánh, không che nút nào
		for _, name in { "Skill1", "Skill2", "Fusion", "hp" } do
			top = math.min(top, Screen.item(name).y)
		end
	end
	local corner = ring:FindFirstChildOfClass("UICorner") :: UICorner
	set(corner, "CornerRadius", if object.AbsoluteSize.X > object.AbsoluteSize.Y + 1 or Screen.input() ~= "Touch" then UDim.new(0, 10) else UDim.new(1, 0))
	set(ring, "Position", UDim2.fromOffset(center.X, center.Y))
	set(ring, "Size", UDim2.fromOffset(object.AbsoluteSize.X + 14, object.AbsoluteSize.Y + 14))
	local x = math.clamp(center.X - width / 2, 8, screen.X - width - 8)
	local y = if above then top - height - 14 else object.AbsolutePosition.Y + object.AbsoluteSize.Y + 14
	set(bubble, "Size", UDim2.fromOffset(width, height))
	set(bubble, "Position", UDim2.fromOffset(x, math.clamp(y, 4, screen.Y - height - 4)))
	set(tail, "Position", UDim2.fromOffset(math.clamp(center.X - x, 16, width - 16), if above then height - 2 else 2))
end

local function showStep(step: Step, object: GuiObject)
	current = step.id
	Strings.bind(bubbleText, step.key)
	bubble.Visible = true
	ring.Visible = true
	placeBubble(object)
end

-- Chỉ đường: mũi tên bám điểm đích trên thế giới, ra mép màn hình khi điểm nằm ngoài tầm nhìn
function Guide.navigate(target: Vector3 | string)
	local point = if typeof(target) == "Vector3" then target else Data.placePosition(target :: string)
	navPoint = point
	navUntil = Workspace:GetServerTimeNow() + NAVIGATE_SECONDS
	arrow.Visible = point ~= nil
end

function Guide.clear()
	navPoint = nil
	arrow.Visible = false
end

local function updateArrow()
	local point = navPoint
	local camera = Workspace.CurrentCamera
	local character = player.Character
	local rootPart = character and character:FindFirstChild("HumanoidRootPart")
	if not point or not camera or not rootPart or not rootPart:IsA("BasePart") then
		return
	end
	local away = (point - rootPart.Position).Magnitude
	if away < ARRIVE or Workspace:GetServerTimeNow() > navUntil then
		Guide.clear()
		return
	end
	local screen = gui.AbsoluteSize
	local view, onScreen = camera:WorldToViewportPoint(point)
	local inset = if gui.IgnoreGuiInset then 0 else GuiService:GetGuiInset().Y
	local position = Vector2.new(view.X, view.Y - inset)
	local mid = screen / 2
	local rotation = 0
	if not onScreen or position.X < 40 or position.X > screen.X - 40 or position.Y < 40 or position.Y > screen.Y - 40 then
		local direction = position - mid
		if view.Z < 0 then
			direction = -direction
		end
		if direction.Magnitude < 1 then
			direction = Vector2.new(0, -1)
		end
		local unit = direction.Unit
		local scale = math.min((screen.X / 2 - 44) / math.max(math.abs(unit.X), 0.001), (screen.Y / 2 - 44) / math.max(math.abs(unit.Y), 0.001))
		position = mid + unit * scale
		rotation = math.deg(math.atan2(unit.X, -unit.Y))
	else
		rotation = 180
		position = Vector2.new(position.X, position.Y - 40)
	end
	set(arrow, "Position", UDim2.fromOffset(math.round(position.X), math.round(position.Y)))
	set(arrowTip, "Rotation", math.round(rotation))
	set(distance, "Text", Strings.format("Meters", math.round(away)))
end

local function evaluate()
	if PanelKit.anyOpen() or PanelKit.busy() or Notices.visible() or player:GetAttribute("Area") == "SanMocTinh" or Prefs.get("hideHud") == true then
		hideBubble()
		return
	end
	local profile = ProfileStore.get()
	if profile and profile.tutorial.Skipped then
		hideBubble() -- người chơi đã bấm "Bỏ hướng dẫn"
		return
	end
	for _, step in STEPS do
		local saved = seen[step.id] or (profile ~= nil and profile.tutorial[step.id] == true)
		if not saved then
			if step.done() then
				seen[step.id] = true
			elseif step.when() then
				local getter = targets[step.target]
				local object = if getter then getter() else nil
				if object and object.Visible and object.AbsoluteSize.X > 0 then
					if current ~= step.id then
						showStep(step, object)
					else
						placeBubble(object)
					end
					return
				end
			end
		end
	end
	hideBubble()
end

-- active = false (đang ngất, đang chọn trứng...): cất bong bóng ngay
function Guide.step(dt: number, active: boolean)
	if not active then
		if current then
			hideBubble()
		end
		return
	end
	if navPoint then
		updateArrow()
	end
	accumulator += dt
	if accumulator >= 0.5 then
		accumulator = 0
		evaluate()
	end
end

function Guide.init(screenGui: ScreenGui)
	if root then
		return
	end
	gui = screenGui
	root = Instance.new("Frame")
	root.Name = "HuongDan"
	root.BackgroundTransparency = 1
	root.Size = UDim2.fromScale(1, 1)
	root.ZIndex = 9
	root.Parent = gui
	bubble = UiKit.frame(root, UDim2.fromOffset(240, 56), UDim2.new(), C.Panel, UiKit.RADIUS)
	bubble.Visible = false
	UiKit.stroke(bubble, C.Gold, 2)
	ring = UiKit.ring(root, 60, UDim2.new(), C.Gold, 4)
	ring.Visible = false
	tail = UiKit.frame(bubble, UDim2.fromOffset(16, 16), UDim2.new(), C.Panel, 2)
	tail.AnchorPoint = Vector2.new(0.5, 0.5)
	tail.Rotation = 45
	tail.ZIndex = 0
	UiKit.stroke(tail, C.Gold, 2)
	bubbleText = UiKit.label(bubble, "", 16, C.Text, UDim2.new(1, -66, 1, -8), UDim2.fromOffset(8, 4))
	bubbleText.ZIndex = 3
	local skip = UiKit.button(bubble, "×", 24, UDim2.fromOffset(48, 48), UDim2.new(1, -52, 0, 4), C.Button, C.Text)
	skip.ZIndex = 3
	skip.Activated:Connect(Guide.skip)
	-- Mũi tên chỉ đường: tròn nhỏ, mũi nhọn xoay theo hướng, số mét bên dưới
	arrow = Instance.new("Frame")
	arrow.Name = "MuiTen"
	arrow.AnchorPoint = Vector2.new(0.5, 0.5)
	arrow.Size = UDim2.fromOffset(52, 52)
	arrow.BackgroundTransparency = 1
	arrow.Visible = false
	arrow.Parent = root
	arrowTip = Instance.new("Frame")
	arrowTip.AnchorPoint = Vector2.new(0.5, 0.5)
	arrowTip.Position = UDim2.fromScale(0.5, 0.5)
	arrowTip.Size = UDim2.fromScale(1, 1)
	arrowTip.BackgroundTransparency = 1
	arrowTip.Parent = arrow
	local tip = UiKit.icon(arrowTip, "Down", 0, UDim2.new()) -- hình chỉ xuống, lật lại cho hướng 0 độ là lên
	tip.Size = UDim2.fromScale(1, 1)
	tip.Rotation = 180
	tip.ImageColor3 = C.Gold
	distance = UiKit.label(arrow, "", 16, C.Text, UDim2.fromOffset(80, 20), UDim2.new(0.5, -40, 1, -2))
	UiKit.outline(distance, 1.5)
	targets.Dragons = function()
		local ok, menu = pcall(require, script.Parent.Parent.MenuBar)
		return if ok then (menu :: any).button("Dragons") else nil
	end
	targets.Map = function()
		local ok, menu = pcall(require, script.Parent.Parent.MenuBar)
		return if ok then (menu :: any).button("Map") else nil
	end
	if not Prefs.reduced() then
		TweenService:Create(arrow, TweenInfo.new(0.5, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), { Size = UDim2.fromOffset(60, 60) }):Play()
	end
end

return Guide
