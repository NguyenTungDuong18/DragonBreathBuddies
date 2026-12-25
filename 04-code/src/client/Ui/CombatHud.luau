--!strict
-- CombatHud: màn hình lúc đánh. Máu, mana, kinh nghiệm, bốn ô chiêu, chân dung rồng chính và rồng phụ.
-- Bàn phím, tay cầm: thanh ô vuông nằm ngang giữa dưới. Cảm ứng: cụm nút tròn dưới ngón cái phải.
-- Mỗi khung chỉ gán thuộc tính đã đổi (Assign.set). Vị trí lấy từ Screen (Layout), không đặt tay ở đây.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.DBB.Config)
local Quests = require(ReplicatedStorage.DBB.Balance.Quests)
local Skills = require(ReplicatedStorage.DBB.Balance.Skills)
local Species = require(ReplicatedStorage.DBB.Species)
local AudioBridge = require(script.Parent.Parent.AudioBridge)
local DragonCard = require(script.Parent.Parent.DragonCard)
local Palette = require(script.Parent.Parent.Palette)
local PanelKit = require(script.Parent.Parent.PanelKit)
local ProfileStore = require(script.Parent.Parent.ProfileStore)
local Strings = require(script.Parent.Parent.Strings)
local UiKit = require(script.Parent.Parent.UiKit)
local Assign = require(script.Parent.Assign)
local Data = require(script.Parent.Data)
local Guide = require(script.Parent.Guide)
local Icons = require(script.Parent.Icons)
local Moment = require(script.Parent.Moment)
local Net = require(script.Parent.Net)
local Notices = require(script.Parent.Notices)
local Prefs = require(script.Parent.Prefs)
local Screen = require(script.Parent.Screen)

local CombatHud = {}

export type View = { hp: number?, hpMax: number?, mana: number?, manaMax: number?, targetId: string?, down: boolean?, active: boolean?, riding: boolean?, mounting: boolean?, breath: { phase: string, ratio: number }?, needMount: boolean? }

local player = Players.LocalPlayer
local set = Assign.set

local C = Palette.Ui
local SKILLS: { [string]: { string } } = {
	Fire = { "FireBall", "FireCoil" },
	Wind = { "WindBlade", "WindVortex" },
	Ice = { "IceLance", "IceGarden" },
	Storm = { "StormChain", "StormStep" },
}
local ACTIONS = { "Breath", "Skill1", "Skill2", "Fusion" }
local READY_ATTR: { [string]: string } = { Breath = "BreathReadyAt", Skill1 = "Skill1ReadyAt", Skill2 = "Skill2ReadyAt", Fusion = "FusionReadyAt" }
local NAME_OF: { [string]: string } = { Breath = "NutPhun", Skill1 = "Skill1", Skill2 = "Skill2", Fusion = "Fusion" }
local COOLING, LACKING, LOCKED = Color3.fromRGB(205, 205, 205), Color3.fromRGB(96, 122, 168), Color3.fromRGB(70, 74, 78)
local XP_HOLD = 0.3 -- phần vừa nhận sáng lên chừng này rồi thanh mới chạy đầy
local MOMENT_SECONDS = 1.4

type Slot = {
	name: string,
	button: TextButton,
	press: UIScale,
	icon: ImageLabel,
	iconKey: string,
	corners: { UICorner },
	sweep: (number) -> (),
	seconds: TextLabel,
	manaBadge: GuiObject,
	lock: GuiObject,
	chip: TextLabel,
	stroke: UIStroke,
	cooling: boolean,
}

