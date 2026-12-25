--!strict
-- CombatHud: màn hình lúc đánh (06 mục 21). Trên trái: rồng chính (cấp, máu, mana) và rồng phụ.
-- Dưới phải: nút phun hơi lớn, quanh nó Chiêu 1, Chiêu 2, Hợp Hơi, Lướt. Dưới cùng: thanh kinh nghiệm hết chiều ngang.
-- Mỗi khung chỉ gán thuộc tính đã đổi (Assign.set). Vị trí lấy từ Screen (Layout), không đặt tay ở đây.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Species = require(ReplicatedStorage.DBB.Species)
local DragonCard = require(script.Parent.Parent.DragonCard)
local Palette = require(script.Parent.Parent.Palette)
local PanelKit = require(script.Parent.Parent.PanelKit)
local ProfileStore = require(script.Parent.Parent.ProfileStore)
local Strings = require(script.Parent.Parent.Strings)
local UiKit = require(script.Parent.Parent.UiKit)
local Assign = require(script.Parent.Assign)
local Data = require(script.Parent.Data)
local Guide = require(script.Parent.Guide)
local Prefs = require(script.Parent.Prefs)
local Screen = require(script.Parent.Screen)
local SkillIcons = require(script.Parent.SkillIcons)

local CombatHud = {}

export type View = { hp: number?, hpMax: number?, mana: number?, manaMax: number?, targetId: string?, down: boolean?, active: boolean?, riding: boolean?, mounting: boolean? }

local player = Players.LocalPlayer
local set = Assign.set

local SLOT_OF: { [string]: number } = { Skill1 = 1, Skill2 = 2, Fusion = 3, Dash = 4 }
local READY_ATTR: { [string]: string } = { Skill1 = "Skill1ReadyAt", Skill2 = "Skill2ReadyAt", Fusion = "FusionReadyAt", Dash = "DashReadyAt" }
local ACTIONS = { "Skill1", "Skill2", "Fusion", "Dash" }

type Slot = {
	name: string,
	button: TextButton,
	press: UIScale,
	icon: Frame,
	iconKey: string,
	sweep: (number) -> (),
	seconds: TextLabel,
	manaBadge: Frame,
	chip: TextLabel,
	stroke: UIStroke,
	total: number, -- độ dài hồi chiêu quan sát được, để đổi ra giây
	lastReadyAt: number,
	cooling: boolean,
	unlocked: boolean,
}

local root: GuiObject
local slots: { [string]: Slot } = {}
local fireButton: TextButton
local firePress: UIScale
local fireStroke: UIStroke
local fireIcons: { [string]: Frame } = {}
local fireChip: TextLabel
local meBox: Frame
local portrait: Frame
local portraitStroke: UIStroke
local levelLabel: TextLabel
local hpMeter: UiKit.Meter
local hpText: TextLabel
local manaMeter: UiKit.Meter
local signs: { Frame } = {} -- trái tim, giọt nước trên hai thanh: chỉ hiện khi bật chế độ mù màu
local partnerBox: Frame
local partnerLevel: TextLabel
local xpBar: Frame
local xpFill: Frame
local combatModule: any = nil
local held: { [InputObject]: string } = {}
local heldMouse: string? = nil
local lastHp = -1
local hurtUntil = 0
local shownElement, shownSpecies, shownPartner = "", "", ""
local xpShown = -1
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
		scale.Scale = if action == "Breath" then 0.94 else 0.9
		press(action)
	end)
end

local function circleButton(name: string, diameter: number): (TextButton, UIScale, UIStroke)
	local button = Instance.new("TextButton")
	button.Name = name
	button.Text = ""
	button.AutoButtonColor = false
	button.Selectable = false
	button.AnchorPoint = Vector2.new(0.5, 0.5)
	button.BackgroundColor3 = Palette.Cream
	button.BorderSizePixel = 0
	button.Size = UDim2.fromOffset(diameter, diameter)
	button.Parent = root
	UiKit.corner(button, -1)
	local stroke = UiKit.stroke(button, Palette.Brown, 3)
	local scale = Instance.new("UIScale")
	scale.Parent = button
	return button, scale, stroke
end

