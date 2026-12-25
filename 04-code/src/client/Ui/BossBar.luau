--!strict
-- BossBar: thanh máu boss trên đỉnh màn hình: tên, giai đoạn, máu (lớp trễ), và vạch phần sát thương mình đã góp so với ngưỡng 3%.
-- Chạy theo sự kiện (thuộc tính của quái đổi, remote Hits) cộng một nhịp nhìn lại mỗi nửa giây, không có vòng lặp mỗi khung.
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Mobs = require(ReplicatedStorage.DBB.Balance.Mobs)
local Palette = require(script.Parent.Parent.Palette)
local Strings = require(script.Parent.Parent.Strings)
local UiKit = require(script.Parent.Parent.UiKit)
local Assign = require(script.Parent.Assign)
local Data = require(script.Parent.Data)
local Net = require(script.Parent.Net)
local Screen = require(script.Parent.Screen)

local BossBar = {}

local THRESHOLD = Mobs.MocTinh.threshold
local SCALE = 2 -- thanh góp rộng bằng 2 lần ngưỡng
local SHOW_RADIUS = 220

local C = Palette.Ui
local player = Players.LocalPlayer
local set = Assign.set
local box: Frame
local nameLabel: TextLabel
local mineLabel: TextLabel
local hpFill: Frame
local hpLag: Frame
local hpText: TextLabel
local mineFill: Frame
local boss: Instance? = nil
local mine = 0 -- sát thương mình đã gây, cộng từ remote Hits
local shownRatio = 1
local watchers: { RBXScriptConnection } = {}

local function clearWatchers()
	for _, connection in watchers do
		connection:Disconnect()
	end
	table.clear(watchers)
end

local function number(instance: Instance, name: string, default: number): number
	local value = instance:GetAttribute(name)
	return if type(value) == "number" then value else default
end

local function refreshHp()
	local config = boss
	if not config then
		return
	end
	local hpMax = math.max(1, number(config, "HpMax", 1))
	local hp = math.clamp(number(config, "Hp", hpMax), 0, hpMax)
	local ratio = hp / hpMax
	hpFill.Size = UDim2.new(ratio, 0, 1, 0)
	if ratio < shownRatio then
		TweenService:Create(hpLag, TweenInfo.new(0.6, Enum.EasingStyle.Quad), { Size = UDim2.new(ratio, 0, 1, 0) }):Play()
	else
		hpLag.Size = hpFill.Size
	end
	shownRatio = ratio
	set(hpText, "Text", `{math.ceil(ratio * 100)}%`)
	local share = mine / hpMax
	local enough = share >= THRESHOLD
	mineFill.Size = UDim2.fromScale(math.min(1, share / (THRESHOLD * SCALE)), 1)
	set(mineFill, "BackgroundColor3", if enough then C.Gold else C.Good)
	set(mineLabel, "Text", `{if enough then "✓ " else ""}{string.format("%.1f", share * 100)}%/{THRESHOLD * 100}%`)
end

local function refreshPhase()
	local config = boss
	if not config then
		return
	end
	local immune = config:GetAttribute("Immune") == true
	local kind = (config:GetAttribute("Kind") :: string?) or "MocTinh"
	local phase = number(config, "Phase", 1)
	set(nameLabel, "Text", `{Data.mobName(kind)} · {if immune then Strings.get("BossImmune") else Strings.format("BossPhase", phase)}`)
	set(hpFill, "BackgroundColor3", if immune then C.Dim else C.Hp)
end

local function visibleFor(config: Instance): boolean
	if player:GetAttribute("Area") == "SanMocTinh" then
		return true
	end
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") then
		local at = Vector3.new(number(config, "X", 0), number(config, "Y", 0), number(config, "Z", 0))
		return (root.Position - at).Magnitude <= SHOW_RADIUS
	end
	return false
end

