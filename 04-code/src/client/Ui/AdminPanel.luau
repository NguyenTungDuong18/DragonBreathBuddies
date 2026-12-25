--!strict
-- AdminPanel: phần Thử nghiệm của bảng admin (06 mục 23): cấp, vàng, nguyên liệu, gọi boss, gọi quái, bất tử, tới khu, hiện vùng va chạm.
-- Chỉ dựng khi server đặt thuộc tính IsAdmin lên Player; giao diện KHÔNG là hàng rào, mọi lệnh server tự kiểm quyền lại (AdminAction).
local Players = game:GetService("Players")

local AudioBridge = require(script.Parent.Parent.AudioBridge)
local Palette = require(script.Parent.Parent.Palette)
local PanelKit = require(script.Parent.Parent.PanelKit)
local Strings = require(script.Parent.Parent.Strings)
local UiKit = require(script.Parent.Parent.UiKit)
local Data = require(script.Parent.Data)
local Net = require(script.Parent.Net)
local Screen = require(script.Parent.Screen)

local AdminPanel = {}

local C = Palette.Ui
local AUDIO: { [string]: string } = {
	Roar = "Gầm", Wind = "Gió bay", Egg = "Trứng nở", Breath = "Hơi thở", Hit = "Trúng đòn", Skill = "Chiêu",
	Mob = "Quái", Boss = "Mộc Tinh", Moment = "Lên cấp", Ui = "Giao diện",
}
local player = Players.LocalPlayer
local window: PanelKit.Window? = nil
local opener: TextButton? = nil
local gui: ScreenGui
local MATERIALS = { "NhuaThieng", "SuongQuen", "LaTre" }
local MOBS = { "MangTinh", "CuMoc", "TreGay", "TreTramDot" }
local godOn, boxesOn = false, false
local materialIndex, mobIndex = 1, 1

local function send(action: string, args: { [string]: any })
	AudioBridge.ui("Click")
	Net.fire("AdminAction", action, args)
end

local function number(box: TextBox, default: number): number
	return math.clamp(math.floor(tonumber(box.Text) or default), 0, 1000000)
end

