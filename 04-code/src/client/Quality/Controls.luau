--!strict
-- Controls: các điều khiển của bảng Cài đặt: thanh kéo, công tắc, chọn nhiều nấc, đổi phím, nút lớn.
-- Dùng được bằng chuột, chạm và tay cầm (thanh kéo có nút - và + để chỉnh bằng tay cầm). Mỗi điều khiển trả về update để vẽ lại.
local UserInputService = game:GetService("UserInputService")

local Palette = require(script.Parent.Parent.Palette)
local UiKit = require(script.Parent.Parent.UiKit)

local Controls = {}

export type Item = { frame: GuiObject, update: () -> () }
export type Choice = { value: string, label: string }

local ROW = 60
local BTN = 48 -- nút chạm tối thiểu 48 điểm
local LABEL_FRACTION = 0.42

-- Làm tròn về bội của step rồi kẹp vào [min, max]
function Controls.snap(value: number, min: number, max: number, step: number): number
	local snapped = min + math.floor((value - min) / step + 0.5) * step
	return math.clamp(math.floor(snapped * 1000 + 0.5) / 1000, min, max)
end

local function row(parent: Instance, order: number, label: string, height: number?): (Frame, Frame)
	local frame = UiKit.frame(parent, UDim2.new(1, -10, 0, height or ROW), UDim2.new(), Palette.Sand, 14)
	frame.LayoutOrder = order
	UiKit.stroke(frame, Palette.Brown, 2)
	local text = UiKit.label(frame, label, 18, Palette.Brown, UDim2.new(LABEL_FRACTION, -14, 1, 0), UDim2.fromOffset(14, 0))
	text.TextXAlignment = Enum.TextXAlignment.Left
	local area = Instance.new("Frame")
	area.BackgroundTransparency = 1
	area.Size = UDim2.new(1 - LABEL_FRACTION, -12, 1, 0)
	area.Position = UDim2.fromScale(LABEL_FRACTION, 0)
	area.Parent = frame
	return frame, area
end

local function smallButton(parent: Instance, text: string, size: UDim2, position: UDim2): TextButton
	local button = UiKit.button(parent, text, 20, size, position, Palette.Cream, Palette.Brown)
	button.AnchorPoint = Vector2.new(0, 0.5)
	return button
end

function Controls.header(parent: Instance, order: number, text: string): Item
	local label = UiKit.label(parent, text, 22, Palette.Brown, UDim2.new(1, -10, 0, 36), UDim2.new())
	label.LayoutOrder = order
	label.TextXAlignment = Enum.TextXAlignment.Left
	return { frame = label, update = function() end }
end

function Controls.note(parent: Instance, order: number, text: () -> string): Item
	local label = UiKit.label(parent, text(), 16, Palette.Brown, UDim2.new(1, -10, 0, 28), UDim2.new())
	label.LayoutOrder = order
	label.TextXAlignment = Enum.TextXAlignment.Left
	return {
		frame = label,
		update = function()
			label.Text = text()
		end,
	}
end

export type SliderOptions = {
	label: string,
	min: number,
	max: number,
	step: number,
	get: () -> number,
	set: (number) -> (),
	format: (number) -> string,
}

function Controls.slider(parent: Instance, order: number, o: SliderOptions): Item
	local frame, area = row(parent, order, o.label)
	local minus = smallButton(area, "-", UDim2.fromOffset(BTN, BTN), UDim2.new(0, 0, 0.5, 0))
	local plus = smallButton(area, "+", UDim2.fromOffset(BTN, BTN), UDim2.new(1, -BTN - 58, 0.5, 0))
	local value = UiKit.label(area, "", 18, Palette.Brown, UDim2.fromOffset(56, BTN), UDim2.new(1, -56, 0.5, -BTN / 2))
	-- Vùng bắt chuột và chạm cao 40 để dễ trúng; thanh thật chỉ dày 12
	local hit = Instance.new("TextButton")
	hit.Text = ""
	hit.AutoButtonColor = false
	hit.BackgroundTransparency = 1
	hit.Size = UDim2.new(1, -2 * BTN - 66, 0, 40)
	hit.Position = UDim2.new(0, BTN + 4, 0.5, -20)
	hit.Parent = area
	local track = UiKit.frame(hit, UDim2.new(1, -16, 0, 12), UDim2.new(0, 8, 0.5, -6), Palette.Cream, -1)
	UiKit.stroke(track, Palette.Brown, 2)
	local fill = UiKit.frame(track, UDim2.fromScale(0, 1), UDim2.new(), Palette.Elements.Wind.mid, -1)
	local thumb = UiKit.frame(track, UDim2.fromOffset(28, 28), UDim2.fromScale(0, 0.5), Palette.Gold, -1)
	thumb.AnchorPoint = Vector2.new(0.5, 0.5)
	UiKit.stroke(thumb, Palette.Brown, 3)

	local function update()
		local now = o.get()
		local t = (now - o.min) / (o.max - o.min)
		fill.Size = UDim2.fromScale(t, 1)
		thumb.Position = UDim2.fromScale(t, 0.5)
		value.Text = o.format(now)
	end
	local function commit(new: number)
		new = Controls.snap(new, o.min, o.max, o.step)
		if new ~= o.get() then
			o.set(new)
		end
		update()
	end
	minus.Activated:Connect(function()
		commit(o.get() - o.step)
	end)
	plus.Activated:Connect(function()
		commit(o.get() + o.step)
	end)

	local dragging = false
	local function fromX(x: number)
		local t = math.clamp((x - track.AbsolutePosition.X) / math.max(track.AbsoluteSize.X, 1), 0, 1)
		commit(o.min + t * (o.max - o.min))
	end
	local scroll = frame:FindFirstAncestorOfClass("ScrollingFrame")
	local function stop()
		dragging = false
		if scroll then
			scroll.ScrollingEnabled = true
		end
	end
	hit.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging = true
			if scroll then
				scroll.ScrollingEnabled = false -- kéo ngang không làm cuộn bảng
			end
			fromX(input.Position.X)
		end
	end)
	UserInputService.InputChanged:Connect(function(input)
		if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
			fromX(input.Position.X)
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			stop()
		end
	end)
	update()
	return { frame = frame, update = update }