local function chipLabel(parent: Instance): TextLabel
	local chip = UiKit.label(parent, "", 16, Palette.Cream, UDim2.fromOffset(28, 20), UDim2.fromScale(0.5, 1))
	chip.AnchorPoint = Vector2.new(0.5, 0.5)
	chip.BackgroundTransparency = 0.15
	chip.BackgroundColor3 = Palette.Brown
	chip.TextWrapped = false
	chip.AutomaticSize = Enum.AutomaticSize.X
	chip.ZIndex = 6
	UiKit.corner(chip, 8)
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft = UDim.new(0, 5)
	pad.PaddingRight = UDim.new(0, 5)
	pad.Parent = chip
	return chip
end

local function buildSlot(name: string): Slot
	local button, scale, stroke = circleButton(name, 56)
	button.Visible = false -- khớp unlocked = false; updateSlot bật khi đã mở
	local icon = Instance.new("Frame")
	icon.Name = "Hinh"
	icon.AnchorPoint = Vector2.new(0.5, 0.5)
	icon.Position = UDim2.fromScale(0.5, 0.5)
	icon.Size = UDim2.fromScale(0.62, 0.62)
	icon.BackgroundTransparency = 1
	icon.Parent = button
	local sweep = UiKit.radial(button, Palette.Brown, 0.35)
	local seconds = UiKit.label(button, "", 20, Palette.Cream, UDim2.fromScale(1, 1), UDim2.new())
	seconds.TextStrokeColor3 = Palette.Brown
	seconds.TextStrokeTransparency = 0.2
	seconds.ZIndex = 5
	-- Thiếu mana: huy hiệu giọt nước gạch chéo, hình khác hẳn trạng thái thường
	local badge = UiKit.frame(button, UDim2.fromOffset(24, 24), UDim2.new(1, -6, 0, 6), Palette.Elements.Ice.dark, -1)
	badge.AnchorPoint = Vector2.new(0.5, 0.5)
	badge.ZIndex = 7
	UiKit.stroke(badge, Palette.Cream, 2)
	UiKit.drop(badge, 0.5, 0.56, Palette.Elements.Ice.core)
	UiKit.bar(badge, 0.5, 0.5, 0.86, 0.14, Palette.Heart, -45)
	badge.Visible = false
	local chip = chipLabel(button)
	local slot: Slot = {
		name = name, button = button, press = scale, icon = icon, iconKey = "", sweep = sweep, seconds = seconds,
		manaBadge = badge, chip = chip, stroke = stroke, total = 6, lastReadyAt = 0, cooling = false, unlocked = false,
	}
	wire(button, name, scale)
	return slot
end

local function buildMe()
	meBox = Instance.new("Frame")
	meBox.Name = "Toi"
	meBox.BackgroundTransparency = 1
	meBox.Parent = root
	portrait = UiKit.frame(meBox, UDim2.fromOffset(56, 56), UDim2.fromOffset(2, 2), Palette.Cream, -1)
	portraitStroke = UiKit.stroke(portrait, Palette.Brown, 3)
	levelLabel = UiKit.label(meBox, "1", 16, Palette.Cream, UDim2.fromOffset(32, 20), UDim2.fromOffset(28, 40))
	levelLabel.BackgroundColor3 = Palette.Brown
	levelLabel.BackgroundTransparency = 0
	levelLabel.ZIndex = 4
	UiKit.corner(levelLabel, 10)
	hpMeter = UiKit.meter(meBox, UDim2.fromOffset(146, 26), UDim2.fromOffset(64, 6), Palette.Heart)
	hpText = UiKit.label(hpMeter.root, "", 16, Palette.Cream, UDim2.fromScale(1, 1), UDim2.new())
	hpText.ZIndex = 5
	hpText.TextStrokeColor3 = Palette.Brown
	hpText.TextStrokeTransparency = 0.25
	manaMeter = UiKit.meter(meBox, UDim2.fromOffset(146, 14), UDim2.fromOffset(64, 36), Palette.Elements.Ice.dark)
	local heart = UiKit.frame(hpMeter.root, UDim2.fromOffset(20, 20), UDim2.fromOffset(4, 3), Palette.Cream, -1)
	UiKit.icon(heart, "Heart", 16, UDim2.fromScale(0.5, 0.5), Vector2.new(0.5, 0.5))
	local water = UiKit.frame(manaMeter.root, UDim2.fromOffset(20, 20), UDim2.fromOffset(4, -3), Palette.Cream, -1)
	UiKit.drop(water, 0.56, 0.56, Palette.Elements.Ice.dark)
	heart.ZIndex, water.ZIndex = 5, 5
	signs = { heart, water }
	-- Rồng phụ nhỏ bên dưới
	partnerBox = Instance.new("Frame")
	partnerBox.Name = "RongPhu"
	partnerBox.BackgroundTransparency = 1
	partnerBox.Parent = root
	local face = UiKit.frame(partnerBox, UDim2.fromOffset(28, 28), UDim2.fromOffset(2, 0), Palette.Cream, -1)
	face.Name = "Mat"
	UiKit.stroke(face, Palette.Brown, 2)
	partnerLevel = UiKit.label(partnerBox, "", 16, Palette.Brown, UDim2.fromOffset(96, 28), UDim2.fromOffset(36, 0))
	partnerLevel.TextXAlignment = Enum.TextXAlignment.Left
	partnerLevel.TextStrokeColor3 = Palette.Cream
	partnerLevel.TextStrokeTransparency = 0.4