local function attach(config: Instance)
	if boss == config then
		return
	end
	boss = config
	mine, shownRatio = 0, 1
	clearWatchers()
	for _, name in { "Hp", "HpMax" } do
		table.insert(watchers, config:GetAttributeChangedSignal(name):Connect(refreshHp))
	end
	for _, name in { "Phase", "Immune" } do
		table.insert(watchers, config:GetAttributeChangedSignal(name):Connect(refreshPhase))
	end
	refreshPhase()
	hpLag.Size = UDim2.fromScale(1, 1)
	refreshHp()
end

-- Nhìn lại mỗi nửa giây: boss nào đang gần, có nên hiện không
local function poll()
	while true do
		local live = Data.boss()
		local found = if live and visibleFor(live) then live else nil
		if found then
			attach(found)
		elseif boss ~= nil and not (boss :: Instance).Parent then
			boss = nil
			clearWatchers()
		elseif boss ~= nil and not visibleFor(boss :: Instance) then
			boss = nil
			clearWatchers()
		end
		set(box, "Visible", boss ~= nil)
		task.wait(0.5)
	end
end

function BossBar.init(gui: ScreenGui)
	Screen.init(gui)
	box = UiKit.group(Screen.hud(gui), UDim2.new(), UDim2.new())
	box.Name = "ThanhBoss"
	box.Visible = false
	nameLabel = UiKit.oneLine(UiKit.title(box, "", 22, C.Text, UDim2.new(1, -120, 0, 24), UDim2.fromOffset(2, -4)))
	UiKit.outline(nameLabel, 2)
	mineLabel = UiKit.label(box, "", 16, C.Text, UDim2.fromOffset(116, 20), UDim2.new(1, -118, 0, 0))
	mineLabel.TextXAlignment = Enum.TextXAlignment.Right
	UiKit.outline(mineLabel, 1.5)
	local bar = UiKit.frame(box, UDim2.new(1, 0, 0, 20), UDim2.fromOffset(0, 22), C.Ink, 3)
	bar.BackgroundTransparency = 0.25
	UiKit.stroke(bar, C.Bronze, 1.5)
	local inside = UiKit.group(bar, UDim2.new(1, -4, 1, -4), UDim2.fromOffset(2, 2))
	hpLag = UiKit.frame(inside, UDim2.fromScale(1, 1), UDim2.new(), C.Flash, 2)
	hpFill = UiKit.frame(inside, UDim2.fromScale(1, 1), UDim2.new(), C.Hp, 2)
	hpFill.ZIndex = 2
	local shine = Instance.new("UIGradient")
	shine.Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.new(0.6, 0.6, 0.6))
	shine.Rotation = 90
	shine.Parent = hpFill
	for i = 1, 3 do -- vạch 25%, 50%, 75%
		UiKit.frame(inside, UDim2.new(0, 2, 1, 0), UDim2.new(i / 4, -1, 0, 0), C.Ink, 0).ZIndex = 3
	end
	hpText = UiKit.label(bar, "", 16, C.Text, UDim2.fromScale(1, 1), UDim2.new())
	hpText.ZIndex = 4
	UiKit.outline(hpText, 1.5)
	-- Thanh góp: đầy tới nửa chiều rộng là đúng ngưỡng; vạch đứng đánh dấu ngưỡng
	local mineBar = UiKit.frame(box, UDim2.new(1, 0, 0, 6), UDim2.fromOffset(0, 45), C.Ink, 3)
	mineBar.BackgroundTransparency = 0.25
	mineFill = UiKit.frame(mineBar, UDim2.fromScale(0, 1), UDim2.new(), C.Good, 3)
	UiKit.frame(mineBar, UDim2.new(0, 3, 1, 4), UDim2.new(1 / SCALE, -1, 0, -2), C.Text, 0).ZIndex = 3
	Screen.onChanged(function()
		local item = Screen.item("boss")
		box.Position = UDim2.fromOffset(item.x, item.y)
		box.Size = UDim2.fromOffset(item.w, item.h)
	end)
	Net.on("Hits", function(list: any)
		local config = boss
		if config and type(list) == "table" then
			for _, hit in list do
				if hit.id == config.Name then
					mine += hit.amount
				end
			end
			refreshHp()
		end
	end)
	Strings.onChanged(refreshPhase)
	task.spawn(poll)
end

return BossBar
