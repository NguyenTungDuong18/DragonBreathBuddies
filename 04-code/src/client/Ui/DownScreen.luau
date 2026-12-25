--!strict
-- DownScreen: lúc bị hạ: ai hạ mình, vòng đếm 8 giây, nút tỉnh lại ở chuồng. Nền mờ nhẹ, không che kín cảnh.
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")

local Palette = require(script.Parent.Parent.Palette)
local Strings = require(script.Parent.Parent.Strings)
local UiKit = require(script.Parent.Parent.UiKit)
local Assign = require(script.Parent.Assign)
local Data = require(script.Parent.Data)
local Net = require(script.Parent.Net)
local Notices = require(script.Parent.Notices)

local DownScreen = {}

local DOWN_SECONDS = 8
local player = Players.LocalPlayer
local set = Assign.set
local box: Frame
local byLabel: TextLabel
local numberLabel: TextLabel
local sweep: (number) -> ()
local shownFor = 0 -- hạn tỉnh lại đang hiện, để một lần ngất chỉ chạy một vòng đếm
local lastBy = ""

local function show(untilAt: number, by: string?)
	if by then
		lastBy = by
	end
	-- Thuộc tính DownUntil có thể tới trước remote PlayerDown: tên người hạ được điền sau
	byLabel.Text = if lastBy == "" then Strings.get("DownByUnknown") else Strings.format("DownBy", Data.mobName(lastBy))
	if untilAt == shownFor then
		return
	end
	shownFor = untilAt
	Notices.clear()
	box.Visible = true
	task.spawn(function()
		while shownFor == untilAt do
			local left = untilAt - Workspace:GetServerTimeNow()
			if left <= 0 then
				break
			end
			set(numberLabel, "Text", tostring(math.ceil(left)))
			sweep(1 - math.clamp(left / DOWN_SECONDS, 0, 1))
			task.wait(0.1)
		end
		if shownFor == untilAt then
			shownFor = 0
			box.Visible = false
		end
	end)
end

local function hide()
	shownFor = 0
	lastBy = ""
	box.Visible = false
end

function DownScreen.init(gui: ScreenGui)
	box = Instance.new("Frame")
	box.Name = "BiHa"
	box.BackgroundColor3 = Palette.Elements.Ice.ink
	box.BackgroundTransparency = 0.55
	box.Size = UDim2.new(1, 0, 1, 200) -- phủ cả dải thanh Roblox
	box.Position = UDim2.fromOffset(0, -100)
	box.Active = false
	box.Visible = false
	box.ZIndex = 15
	box.Parent = gui
	local ring = UiKit.frame(box, UDim2.fromOffset(110, 110), UDim2.fromScale(0.5, 0.42), Palette.Cream, -1)
	ring.AnchorPoint = Vector2.new(0.5, 0.5)
	ring.ZIndex = 16
	UiKit.stroke(ring, Palette.Brown, 4)
	sweep = UiKit.radial(ring, Palette.Gold, 0.15)
	numberLabel = UiKit.label(ring, "", 44, Palette.Brown, UDim2.fromScale(1, 1), UDim2.new())
	numberLabel.ZIndex = 20
	byLabel = UiKit.label(box, "", 22, Palette.Cream, UDim2.new(1, -40, 0, 30), UDim2.new(0, 20, 0.42, 66))
	byLabel.ZIndex = 16
	byLabel.TextStrokeColor3 = Palette.Brown
	byLabel.TextStrokeTransparency = 0.2
	local home = UiKit.button(box, "", 19, UDim2.fromOffset(220, 48), UDim2.new(0.5, -110, 0.42, 104), Palette.Gold, Palette.Brown)
	Strings.bind(home, "WakeAtNest")
	home.ZIndex = 17
	home.Activated:Connect(function()
		Net.fire("GoToNest")
	end)
	Net.on("PlayerDown", function(event: any)
		if type(event) == "table" and event.userId == player.UserId then
			show(event.untilAt, event.by)
		end
	end)
	Net.on("PlayerUp", function(event: any)
		if type(event) == "table" and event.userId == player.UserId then
			hide()
		end
	end)
	-- Vào giữa lúc đang ngất (hoặc remote tới trễ): thuộc tính DownUntil vẫn đủ để hiện
	local function fromAttribute()
		local untilAt = player:GetAttribute("DownUntil")
		if type(untilAt) == "number" and untilAt > Workspace:GetServerTimeNow() then
			show(untilAt, nil)
		elseif untilAt == nil then
			hide()
		end
	end
	player:GetAttributeChangedSignal("DownUntil"):Connect(fromAttribute)
	fromAttribute()
end

function DownScreen.toggle() end

return DownScreen