local function build()
	local built = PanelKit.window(gui, "BangAdmin", "AdminTitle", 600, 330, 600, 330)
	window = built
	local body = built.body
	local function button(key: string, x: number, y: number, w: number, color: Color3?): TextButton
		local new = UiKit.button(body, "", 17, UDim2.fromOffset(w, 48), UDim2.fromOffset(x, y), color or C.Button, if color == C.Gold then C.Ink else C.Text)
		Strings.bind(new, key)
		return new
	end
	local function input(x: number, y: number, w: number, text: string): TextBox
		local box = Instance.new("TextBox")
		box.Size = UDim2.fromOffset(w, 48)
		box.Position = UDim2.fromOffset(x, y)
		box.BackgroundColor3 = C.Ink
		box.Text = text
		box.ClearTextOnFocus = false
		box.PlaceholderText = "0"
		box.TextSize = 18
		box.TextColor3 = C.Text
		box.FontFace = Font.fromEnum(Enum.Font.BuilderSans)
		box.Parent = body
		UiKit.corner(box, 4)
		UiKit.stroke(box, C.Line, 1)
		return box
	end
	-- Hàng 1: cấp và vàng
	local level = input(0, 0, 92, "20")
	button("AdminSetLevel", 98, 0, 170).Activated:Connect(function()
		send("SetLevel", { value = number(level, 1) })
	end)
	local gold = input(290, 0, 120, "5000")
	button("AdminAddGold", 416, 0, 152).Activated:Connect(function()
		send("AddGold", { value = number(gold, 0) })
	end)
	-- Hàng 2: nguyên liệu (bấm đổi loại)
	local amount = input(0, 54, 92, "10")
	local kind = button("", 98, 54, 170)
	kind.Text = Strings.get("Item_" .. MATERIALS[materialIndex])
	kind.Activated:Connect(function()
		materialIndex = materialIndex % #MATERIALS + 1
		kind.Text = Strings.get("Item_" .. MATERIALS[materialIndex])
	end)
	button("AdminAddItem", 290, 54, 278, C.Gold).Activated:Connect(function()
		send("AddItem", { id = MATERIALS[materialIndex], value = number(amount, 1) })
	end)
	-- Hàng 3: gọi boss, gọi quái
	button("AdminSpawnBoss", 0, 108, 268, C.Bad).Activated:Connect(function()
		send("SpawnBoss", { kind = "MocTinh" })
	end)
	local mob = button("", 290, 108, 134)
	mob.Text = Data.mobName(MOBS[mobIndex])
	mob.Activated:Connect(function()
		mobIndex = mobIndex % #MOBS + 1
		mob.Text = Data.mobName(MOBS[mobIndex])
	end)
	button("AdminSpawnMob", 430, 108, 138, C.Good).Activated:Connect(function()
		send("SpawnMob", { kind = MOBS[mobIndex], count = 3 })
	end)
	-- Hàng 4: bất tử, vùng va chạm, tiếng A/B
	local god = button("AdminGodOff", 0, 162, 137)
	god.Activated:Connect(function()
		godOn = not godOn
		Strings.bind(god, if godOn then "AdminGodOn" else "AdminGodOff")
		send("God", { value = godOn })
	end)
	local boxes = button("AdminBoxesOff", 143, 162, 137)
	boxes.Activated:Connect(function()
		boxesOn = not boxesOn
		Strings.bind(boxes, if boxesOn then "AdminBoxesOn" else "AdminBoxesOff")
		send("ShowHitboxes", { value = boxesOn })
	end)
	-- Cùng hàng: nghe thử hai phương án của từng nhóm tiếng, chỉ trên máy mình
	local groupIndex = 0
	local groupButton, pickButton = button("", 287, 162, 137), button("", 430, 162, 138)
	local function showAudio(group: string?)
		groupButton.Text = Strings.format("AdminAudio", if group then AUDIO[group] or group else Strings.get("AdminAudioNone"))
		pickButton.Text = Strings.format("AdminAudioPick", if group then AudioBridge.abGet(group) else "-")
		UiKit.enable(pickButton, group ~= nil)
	end
	groupButton.Activated:Connect(function()
		local groups = AudioBridge.abGroups() -- hỏi lúc bấm: lúc dựng bảng tiếng có thể chưa nạp xong
		groupIndex = if #groups > 0 then groupIndex % #groups + 1 else 0
		showAudio(groups[groupIndex])
	end)
	pickButton.Activated:Connect(function()
		local group = AudioBridge.abGroups()[groupIndex]
		if group then
			AudioBridge.abSet(group, if AudioBridge.abGet(group) == "A" then "B" else "A")
			showAudio(group)
		end
	end)
	showAudio(nil)
	-- Hàng 5: tới khu
	for i, area in Data.areas() do
		local width = 134
		local go = UiKit.button(body, Strings.get("Area_" .. area.id), 16, UDim2.fromOffset(width, 48), UDim2.fromOffset((i - 1) * 144, 216), C.Cool, C.Text)
		go.TextWrapped = true
		go.Activated:Connect(function()
			send("Teleport", { area = area.id })
		end)
	end
end

local function sync()
	local admin = player:GetAttribute("IsAdmin") == true
	if admin and not opener then
		build()
		local pill = UiKit.button(gui, "", 16, UDim2.fromOffset(48, 48), UDim2.new(), C.Panel, C.Gold)
		pill.Name = "NutAdmin"
		UiKit.icon(pill, "Flask", 28, UDim2.fromScale(0.5, 0.5), Vector2.new(0.5, 0.5))
		pill.Activated:Connect(AdminPanel.toggle)
		Screen.onChanged(function()
			local item = Screen.item("admin")
			pill.Position, pill.Size = UDim2.fromOffset(item.x, item.y), UDim2.fromOffset(item.w, item.h)
		end)
		opener = pill
	elseif not admin and opener then
		-- Mất quyền: bỏ nút, đóng và hủy bảng
		opener:Destroy()
		opener = nil
		if window then
			if PanelKit.isOpen(window) then
				PanelKit.close(true)
			end
			window.overlay:Destroy()
			window = nil
		end
	end
end

function AdminPanel.init(screenGui: ScreenGui)
	gui = screenGui
	player:GetAttributeChangedSignal("IsAdmin"):Connect(sync)
	sync()
end

function AdminPanel.toggle()
	if window then
		PanelKit.toggle(window)
	end
end

return AdminPanel
