--!strict
-- QuestTracker: nhiệm vụ đang theo, hai dòng (tên, tiến độ) và một nút: chỉ đường, hoặc Nhận khi xong.
-- Trong mấy bước hướng dẫn đầu có thêm nút "Bỏ hướng dẫn" ngay dưới, bấm hai lần mới bỏ.
local AudioBridge = require(script.Parent.Parent.AudioBridge)
local Palette = require(script.Parent.Parent.Palette)
local ProfileStore = require(script.Parent.Parent.ProfileStore)
local Strings = require(script.Parent.Parent.Strings)
local UiKit = require(script.Parent.Parent.UiKit)
local Assign = require(script.Parent.Assign)
local Data = require(script.Parent.Data)
local Guide = require(script.Parent.Guide)
local Icons = require(script.Parent.Icons)
local Net = require(script.Parent.Net)
local Notices = require(script.Parent.Notices)
local Prefs = require(script.Parent.Prefs)
local Screen = require(script.Parent.Screen)

local QuestTracker = {}

local C = Palette.Ui
local set = Assign.set
local box: Frame
local titleLabel: TextLabel
local progressLabel: TextLabel
local nav: TextButton
local navIcon: ImageLabel
local skip: TextButton
local skipAsked = 0 -- giờ bấm lần đầu; lần hai trong SURE_SECONDS mới bỏ thật
local SURE_SECONDS = 4
local questId: string? = nil
local complete = false
local goalPlace: string? = nil

local function refresh()
	local view = ProfileStore.get()
	local id = if view and #view.dragons > 0 then view.quests.tracked else nil
	local def = if id then Data.quest(id) else nil
	local shown = def ~= nil and Prefs.get("compactHud") ~= true
	set(box, "Visible", shown)
	set(skip, "Visible", shown and def ~= nil and def.tutorial)
	if not view or not id or not def then
		questId = nil
		return
	end
	local have = view.quests.active[id] or 0
	local wasComplete = complete
	complete = have >= def.goal
	goalPlace = def.place
	-- Việc cần đếm: dòng 2 là tiến độ. Việc làm một lần: chữ được cả hai dòng
	local counted = def.goal > 1
	set(titleLabel, "Text", def.hint)
	set(titleLabel, "TextWrapped", not counted)
	set(titleLabel, "Size", UDim2.new(1, -72, 0, if counted then 24 else 48))
	set(progressLabel, "Text", if counted then `{have}/{def.goal}` else "")
	set(progressLabel, "TextColor3", if complete then C.GoodText else C.Gold)
	set(nav, "Visible", complete or goalPlace ~= nil)
	set(nav, "BackgroundColor3", if complete then C.Good else C.Button)
	if id ~= questId then
		questId = id
		if have == 0 then
			Notices.show({ title = def.line, color = C.Gold, seconds = 7, priority = 1 })
		end
	elseif complete == wasComplete then
		return
	end
	Icons.set(navIcon, if complete then "Check" else "Map")
end

function QuestTracker.init(gui: ScreenGui)
	Screen.init(gui)
	box = UiKit.plate(Screen.hud(gui), UDim2.new(), UDim2.new())
	box.Name = "NhiemVu"
	box.Visible = false
	local bar = UiKit.frame(box, UDim2.new(0, 3, 1, -10), UDim2.fromOffset(4, 5), C.Gold, 2)
	bar.Name = "Vach"
	titleLabel = UiKit.oneLine(UiKit.label(box, "", 16, C.Text, UDim2.new(1, -72, 0, 24), UDim2.fromOffset(14, 2)))
	progressLabel = UiKit.oneLine(UiKit.label(box, "", 16, C.Gold, UDim2.new(1, -72, 0, 24), UDim2.fromOffset(14, 25)))
	nav = UiKit.button(box, "", 16, UDim2.fromOffset(48, 48), UDim2.new(1, -50, 0, 2), C.Button, C.Text)
	nav.Name = "NutChiDuong"
	navIcon = UiKit.icon(nav, "Map", 32, UDim2.fromScale(0.5, 0.5), Vector2.new(0.5, 0.5))
	nav.Activated:Connect(function()
		AudioBridge.ui("Click")
		if complete and questId then
			Net.fire("ClaimQuest", questId)
		elseif goalPlace then
			Guide.navigate(goalPlace)
		end
	end)
	skip = UiKit.button(Screen.hud(gui), "", 16, UDim2.fromOffset(148, 48), UDim2.new(), C.Button, C.Text)
	skip.Name = "BoHuongDan"
	skip.TextWrapped = true
	skip.Visible = false
	Strings.bind(skip, "SkipTutorial")
	skip.Activated:Connect(function()
		AudioBridge.ui("Click")
		local asked = os.clock()
		if asked - skipAsked < SURE_SECONDS then
			Net.fire("TrackQuest", "SkipTutorial")
			return
		end
		skipAsked = asked
		Strings.bind(skip, "SkipTutorialSure")
		task.delay(SURE_SECONDS, function()
			Strings.bind(skip, "SkipTutorial")
		end)
	end)
	Screen.onChanged(function()
		local below = Screen.item("questSkip")
		skip.Position = UDim2.fromOffset(below.x, below.y)
		skip.Size = UDim2.fromOffset(below.w, below.h)
		local item = Screen.item("quest")
		box.Position = UDim2.fromOffset(item.x, item.y)
		box.Size = UDim2.fromOffset(item.w, item.h)
	end)
	ProfileStore.onChanged(refresh)
	Strings.onChanged(refresh)
	Prefs.onChanged("compactHud", refresh)
end

return QuestTracker