end

function Controls.toggle(parent: Instance, order: number, label: string, get: () -> boolean, set: (boolean) -> (), onText: string, offText: string): Item
	local frame, area = row(parent, order, label)
	local button = smallButton(area, "", UDim2.fromOffset(120, BTN), UDim2.new(1, -120, 0.5, 0))
	local function update()
		local on = get()
		button.Text = if on then onText else offText
		button.BackgroundColor3 = if on then Palette.Elements.Wind.light else Palette.Cream
	end
	button.Activated:Connect(function()
		set(not get())
		update()
	end)
	update()
	return { frame = frame, update = update }
end

-- Chọn một trong vài nấc: mỗi nấc là một nút, nấc đang chọn tô màu
function Controls.choice(parent: Instance, order: number, label: string, options: { Choice }, get: () -> string, set: (string) -> ()): Item
	local frame, area = row(parent, order, label)
	local buttons: { TextButton } = {}
	local width = 1 / #options
	local function update()
		local current = get()
		for i, option in options do
			buttons[i].BackgroundColor3 = if option.value == current then Palette.Elements.Wind.light else Palette.Cream
		end
	end
	for i, option in options do
		local button = smallButton(area, option.label, UDim2.new(width, -4, 0, BTN), UDim2.new(width * (i - 1), 2, 0.5, 0))
		button.TextSize = 17
		button.TextWrapped = true
		button.Activated:Connect(function()
			set(option.value)
			update()
		end)
		buttons[i] = button
	end
	update()
	return { frame = frame, update = update }
end

-- Dòng đổi phím: nút hiện tên phím, bấm thì gọi onPress (bảng Cài đặt bắt phím kế tiếp)
function Controls.keybind(parent: Instance, order: number, label: string, get: () -> string, onPress: () -> ()): Item
	local frame, area = row(parent, order, label)
	local button = smallButton(area, "", UDim2.fromOffset(150, BTN), UDim2.new(1, -150, 0.5, 0))
	button.Activated:Connect(function()
		onPress()
	end)
	local function update()
		button.Text = get()
	end
	update()
	return { frame = frame, update = update }
end

-- Nút lớn kèm một dòng giải thích (Máy yếu)
function Controls.big(parent: Instance, order: number, title: () -> string, info: string, active: () -> boolean, onClick: () -> ()): Item
	local button = UiKit.button(parent, "", 22, UDim2.new(1, -10, 0, 88), UDim2.new(), Palette.Cream, Palette.Brown)
	button.LayoutOrder = order
	local head = UiKit.label(button, "", 24, Palette.Brown, UDim2.new(1, -24, 0, 34), UDim2.fromOffset(12, 6))
	local line = UiKit.label(button, info, 16, Palette.Brown, UDim2.new(1, -24, 0, 40), UDim2.fromOffset(12, 42))
	for _, label in { head, line } do
		label.TextXAlignment = Enum.TextXAlignment.Left
		label.TextYAlignment = Enum.TextYAlignment.Top
	end
	local function update()
		head.Text = title()
		button.BackgroundColor3 = if active() then Palette.Elements.Wind.light else Palette.Cream
	end
	button.Activated:Connect(function()
		onClick()
		update()
	end)
	update()
	return { frame = button, update = update }
end

-- Nút một dòng (Về mặc định)
function Controls.button(parent: Instance, order: number, text: () -> string, onClick: () -> ()): Item
	local button = UiKit.button(parent, text(), 20, UDim2.new(1, -10, 0, BTN + 4), UDim2.new(), Palette.Cream, Palette.Brown)
	button.LayoutOrder = order
	button.Activated:Connect(function()
		onClick()
	end)
	return {
		frame = button,
		update = function()
			button.Text = text()
		end,
	}
end

return Controls