local root: GuiObject
local tray: Frame
local slots: { [string]: Slot } = {}
local fuel: Frame -- hơi còn lại, vạch ở đáy ô Phun
local meBox: Frame
local portraitStroke: UIStroke
local portrait: ImageLabel
local nameLabel: TextLabel
local levelLabel: TextLabel
local rarityLabel: TextLabel
local hpMeter: UiKit.Meter
local manaMeter: UiKit.Meter
local partnerBox: Frame
local partnerFace: ImageLabel
local partnerLevel: TextLabel
local xpBar: Frame
local xpFill: Frame
local xpGlow: Frame -- phần vừa nhận, sáng lên trước khi thanh chạy tới
local xpLevel: TextLabel
local xpText: TextLabel
local mountHint: Frame
local combatModule: any = nil
local held: { [InputObject]: string } = {}
local heldMouse: string? = nil
local lastHp = -1
local hurtUntil = 0
local shownElement, shownSpecies, shownPartner = "", "", ""
local xpShown, xpGoal, xpHold = -1, -1, 0 -- tính bằng "cấp": 12,4 = cấp 12, được 40%
local lastTick = 0
local holdingBreath = false

-- Gọi hàm của Combat; Combat chưa có hoặc lỗi thì trả nil, HUD vẫn chạy
local function combatCall(name: string, ...: any): any
	local module = combatModule
	if module == nil then
		return nil
	end
	local ok, result = pcall(module[name], ...)
	return if ok then result else nil
end

local function loadCombat()
	local folder = script.Parent.Parent:FindFirstChild("Combat")
	local module = folder and folder:FindFirstChild("Combat")
	if module and module:IsA("ModuleScript") then
		local ok, result = pcall(require, module)
		if ok then
			combatModule = result
		else
			warn("[DBB] CombatHud không nạp được Combat: " .. tostring(result))
		end
	end
end

local function press(action: string)
	combatCall("press", action)
end

local function release(action: string)
	combatCall("release", action)
end

local function attr(name: string, default: number): number
	local value = player:GetAttribute(name)
	return if type(value) == "number" then value else default
end

-- Ghép ngón tay với nút: nhiều ngón cùng lúc (giữ phun, bấm chiêu) mỗi ngón một nút
local function wire(button: TextButton, action: string, scale: UIScale)
	button.InputBegan:Connect(function(input: InputObject)
		local kind = input.UserInputType
		if kind == Enum.UserInputType.Touch then
			if held[input] then
				return
			end
			held[input] = action
		elseif kind == Enum.UserInputType.MouseButton1 then
			heldMouse = action
		else
			return
		end
		scale.Scale = 0.92
		press(action)
	end)
end

local function buildSlot(action: string): Slot
	local button = Instance.new("TextButton")
	button.Name = NAME_OF[action]
	button.Text = ""
	button.AutoButtonColor = false
	button.Selectable = false
	button.BackgroundColor3 = C.Ink
	button.BackgroundTransparency = 0.15
	button.BorderSizePixel = 0
	button.Visible = false
	button.Parent = root
	local corners = { UiKit.corner(button, UiKit.RADIUS) }
	local stroke = UiKit.stroke(button, C.Bronze, 2)
	local scale = Instance.new("UIScale")
	scale.Parent = button
	local icon = UiKit.iconFill(button, "Lock", 2)
	table.insert(corners, UiKit.corner(icon, 4))
	local sweep, discs = UiKit.radial(button, C.Ink, 0.32, 4)
	for _, corner in discs do
		table.insert(corners, corner)
	end
	local seconds = UiKit.title(button, "", 26, C.Text, UDim2.fromScale(1, 1), UDim2.new())
	seconds.ZIndex = 5
	seconds.TextWrapped = false
	UiKit.outline(seconds, 2)
	-- Thiếu mana: giọt nước ở góc, hình khác hẳn trạng thái thường
	local badge = UiKit.icon(button, "Mana", 24, UDim2.new(1, -2, 1, -2), Vector2.new(1, 1))
	badge.ZIndex = 7
	badge.Visible = false
	-- Chưa mở: ổ khóa và cấp cần đạt
	local lock = UiKit.group(button, UDim2.fromScale(1, 1), UDim2.new())
	lock.Name = "Khoa"
	lock.ZIndex = 6
	lock.Visible = false
	UiKit.icon(lock, "Lock", 32, UDim2.new(0.5, 0, 0.5, -8), Vector2.new(0.5, 0.5))
	local need = UiKit.label(lock, "", 16, C.Text, UDim2.new(1, 0, 0, 18), UDim2.new(0, 0, 1, -20))
	need.Name = "Can"
	Strings.bind(need, "Level", Quests.fusion.minLevel)
	UiKit.outline(need, 1.5)
	local chip = UiKit.keyChip(button)
	local slot: Slot = {
		name = action, button = button, press = scale, icon = icon, iconKey = "", corners = corners, sweep = sweep, seconds = seconds,
		manaBadge = badge, lock = lock, chip = chip, stroke = stroke, cooling = false,
	}
	wire(button, action, scale)
	return slot
