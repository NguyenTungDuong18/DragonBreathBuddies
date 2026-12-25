--!strict
-- Moment: màn chữ lớn cho khoảnh khắc (lên cấp, tiến hóa). Chỉ là chữ trên cảnh, không chặn bấm, tự tan.
local TweenService = game:GetService("TweenService")

local Palette = require(script.Parent.Parent.Palette)
local UiKit = require(script.Parent.Parent.UiKit)
local Prefs = require(script.Parent.Prefs)
local Screen = require(script.Parent.Screen)

local Moment = {}

export type Show = { title: string, lines: { string }, color: Color3, seconds: number }

local C = Palette.Ui
local FADE = 0.2
local gui: ScreenGui
local box: Frame? = nil

function Moment.init(root: ScreenGui)
	gui = root
end

-- Vạch vàng tan dần ra ngoài, hai bên chữ
local function wing(parent: Instance, side: number, color: Color3, y: number, span: number, away: number): Frame
	local line = UiKit.frame(parent, UDim2.fromOffset(span, 4), UDim2.new(0.5, side * away, 0, y), color, 0)
	line.AnchorPoint = Vector2.new(if side < 0 then 1 else 0, 0.5)
	local fade = Instance.new("UIGradient")
	fade.Transparency = if side < 0 then NumberSequence.new(1, 0) else NumberSequence.new(0, 1)
	fade.Parent = line
	return line
end

function Moment.show(show: Show)
	if box then
		box:Destroy()
	end
	local at = Screen.item("moment")
	local hero = if at.h < 150 then 48 else UiKit.TEXT.Hero
	local above = hero * 0.6 -- CanvasGroup cắt mép: chừa chỗ cho mặt trống nhô lên trên chữ
	local span = math.clamp(at.w * 0.22, 60, 320)
	local frame = Instance.new("CanvasGroup") -- mờ cả cụm một lần
	frame.Name = "KhoanhKhac"
	frame.BackgroundTransparency = 1
	frame.Position = UDim2.fromOffset(at.x, at.y - above)
	frame.Size = UDim2.fromOffset(at.w, at.h + above)
	frame.ZIndex = 14
	frame.Parent = gui
	box = frame :: any
	local y = above + hero * 0.7
	local drum = UiKit.drum(frame, UDim2.new(0.5, 0, 0, y), hero * 2.5, 0.3)
	drum.ImageColor3 = show.color
	local wings = { wing(frame, -1, show.color, y, span, hero * 2), wing(frame, 1, show.color, y, span, hero * 2) }
	local title = UiKit.title(frame, show.title, hero, C.Text, UDim2.new(1, 0, 0, hero * 1.4), UDim2.fromOffset(0, above))
	title.TextWrapped = false
	UiKit.outline(title, 3)
	local tint = Instance.new("UIGradient")
	tint.Color = ColorSequence.new(Color3.new(1, 1, 1), show.color)
	tint.Rotation = 90
	tint.Parent = title
	local scale = Instance.new("UIScale")
	scale.Parent = title
	for i, text in show.lines do
		local line = UiKit.label(frame, text, if i == 1 then UiKit.TEXT.Head else UiKit.TEXT.Body, if i == 1 then C.Text else C.Flash, UDim2.new(1, -40, 0, 26), UDim2.new(0, 20, 0, above + hero * 1.4 + (i - 1) * 26))
		UiKit.outline(line, 2)
	end
	if not Prefs.reduced() then
		frame.GroupTransparency = 1
		scale.Scale = 1.5
		local info = TweenInfo.new(0.22, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
		TweenService:Create(frame, TweenInfo.new(0.12), { GroupTransparency = 0 }):Play()
		TweenService:Create(scale, info, { Scale = 1 }):Play()
		TweenService:Create(drum, TweenInfo.new(show.seconds, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Rotation = 40 }):Play()
		for _, line in wings do
			line.Size = UDim2.fromOffset(0, 4)
			TweenService:Create(line, TweenInfo.new(0.35, Enum.EasingStyle.Quart, Enum.EasingDirection.Out), { Size = UDim2.fromOffset(span, 4) }):Play()
		end
	end
	task.delay(show.seconds - FADE, function()
		if box == (frame :: any) then
			TweenService:Create(frame, TweenInfo.new(FADE), { GroupTransparency = 1 }):Play()
		end
	end)
	task.delay(show.seconds, function()
		if box == (frame :: any) then
			box = nil
			frame:Destroy()
		end
	end)
end

return Moment