end

local function buildFire()
	fireButton, firePress, fireStroke = circleButton("NutPhun", 88)
	fireButton.BackgroundColor3 = Palette.Elements.Fire.light
	for _, element in { "Fire", "Ice", "Storm", "Wind" } do
		local icon = UiKit.icon(fireButton, element :: UiKit.Icon, 48, UDim2.fromScale(0.5, 0.46), Vector2.new(0.5, 0.5))
		icon.Name = element
		icon.Visible = false
		fireIcons[element] = icon
	end
	local label = UiKit.label(fireButton, "", 16, Palette.Brown, UDim2.new(1, 0, 0, 20), UDim2.new(0, 0, 0.7, 0))
	Strings.bind(label, "Breathe")
	fireChip = chipLabel(fireButton)
	wire(fireButton, "Breath", firePress)
end

local function buildXp()
	xpBar = UiKit.frame(root, UDim2.fromOffset(100, 6), UDim2.new(), Palette.Brown, 0)
	xpBar.Name = "KinhNghiem"
	xpFill = UiKit.frame(xpBar, UDim2.new(0, 0, 1, -2), UDim2.fromOffset(0, 1), Palette.Gold, 0)
end

local function skillFor(name: string, element: string): string
	if name == "Skill1" then
		return SkillIcons.skillOf(element, 1)
	elseif name == "Skill2" then
		return SkillIcons.skillOf(element, 2)
	end
	return name
end

-- Đặt mọi thứ vào chỗ Screen đã tính; chỉ chạy khi bố cục hoặc phím đổi
local function applyLayout()
	if not root then
		return
	end
	local function circleAt(object: GuiObject, name: string)
		local item = Screen.item(name)
		object.Position = UDim2.fromOffset(item.x + item.w / 2, item.y + item.h / 2)
		object.Size = UDim2.fromOffset(item.w, item.h)
	end
	local me, partner, xp = Screen.item("me"), Screen.item("partner"), Screen.item("xp")
	meBox.Position, meBox.Size = UDim2.fromOffset(me.x, me.y), UDim2.fromOffset(me.w, me.h)
	partnerBox.Position, partnerBox.Size = UDim2.fromOffset(partner.x, partner.y), UDim2.fromOffset(partner.w, partner.h)
	xpBar.Position, xpBar.Size = UDim2.fromOffset(xp.x, xp.y), UDim2.fromOffset(xp.w, xp.h)
	xpShown = -1
	circleAt(fireButton, "fire")
	local gamepad = Screen.input() == "Gamepad"
	local showKeys = Screen.input() ~= "Touch"
	fireChip.Text = Prefs.keyLabel("Breath", gamepad)
	fireChip.Visible = showKeys
	for name, slot in slots do
		circleAt(slot.button, name)
		slot.chip.Text = Prefs.keyLabel(name, gamepad)
		slot.chip.Visible = showKeys
		slot.iconKey = "" -- vẽ lại icon theo cỡ mới
	end
end