end

local function face(parent: Instance, at: number, size: number): (Frame, ImageLabel, UIStroke)
	local frame = UiKit.frame(parent, UDim2.fromOffset(size, size), UDim2.fromOffset(at, at), C.Ink, UiKit.RADIUS)
	local image = UiKit.iconFill(frame, "FireCommon", 2)
	UiKit.corner(image, 4)
	return frame, image, UiKit.stroke(frame, C.Bronze, 2)
end

local function buildMe()
	meBox = UiKit.group(root, UDim2.new(), UDim2.new())
	meBox.Name = "Toi"
	local frame: Frame
	frame, portrait, portraitStroke = face(meBox, 0, 0)
	frame.Size = UDim2.fromScale(1, 1)
	levelLabel = UiKit.title(meBox, "1", 17, C.Ink, UDim2.fromOffset(30, 20), UDim2.new(1, -24, 1, -14))
	levelLabel.BackgroundColor3 = C.Gold
	levelLabel.BackgroundTransparency = 0
	levelLabel.ZIndex = 4
	UiKit.corner(levelLabel, 4)
	nameLabel = UiKit.oneLine(UiKit.title(root, "", 24, C.Text, UDim2.new(), UDim2.new()))
	nameLabel.Name = "TenRong"
	UiKit.outline(nameLabel, 2)
	rarityLabel = UiKit.oneLine(UiKit.label(nameLabel, "", 16, C.Dim, UDim2.new(1, 0, 0, 20), UDim2.fromOffset(0, 34)))
	UiKit.outline(rarityLabel, 1.5)
	hpMeter = UiKit.meter(root, C.Hp, 17)
	manaMeter = UiKit.meter(root, C.Mana, 16)
	hpMeter.root.Name, manaMeter.root.Name = "Mau", "Mana"
	for meter, name in { [hpMeter] = "Heart", [manaMeter] = "Mana" } :: { [UiKit.Meter]: string } do
		local sign = UiKit.icon(meter.root, name, 24, UDim2.new(0, 2, 0.5, 0), Vector2.new(0, 0.5))
		sign.ZIndex = 6
	end
	partnerBox = UiKit.group(root, UDim2.new(), UDim2.new())
	partnerBox.Name = "RongPhu"
	local small: Frame
	small, partnerFace = face(partnerBox, 0, 28)
	small.Name = "Mat"
	partnerLevel = UiKit.oneLine(UiKit.label(partnerBox, "", 16, C.Text, UDim2.fromOffset(110, 28), UDim2.fromOffset(36, 0)))
	UiKit.outline(partnerLevel, 1.5)
end

local function buildXp()
	local meter = UiKit.meter(root, C.Xp, 16)
	xpBar, xpFill, xpGlow, xpText = meter.root, meter.fill, meter.lag, meter.text
	xpBar.Name = "KinhNghiem"
	xpText.Size, xpText.Position = UDim2.new(1, -12, 1, 0), UDim2.fromOffset(0, 0)
	xpText.TextXAlignment = Enum.TextXAlignment.Right
	xpLevel = UiKit.label(xpBar, "", 16, C.Text, UDim2.new(1, -12, 1, 0), UDim2.fromOffset(8, 0))
	xpLevel.Name = "Cap"
	xpLevel.TextXAlignment = Enum.TextXAlignment.Left
	xpLevel.ZIndex = 5
	UiKit.outline(xpLevel, 1.5)
