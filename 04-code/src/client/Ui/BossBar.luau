--!strict
-- BossBar: thanh máu boss trên đỉnh màn hình: tên, giai đoạn, máu (lớp trễ), và vạch phần sát thương mình đã góp so với ngưỡng 3%.
-- Chạy theo sự kiện (thuộc tính của quái đổi, remote Hits) cộng một nhịp nhìn lại mỗi nửa giây, không có vòng lặp mỗi khung.
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")

local Palette = require(script.Parent.Parent.Palette)
local Strings = require(script.Parent.Parent.Strings)
local UiKit = require(script.Parent.Parent.UiKit)
local Assign = require(script.Parent.Assign)
local Data = require(script.Parent.Data)
local Net = require(script.Parent.Net)
local Prefs = require(script.Parent.Prefs)
local Screen = require(script.Parent.Screen)

local BossBar = {}

local THRESHOLD = 0.03 -- ngưỡng đóng góp của boss (06 mục 7); LOI đổi thì sửa ở đây
local SCALE = 2 -- thanh góp rộng bằng 2 lần ngưỡng
local SHOW_RADIUS = 220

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
	set(mineFill, "BackgroundColor3", if enough then Palette.Gold else Palette.Elements.Wind.mid)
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
	set(hpFill, "BackgroundColor3", if immune then Palette.Sand else Palette.Heart)
end

local function visibleFor(config: Instance): boolean
	if config:GetAttribute("State") == "Purify" then
		return false
	end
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
		local folder = Net.mobs()
		local found: Instance? = nil
		if folder then
			for _, config in folder:GetChildren() do
				if config:GetAttribute("Kind") == "MocTinh" and visibleFor(config) then
					found = config
					break
				end
			end
		end
		if found then
			attach(found)
		elseif boss ~= nil and not (boss :: Instance).Parent then
			boss = nil
			clearWatchers()
		elseif boss ~= nil and not visibleFor(boss :: Instance) then
			boss = nil
			clearWatchers()
		end
		set(box, "Visible", boss ~= nil and Prefs.get("hideHud") ~= true)
		task.wait(0.5)
	end
end

function BossBar.init(gui: ScreenGui)
	Screen.init(gui)
	box = UiKit.frame(gui, UDim2.fromOffset(360, 52), UDim2.new(), Palette.Cream, 14)
	box.Name = "ThanhBoss"
	box.Visible = false
	UiKit.stroke(box, Palette.Brown, 3)
	nameLabel = UiKit.label(box, "", 16, Palette.Brown, UDim2.new(0.6, 0, 0, 20), UDim2.fromOffset(10, 2))
	nameLabel.TextXAlignment = Enum.TextXAlignment.Left
	nameLabel.TextTruncate = Enum.TextTruncate.AtEnd
	nameLabel.TextWrapped = false
	mineLabel = UiKit.label(box, "", 16, Palette.Brown, UDim2.new(0.4, -20, 0, 20), UDim2.new(0.6, 10, 0, 2))
	mineLabel.TextXAlignment = Enum.TextXAlignment.Right
	local bar = UiKit.frame(box, UDim2.new(1, -20, 0, 18), UDim2.fromOffset(10, 22), Palette.Brown, 9)
	bar.ClipsDescendants = true
	hpLag = UiKit.frame(bar, UDim2.fromScale(1, 1), UDim2.new(), Palette.Cream, 0)
	hpFill = UiKit.frame(bar, UDim2.fromScale(1, 1), UDim2.new(), Palette.Heart, 0)
	hpFill.ZIndex = 2
	hpText = UiKit.label(bar, "", 16, Palette.Cream, UDim2.fromScale(1, 1), UDim2.new())
	hpText.ZIndex = 3
	hpText.TextStrokeColor3 = Palette.Brown
	hpText.TextStrokeTransparency = 0.2
	-- Thanh góp: đầy tới nửa chiều rộng là đúng ngưỡng; vạch đứng đánh dấu ngưỡng
	local mineBar = UiKit.frame(box, UDim2.new(1, -20, 0, 8), UDim2.new(0, 10, 0, 42), Palette.Brown, 4)
	mineFill = UiKit.frame(mineBar, UDim2.fromScale(0, 1), UDim2.new(), Palette.Elements.Wind.mid, 4)
	UiKit.frame(mineBar, UDim2.new(0, 3, 1, 4), UDim2.new(1 / SCALE, -1, 0, -2), Palette.Cream, 0).ZIndex = 3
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