function CombatHud.init(gui: ScreenGui)
	Screen.init(gui)
	root = Screen.hud(gui)
	buildMe()
	buildFire()
	for _, name in ACTIONS do
		slots[name] = buildSlot(name)
	end
	buildXp()
	Guide.init(gui)
	Guide.setTarget("fire", function()
		return fireButton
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
		for _, slot in slots do
			slot.iconKey = ""
		end
		for _, sign in signs do
			sign.Visible = Palette.safe()
		end
	end
	Prefs.onChanged("colorBlind", redraw)
	redraw()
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
		firePress.Scale = 1
		for _, slot in slots do
			slot.press.Scale = 1
		end
	end)
	Strings.onChanged(function()
		shownElement, shownSpecies, shownPartner = "", "", ""
	end)
end

local function stageNumber(value: any): number
	if type(value) == "number" then
		return value
	end
	return if value == "Adult" then 3 elseif value == "Youth" then 2 else 1
end

local function refreshPortrait(element: string)
	local colors = Palette.of(element)
	portrait.BackgroundColor3 = colors.core
	for _, child in portrait:GetChildren() do
		if child.Name == "MatRong" then
			child:Destroy()
		end
	end
	local info = Species.get((player:GetAttribute("Species") :: string?) or "")
	DragonCard.face(portrait, element, if info then info.rarity else "Common", true, 54, UDim2.fromScale(0.5, 0.5))
end

local function refreshPartner()
	local species = player:GetAttribute("CompanionSpecies")
	local face = partnerBox:FindFirstChild("Mat") :: Frame
	local old = face:FindFirstChild("MatRong")
	if old then
		old:Destroy()
	end
	local info = if type(species) == "string" then Species.get(species) else nil
	if info then
		face.BackgroundColor3 = Palette.of(info.element).core
		DragonCard.face(face, info.element, info.rarity, true, 28, UDim2.fromScale(0.5, 0.5))
	end
end

local function updateSlot(slot: Slot, now: number, mana: number, element: string, unlocked: boolean)
	if slot.unlocked ~= unlocked then
		slot.unlocked = unlocked
		set(slot.button, "Visible", unlocked)
	end
	if not unlocked then
		return
	end
	local name = slot.name
	local readyAt = attr(READY_ATTR[name], 0)
	local remaining = math.max(0, readyAt - now)
	local progress = 1
	local fromCombat = combatCall("cooldown", SLOT_OF[name])
	if type(fromCombat) == "number" then
		progress = math.clamp(fromCombat, 0, 1)
	elseif remaining > 0 then
		if readyAt ~= slot.lastReadyAt then
			slot.lastReadyAt = readyAt
			slot.total = math.max(remaining, 0.1)
		end
		progress = 1 - math.clamp(remaining / slot.total, 0, 1)
	end
	local cooling = progress < 1 or remaining > 0
	slot.sweep(progress)
	set(slot.seconds, "Text", if remaining > 3 then tostring(math.ceil(remaining)) elseif remaining > 0 then string.format("%.1f", remaining) else "")
	local lacking = not cooling and mana < Data.skillMana(skillFor(name, element))
	set(slot.manaBadge, "Visible", lacking)
	local colors = Palette.of(element)
	set(slot.button, "BackgroundColor3", if lacking then Palette.Sand elseif cooling then colors.mid else colors.light)
	set(slot.stroke, "Color", if cooling or lacking then Palette.Brown else colors.dark)
	set(slot.stroke, "Thickness", if cooling or lacking then 3 else 5)
	if slot.cooling and not cooling and not Prefs.reduced() then
		-- Sẵn sàng: một vòng sáng nở ra rồi tan
		local ring = UiKit.ring(slot.button, 56, UDim2.fromScale(0.5, 0.5), colors.core, 4)
		ring.Size = UDim2.fromScale(1, 1)
		local tween = TweenService:Create(ring, TweenInfo.new(0.3, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Size = UDim2.fromScale(1.45, 1.45) })
		TweenService:Create(ring:FindFirstChildOfClass("UIStroke") :: UIStroke, TweenInfo.new(0.3), { Transparency = 1 }):Play()
		tween:Play()
		task.delay(0.35, function()
			ring:Destroy()
		end)
	end
	if cooling and not slot.cooling then
		Guide.mark("skilled")
	end
	slot.cooling = cooling
	local key = skillFor(name, element) .. element
	if slot.iconKey ~= key then
		slot.iconKey = key
		SkillIcons.draw(slot.icon, skillFor(name, element), element, math.floor(slot.button.AbsoluteSize.X * 0.62))
	end