end

local function buildMountHint()
	mountHint = UiKit.plate(root, UDim2.new(), UDim2.new())
	mountHint.Name = "NhacLenRong"
	mountHint.Visible = false
	UiKit.icon(mountHint, "Ride", 32, UDim2.new(0, 4, 0.5, 0), Vector2.new(0, 0.5))
	local text = UiKit.label(mountHint, "", 16, C.Text, UDim2.new(1, -44, 1, 0), UDim2.fromOffset(38, 0))
	Strings.bind(text, "MountToFight")
end

-- Cặp Hợp Hơi của hai hệ (Balance/Skills), dùng cho hình và tên
local function pairOf(element: string, other: string): string
	for id, info in Skills.fusion.pairs :: any do
		if element ~= other and table.find(info.elements, element) and table.find(info.elements, other) then
			return id
		end
	end
	return "Resonance"
end

local function iconOf(action: string, element: string): string
	if action == "Breath" then
		return "Breath" .. element
	elseif action == "Fusion" then
		local info = Species.get(player:GetAttribute("CompanionSpecies") :: string?)
		return pairOf(element, if info then info.element else element)
	end
	return (SKILLS[element] or SKILLS.Fire)[if action == "Skill2" then 2 else 1]
end

local function describe(action: string): (string, string)
	local element = (player:GetAttribute("Element") :: string?) or "Fire"
	local id = iconOf(action, element)
	if action == "Breath" then
		return Strings.get("Breathe"), Strings.get("BreatheInfo")
	elseif action == "Fusion" then
		return `{Strings.get("Fusion")}: {Strings.get("Skill_" .. id)}`, Strings.format("FusionInfo", Skills.fusion.cooldown)
	end
	local info = (Skills.skills :: any)[id]
	return Strings.get("Skill_" .. id), Strings.format("SkillInfo", info.mana, info.cooldown)
end

-- Đặt mọi thứ vào chỗ Screen đã tính; chỉ chạy khi bố cục hoặc phím đổi
local function applyLayout()
	if not root then
		return
	end
	local touch, gamepad = Screen.input() == "Touch", Screen.input() == "Gamepad"
	local function put(object: GuiObject, name: string)
		local item = Screen.item(name)
		UiKit.place(object, item.x, item.y, item.w, item.h)
	end
	put(meBox, "me")
	put(nameLabel, "name")
	local tall = Screen.item("name").h >= 100
	UiKit.textSize(nameLabel, if tall then 32 else 24)
	nameLabel.Size = UDim2.fromOffset(Screen.item("name").w, if tall then 48 else 34)
	rarityLabel.Position = UDim2.fromOffset(0, if tall then 50 else 34)
	rarityLabel.Visible = Screen.item("name").h >= 54
	nameLabel.Visible = not touch -- cảm ứng: chỗ này là ba thanh đo
	put(partnerBox, "partner")
	put(hpMeter.root, "hp")
	put(manaMeter.root, "mana")
	put(xpBar, "xp")
	put(mountHint, "mountHint")
	tray.Visible = not touch
	put(tray, "tray")
	manaMeter.text.Visible = Screen.item("mana").h >= 16 -- thanh quá mảnh thì chữ mana không đọc được
	for action, slot in slots do
		local item = Screen.item(if action == "Breath" then "fire" else action)
		slot.button.AnchorPoint = Vector2.new(0.5, 0.5)
		UiKit.place(slot.button, item.x + item.w / 2, item.y + item.h / 2, item.w, item.h)
		for i, corner in slot.corners do
			corner.CornerRadius = if touch then UDim.new(1, 0) else UDim.new(0, if i == 1 then UiKit.RADIUS else 4)
		end
		UiKit.textSize(slot.seconds, math.round(item.h * 0.4))
		slot.chip.Text = Prefs.keyLabel(action, gamepad)
		slot.chip.Visible = not touch
	end
	local fire = Screen.item("fire")
	fuel.Position = if touch then UDim2.new(0.22, 0, 1, -math.round(fire.h * 0.16)) else UDim2.new(0, 4, 1, -9)
	xpShown = -1 -- vẽ lại thanh theo cỡ mới
