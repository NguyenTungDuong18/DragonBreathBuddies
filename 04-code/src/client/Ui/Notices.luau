--!strict
-- Notices: băng rôn nhỏ dưới thanh boss: boss sắp ra, xuất hiện, còn 30%, bị hạ (kèm tên người đủ ngưỡng), lên cấp và "có điểm để cộng".
-- Không chặn thao tác, không bật bảng nào; nút trên băng rôn (Tới đó, Cộng điểm) là việc người chơi tự chạm.
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local AudioBridge = require(script.Parent.Parent.AudioBridge)
local Palette = require(script.Parent.Parent.Palette)
local Strings = require(script.Parent.Parent.Strings)
local UiKit = require(script.Parent.Parent.UiKit)
local Data = require(script.Parent.Data)
local Net = require(script.Parent.Net)
local Prefs = require(script.Parent.Prefs)
local Screen = require(script.Parent.Screen)

local Notices = {}

export type Message = {
	title: string,
	sub: string?,
	color: Color3,
	seconds: number,
	priority: number,
	countdownTo: number?, -- giờ server; có thì dòng phụ là đồng hồ đếm ngược
	button: { key: string, run: () -> () }?,
}

local player = Players.LocalPlayer
local box: Frame
local stroke: UIStroke
local titleLabel: TextLabel
local subLabel: TextLabel
local action: TextButton
local actionRun: (() -> ())? = nil
local current: Message? = nil
local currentId = 0
local expiresAt = 0
local MAX_NAMES = 5