end

-- Bước học Hợp Hơi: Hồn Rồng Cổ cho mượn sức dù chưa có rồng phụ
local function borrowsFusion(): boolean
	local profile = ProfileStore.get()
	return profile ~= nil and profile.quests.active.m03_fusion == 0
end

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
	local touch = Screen.input() == "Touch"
	local element = (player:GetAttribute("Element") :: string?) or "Fire"
	local colors = Palette.of(element)
	local compact = Prefs.get("compactHud") == true

	-- Rồng chính
	local hp = v.hp or attr("Hp", 100)
	local hpMax = math.max(1, v.hpMax or attr("HpMax", 100))
	local mana = v.mana or attr("Mana", 100)
	local manaMax = math.max(1, v.manaMax or attr("ManaMax", 100))
	local species = (player:GetAttribute("Species") :: string?) or ""
	if element ~= shownElement or species ~= shownSpecies then
		shownElement, shownSpecies = element, species
		refreshPortrait(element)
		for name, icon in fireIcons do
			icon.Visible = name == element
		end
		set(fireButton, "BackgroundColor3", colors.light)
	end
	set(levelLabel, "Text", tostring(attr("Level", 1)))
	hpMeter.set(hp / hpMax)
	UiKit.meterStep(hpMeter, dt, hp / hpMax)
	set(hpText, "Text", `{math.ceil(hp)}/{math.ceil(hpMax)}`)
	manaMeter.set(mana / manaMax)
	UiKit.meterStep(manaMeter, dt, mana / manaMax)
	if hp < lastHp then
		hurtUntil = now + 0.25
	end
	lastHp = hp
	set(portraitStroke, "Color", if now < hurtUntil then Palette.Heart else Palette.Brown)

	-- Rồng phụ
	local companion = player:GetAttribute("CompanionSpecies")
	local hasPartner = type(companion) == "string" and not compact
	set(partnerBox, "Visible", hasPartner)
	if hasPartner then
		if companion ~= shownPartner then
			shownPartner = companion :: string
			refreshPartner()
		end
		set(partnerLevel, "Text", Strings.format("LevelShort", attr("CompanionLevel", 1)))
	end

	-- Nút phun: sáng và dày viền khi đang giữ
	local holding = combatCall("isHolding") == true
	if holding ~= holdingBreath then
		holdingBreath = holding
		if holding then
			Guide.mark("breathed")
		end
		set(fireStroke, "Color", if holding then colors.dark else Palette.Brown)
		set(fireStroke, "Thickness", if holding then 7 else 3)
	end
	if holding then
		set(firePress, "Scale", 1.06)
	elseif firePress.Scale > 1 then
		firePress.Scale = 1
	end
	set(fireButton, "Visible", fighting)

	-- Bốn chiêu: ô chưa mở thì ẩn hẳn
	local stage = stageNumber(player:GetAttribute("Stage"))
	local companionStage = stageNumber(player:GetAttribute("CompanionStage"))
	local unlocked: { [string]: boolean } = {
		Skill1 = true,
		Skill2 = stage >= 2,
		Fusion = (type(companion) == "string" and companionStage >= 2) or borrowsFusion(),
		Dash = true,
	}
	for name, slot in slots do
		updateSlot(slot, now, mana, element, unlocked[name] and fighting)
	end
	set(fireChip, "Visible", not touch)

	-- Thanh kinh nghiệm: hết chiều ngang, ghi khi tỉ lệ đổi quá 0,2%
	local level = attr("Level", 1)
	local xpNext = attr("XpNext", 0)
	local ratio = if xpNext > 0 then math.clamp(attr("Xp", 0) / xpNext, 0, 1) elseif level > 1 then 1 else 0
	if math.abs(ratio - xpShown) > 0.002 then
		xpShown = ratio
		xpFill.Size = UDim2.new(ratio, 0, 1, -2)
	end
end

-- Cho bảng khác hỏi: có đang giữ phun hoặc vừa bị đánh không (để không tự bật cửa sổ)
function CombatHud.busy(): boolean
	return holdingBreath or Workspace:GetServerTimeNow() < hurtUntil + 4
end

return CombatHud