end

function CombatHud.init(gui: ScreenGui)
	Screen.init(gui)
	Moment.init(gui)
	root = Screen.hud(gui)
	tray = UiKit.plate(root, UDim2.new(), UDim2.new())
	tray.Name = "Khay"
	tray.BackgroundTransparency = 0.42
	tray.ZIndex = 0
	buildMe()
	for _, action in ACTIONS do
		slots[action] = buildSlot(action)
		UiKit.tooltip(slots[action].button, function()
			return describe(action)
		end, false)
	end
	fuel = UiKit.frame(slots.Breath.button, UDim2.new(1, -8, 0, 5), UDim2.new(), C.Flash, 2)
	fuel.ZIndex = 6
	fuel.Visible = false
	buildXp()
	buildMountHint()
	Guide.init(gui)
	Guide.setTarget("fire", function()
		return slots.Breath.button
	end)
	for _, name in { "Skill1", "Fusion" } do
		Guide.setTarget(name, function()
			return slots[name].button
		end)
	end
	PanelKit.setBusyCheck(CombatHud.busy)
	Screen.onChanged(applyLayout)
	Prefs.onChanged("keys", applyLayout)
	local function redraw()
		shownElement, shownSpecies, shownPartner = "", "", ""
	end
	Prefs.onChanged("colorBlind", redraw)
	Strings.onChanged(redraw)
	ProfileStore.onChanged(redraw) -- đổi tên rồng, đổi rồng chính
	Net.on("Reward", function(reward: any)
		if type(reward) == "table" and type(reward.xp) == "number" then
			CombatHud.gainXp(reward.xp)
		end
	end)
	Net.on("LevelUp", function(event: any)
		if type(event) == "table" and event.userId == player.UserId then
			CombatHud.levelUp(event.level or 0, event.points or 0)
		end
	end)
	task.spawn(loadCombat)
	-- Nhả ngón: nhả đúng nút ngón đó đã bấm
	UserInputService.InputEnded:Connect(function(input: InputObject)
		local action = held[input]
		if action then
			held[input] = nil
			release(action)
		elseif input.UserInputType == Enum.UserInputType.MouseButton1 and heldMouse then
			action, heldMouse = heldMouse, nil
			release(action)
		else
			return
		end
		for _, slot in slots do
			slot.press.Scale = 1
		end
	end)
end

-- Vừa nhận kinh nghiệm: "+18 KN" bay từ cạnh thanh vào chỗ thanh đang đầy tới
function CombatHud.gainXp(amount: number)
	if amount <= 0 or not root.Visible then
		return
	end
	local bar = Screen.item("xp")
	local ratio = if xpGoal > 0 then xpGoal % 1 else 0
	local label = UiKit.title(root, Strings.format("XpGain", math.floor(amount + 0.5)), 22, C.Xp, UDim2.fromOffset(110, 28), UDim2.fromOffset(bar.x + bar.w + 8, bar.y - 40))
	label.Name = "CongKN"
	label.ZIndex = 9
	UiKit.outline(label, 2)
	local seconds = if Prefs.reduced() then 0.9 else 0.55
	if not Prefs.reduced() then
		TweenService:Create(label, TweenInfo.new(seconds, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
			Position = UDim2.fromOffset(bar.x + bar.w * ratio - 55, bar.y - 6),
			TextTransparency = 0.4,
		}):Play()
	end
	task.delay(seconds, function()
		label:Destroy()
		if os.clock() - lastTick > 0.125 then -- tối đa 8 tiếng mỗi giây
			lastTick = os.clock()
			AudioBridge.cue("XpTick", CFrame.identity)
		end
	end)
end