local function clock(seconds: number): string
	local whole = math.max(0, math.ceil(seconds))
	return string.format("%d:%02d", whole // 60, whole % 60)
end

local function hide(id: number)
	if id ~= currentId then
		return
	end
	current = nil
	box.Visible = false
end

function Notices.visible(): boolean
	return current ~= nil
end

function Notices.clear()
	hide(currentId)
end

function Notices.show(message: Message)
	if current and current.priority > message.priority and Workspace:GetServerTimeNow() < expiresAt then
		return
	end
	current = message
	currentId += 1
	local id = currentId
	expiresAt = Workspace:GetServerTimeNow() + message.seconds
	titleLabel.Text = message.title
	subLabel.Text = message.sub or ""
	stroke.Color = message.color
	action.Visible = message.button ~= nil
	actionRun = if message.button then message.button.run else nil
	if message.button then
		action.Text = Strings.get(message.button.key)
	end
	-- Chữ và nút dùng chung một hàng: có nút thì chữ hẹp lại
	local width = if message.button then -110 else -20
	titleLabel.Size = UDim2.new(1, width, 0, if message.sub then 22 else 48)
	titleLabel.TextWrapped = message.sub == nil
	local align = if message.button or message.sub then Enum.TextXAlignment.Left else Enum.TextXAlignment.Center
	titleLabel.TextXAlignment = align
	UiKit.textSize(titleLabel, if utf8.len(message.title) :: number > 60 then 16 else 18)
	titleLabel.TextTruncate = if message.sub then Enum.TextTruncate.AtEnd else Enum.TextTruncate.None
	subLabel.Size = UDim2.new(1, width, 0, 22)
	box.Visible = true
	local item = Screen.item("banner")
	if not Prefs.reduced() then
		box.Position = UDim2.fromOffset(item.x, item.y - 16)
		TweenService:Create(box, TweenInfo.new(0.15, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Position = UDim2.fromOffset(item.x, item.y) }):Play()
	end
	AudioBridge.ui("Open")
	local countdownTo: number = message.countdownTo or 0
	task.spawn(function()
		while currentId == id do
			local left = expiresAt - Workspace:GetServerTimeNow()
			if left <= 0 then
				hide(id)
				return
			end
			if countdownTo > 0 then
				subLabel.Text = clock(countdownTo - Workspace:GetServerTimeNow())
			end
			task.wait(0.25)
		end
	end)
end

local function onBossEvent(event: any)
	if type(event) ~= "table" then
		return
	end
	local boss = Data.mobName(tostring(event.boss))
	local here = player:GetAttribute("Area") == event.area -- đang ở sân thì đã có thanh máu boss, khỏi băng rôn
	local kind = event.kind
	local goThere = {
		key = "GoThere",
		run = function()
			Net.fire("Travel", event.area)
		end,
	}
	if kind == "Soon" then
		Notices.show({
			title = Strings.format("BossSoon", boss),
			color = Palette.Gold,
			seconds = math.max(5, (event.at or 0) - Workspace:GetServerTimeNow()),
			priority = 2,
			countdownTo = event.at,
		})
	elseif kind == "Appear" and not here then
		Notices.show({ title = Strings.format("BossAppear", boss), color = Palette.Heart, seconds = 12, priority = 3, button = goThere })
	elseif kind == "Low" and not here then
		Notices.show({ title = Strings.format("BossLow", boss), color = Palette.Elements.Fire.mid, seconds = 8, priority = 2, button = goThere })
	elseif kind == "Down" then
		local names: { string } = {}
		local all = if type(event.names) == "table" then event.names else {}
		for i = 1, math.min(#all, MAX_NAMES) do
			table.insert(names, tostring(all[i]))
		end
		local more = #all - #names
		local who = table.concat(names, ", ") .. (if more > 0 then Strings.format("AndMore", more) else "")
		Notices.show({ title = Strings.format("BossDown", boss), sub = who, color = Palette.Elements.Wind.mid, seconds = 10, priority = 4 })
	elseif kind == "Reset" then
		Notices.show({ title = Strings.format("BossReset", boss), color = Palette.Brown, seconds = 5, priority = 1 })
	end
end

local function onLevelUp(event: any)
	if type(event) ~= "table" or event.userId ~= player.UserId then
		return
	end
	local points = event.points or 0
	local open: (() -> ())? = nil
	if points > 0 then
		open = function()
			local module = script.Parent:FindFirstChild("StatPanel")
			if module and module:IsA("ModuleScript") then
				local ok, panel = pcall(require, module)
				if ok then
					(panel :: any).toggle()
				end
			end
		end
	end
	Notices.show({
		title = Strings.format("LevelUpTitle", event.level or 0),
		sub = if points > 0 then Strings.format("LevelUpPoints", points) else nil,
		color = Palette.Gold,
		seconds = 6,
		priority = 1,
		button = if open then { key = "AddPoints", run = open } else nil,
	})
end

function Notices.init(gui: ScreenGui)
	Screen.init(gui)
	box = UiKit.frame(gui, UDim2.fromOffset(300, 56), UDim2.new(), Palette.Cream, 14)
	box.Name = "BangRon"
	box.Visible = false
	box.ZIndex = 8
	stroke = UiKit.stroke(box, Palette.Gold, 4)
	titleLabel = UiKit.label(box, "", 18, Palette.Brown, UDim2.new(1, -20, 0, 22), UDim2.fromOffset(10, 4))
	titleLabel.TextXAlignment = Enum.TextXAlignment.Left
	titleLabel.TextTruncate = Enum.TextTruncate.AtEnd
	titleLabel.TextWrapped = false
	subLabel = UiKit.label(box, "", 16, Palette.Brown, UDim2.new(1, -20, 0, 22), UDim2.fromOffset(10, 28))
	subLabel.TextXAlignment = Enum.TextXAlignment.Left
	subLabel.TextTruncate = Enum.TextTruncate.AtEnd
	subLabel.TextWrapped = false
	action = UiKit.button(box, "", 16, UDim2.fromOffset(92, 48), UDim2.new(1, -96, 0, 4), Palette.Gold, Palette.Brown)
	action.Visible = false
	action.Activated:Connect(function()
		AudioBridge.ui("Click")
		local run = actionRun
		hide(currentId)
		if run then
			run()
		end
	end)
	Screen.onChanged(function()
		local item = Screen.item("banner")
		box.Position = UDim2.fromOffset(item.x, item.y)
		box.Size = UDim2.fromOffset(item.w, item.h)
	end)
	Net.on("BossEvent", onBossEvent)
	Net.on("LevelUp", onLevelUp)
end

return Notices