-- Thứ mới mở ở đúng cấp này
local function unlockAt(level: number): string?
	if level == Quests.companion.minMainLevel then
		return Strings.get("UnlockCompanion")
	elseif level == Quests.whistle.minLevel then
		return Strings.get("UnlockWhistle")
	elseif level == Config.Growth.Stages[2].from then
		return Strings.get("UnlockEvolve")
	end
	return nil
end

function CombatHud.levelUp(level: number, points: number)
	local lines: { string } = {}
	if points > 0 then
		table.insert(lines, Strings.format("LevelUpPoints", points))
	end
	local unlock = unlockAt(level)
	if unlock then
		table.insert(lines, unlock)
	end
	Moment.show({ title = Strings.format("LevelUpTitle", level), lines = lines, color = C.Gold, seconds = MOMENT_SECONDS })
	if points > 0 then
		task.delay(MOMENT_SECONDS, Notices.points, level, points) -- nút Cộng điểm, sau khi chữ lớn đã tan
	end
end

-- Tiến hóa: rồng đang diễn cảnh riêng nên chữ được ở lâu hơn
function CombatHud.evolved(stage: string)
	local gamepad = Screen.input() == "Gamepad"
	local detail = if stage ~= "Youth" then Strings.get("EvolvedAdult")
		elseif Screen.input() == "Touch" then Strings.get("EvolvedTouch")
		else Strings.format("Evolved", Prefs.keyLabel("Ride", gamepad))
	local element = (player:GetAttribute("Element") :: string?) or "Fire"
	Moment.show({
		title = Strings.get("EvolveMoment"),
		lines = { Strings.get("Stage_" .. stage), detail },
		color = Palette.of(element).light,
		seconds = 3.2,
	})
end

local function stageNumber(value: any): number
	if type(value) == "number" then
		return value
	end
	return if value == "Adult" then 3 elseif value == "Youth" then 2 else 1
end

local function refreshPortrait(species: string)
	local info = Species.get(species)
	local view = ProfileStore.get()
	local main = ProfileStore.dragon(view and view.mainId)
	Icons.set(portrait, if info then species else "FireCommon")
	nameLabel.Text = if main then ProfileStore.nameOf(main) else ProfileStore.speciesName(species)
	rarityLabel.Text = if info then `{Strings.get(info.element)} · {Strings.get(info.rarity)}` else ""
	DragonCard.paint(portraitStroke, if info then info.rarity else "Common")
end

-- Ô vừa hồi xong: một viền sáng nở ra rồi tan
local function flash(slot: Slot, color: Color3)
	local ring = UiKit.group(slot.button, UDim2.fromScale(1, 1), UDim2.fromScale(0.5, 0.5))
	ring.AnchorPoint = Vector2.new(0.5, 0.5)
	local corner = UiKit.corner(ring, 0)
	corner.CornerRadius = slot.corners[1].CornerRadius
	local stroke = UiKit.stroke(ring, color, 4)
	TweenService:Create(ring, TweenInfo.new(0.3, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Size = UDim2.fromScale(1.35, 1.35) }):Play()
	TweenService:Create(stroke, TweenInfo.new(0.3), { Transparency = 1 }):Play()
	task.delay(0.35, function()
		ring:Destroy()
	end)
end

type Now = { now: number, mana: number, element: string, colors: Palette.ElementColors, breath: { phase: string, ratio: number } }

-- shown: ô có mặt trên màn hình; open: chiêu đã mở
local function updateSlot(slot: Slot, f: Now, shown: boolean, open: boolean)
	set(slot.button, "Visible", shown)
	if not shown then
		return
	end
	local name = slot.name
	local key = iconOf(name, f.element)
	if slot.iconKey ~= key then
		slot.iconKey = key
		Icons.set(slot.icon, key)
	end
	set(slot.lock, "Visible", not open)
	if not open then
		if name == "Fusion" and attr("Level", 1) >= Quests.fusion.minLevel then
			set((slot.lock :: any).Can, "Text", Strings.get("CompanionOn")) -- đủ cấp, còn thiếu rồng phụ
		end
		slot.sweep(1)
		slot.cooling = false
		set(slot.seconds, "Text", "")
		set(slot.manaBadge, "Visible", false)
		set(slot.icon, "ImageColor3", LOCKED)
		set(slot.stroke, "Color", C.Line)
		return
	end
	local firing = name == "Breath" and f.breath.phase == "Firing"
	local remaining = math.max(0, attr(READY_ATTR[name], 0) - f.now)
	local progress = 1
	if name == "Breath" then
		progress = if f.breath.phase == "Cooling" then f.breath.ratio else 1
		remaining = if progress < 1 then remaining else 0
	else
		local known = combatCall("cooldown", name)
		progress = if type(known) == "number" then math.clamp(known, 0, 1) elseif remaining > 0 then 0 else 1
	end
	local cooling = progress < 1
	slot.sweep(progress)
	set(slot.seconds, "Text", if not cooling or remaining <= 0 then "" elseif remaining > 3 then tostring(math.ceil(remaining)) else string.format("%.1f", remaining))
	local lacking = not cooling and name ~= "Breath" and f.mana < Data.skillMana(key)
	set(slot.manaBadge, "Visible", lacking)
	set(slot.icon, "ImageColor3", if lacking then LACKING elseif cooling then COOLING else Color3.new(1, 1, 1))
	set(slot.stroke, "Color", if firing then C.Flash elseif cooling or lacking then C.Line else f.colors.mid)
	set(slot.stroke, "Thickness", if firing then 4 else 2)
	if slot.cooling and not cooling and not Prefs.reduced() then
		flash(slot, f.colors.core)
	end
	if cooling and not slot.cooling and name ~= "Breath" then
		Guide.mark("skilled")
	end
	slot.cooling = cooling
end

-- Bước học Hợp Hơi: Hồn Rồng Cổ cho mượn sức dù chưa có rồng phụ
local function borrowsFusion(): boolean
	local profile = ProfileStore.get()
	return profile ~= nil and profile.quests.active.m03_fusion == 0
end

-- Thanh kinh nghiệm: phần vừa nhận sáng lên, chờ một nhịp rồi thanh chạy đầy; lên cấp thì chạy hết vòng rồi vòng mới
local function stepXp(dt: number)
	local level, xp, need = attr("Level", 1), attr("Xp", 0), attr("XpNext", 0)
	local goal = level + (if need > 0 then math.clamp(xp / need, 0, 0.999) else 0)
	if goal ~= xpGoal then
		xpGoal, xpHold = goal, XP_HOLD
		set(xpText, "Text", if need > 0 then Strings.format("XpText", math.floor(xp), math.floor(need)) else Strings.get("XpFull"))
	end
	if xpShown == goal then
		return
	end
	if xpShown < 0 or goal < xpShown or goal - xpShown > 3 or Prefs.reduced() then
		xpShown = goal -- vừa vào, đổi rồng chính: hiện thẳng
	elseif xpHold > 0 then
		xpHold -= dt
	else
		xpShown = math.min(goal, xpShown + dt * math.max(0.25, (goal - xpShown) * 3))
	end
	local at = math.floor(xpShown)
	local ratio = if need > 0 then xpShown % 1 else 1 -- cấp tối đa: thanh đầy
	local glow = if need <= 0 or math.floor(goal) > at then 1 else goal % 1
	xpFill.Size = UDim2.new(ratio, -4 * ratio, 1, -4)
	xpGlow.Size = UDim2.new(glow, -4 * glow, 1, -4)
	set(xpLevel, "Text", Strings.format("Level", at))
end

local skipped = 0 -- thời gian của khung vừa bỏ qua
function CombatHud.step(dt: number, view: View?)
	local v: View = view or {}
	local now = Workspace:GetServerTimeNow()
	local visible = v.active ~= false and not Screen.cinematic and Prefs.get("hideHud") ~= true
	set(root, "Visible", visible)
	-- Ngất hoặc đang leo lên rồng: giấu nút đánh. Màn chọn trứng, cảnh nở: active = false nên giấu hết
	local fighting = visible and not v.mounting and not v.down
	Guide.step(dt, fighting)
	if not visible then
		return
	end
	stepXp(dt)
	-- Phần còn lại vẽ 30 lần mỗi giây là đủ mượt (góc quét đi từng nấc 2 độ), nhẹ đi một nửa
	if dt > 0 and skipped == 0 then
		skipped = dt
		return
	end
	dt, skipped = dt + skipped, 0
	local touch = Screen.input() == "Touch"
	local element = (player:GetAttribute("Element") :: string?) or "Fire"

	-- Rồng chính
	local hp = v.hp or attr("Hp", 100)
	local hpMax = math.max(1, v.hpMax or attr("HpMax", 100))
	local mana = v.mana or attr("Mana", 100)
	local manaMax = math.max(1, v.manaMax or attr("ManaMax", 100))
	local species = (player:GetAttribute("Species") :: string?) or ""
	if element ~= shownElement or species ~= shownSpecies then
		shownElement, shownSpecies = element, species
		refreshPortrait(species)
	end
	set(levelLabel, "Text", tostring(attr("Level", 1)))
	hpMeter.set(hp / hpMax)
	UiKit.meterStep(hpMeter, dt, hp / hpMax)
	set(hpMeter.text, "Text", `{math.ceil(hp)} / {math.ceil(hpMax)}`)
	manaMeter.set(mana / manaMax)
	UiKit.meterStep(manaMeter, dt, mana / manaMax)
	set(manaMeter.text, "Text", `{math.floor(mana)} / {math.ceil(manaMax)}`)
	if hp < lastHp then
		hurtUntil = now + 0.25
	end
	lastHp = hp
	set(portraitStroke, "Thickness", if now < hurtUntil then 5 else 2)

	-- Rồng phụ
	local companion = player:GetAttribute("CompanionSpecies")
	local hasPartner = type(companion) == "string" and Prefs.get("compactHud") ~= true
	set(partnerBox, "Visible", hasPartner)
	if hasPartner then
		if companion ~= shownPartner then
			shownPartner = companion :: string
			Icons.set(partnerFace, shownPartner)
		end
		set(partnerLevel, "Text", Strings.format("PartnerLevel", attr("CompanionLevel", 1)))
	end

	-- Bốn ô. Chưa mở: cảm ứng thì ẩn cho đỡ chật, thanh ngang thì khóa mờ kèm cấp cần đạt
	local breath = v.breath or { phase = "Ready", ratio = 1 }
	local f: Now = { now = now, mana = mana, element = element, colors = Palette.of(element), breath = breath }
	local open: { [string]: boolean } = {
		Breath = true,
		Skill1 = true,
		Skill2 = stageNumber(player:GetAttribute("Stage")) >= 2,
		Fusion = (type(companion) == "string" and stageNumber(player:GetAttribute("CompanionStage")) >= 2) or borrowsFusion(),
	}
	for name, slot in slots do
		updateSlot(slot, f, fighting and (open[name] or not touch), open[name])
	end
	local firing = breath.phase == "Firing"
	if firing ~= holdingBreath then
		holdingBreath = firing
		if firing then
			Guide.mark("breathed")
		end
		fuel.Visible = firing
	end
	if firing then
		local wide = if touch then 0.56 else 1
		fuel.Size = UDim2.new(breath.ratio * wide, if touch then 0 else -8 * breath.ratio, 0, 5)
	end
	set(mountHint, "Visible", fighting and v.needMount == true and v.targetId ~= nil and not Notices.visible())
end

-- Cho bảng khác hỏi: có đang giữ phun hoặc vừa bị đánh không (để không tự bật cửa sổ)
function CombatHud.busy(): boolean
	return holdingBreath or Workspace:GetServerTimeNow() < hurtUntil + 4
end

return CombatHud
