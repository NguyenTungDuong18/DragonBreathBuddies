--!strict
-- QuestTracker: nhiệm vụ đang theo, hai dòng (tên, tiến độ) và một nút: chỉ đường, hoặc Nhận khi xong.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local AudioBridge = require(script.Parent.Parent.AudioBridge)
local Palette = require(script.Parent.Parent.Palette)
local ProfileStore = require(script.Parent.Parent.ProfileStore)
local Strings = require(script.Parent.Parent.Strings)
local UiKit = require(script.Parent.Parent.UiKit)
local Types = require(ReplicatedStorage.DBB.Types)
local Assign = require(script.Parent.Assign)
local Data = require(script.Parent.Data)
local Guide = require(script.Parent.Guide)
local Net = require(script.Parent.Net)
local Prefs = require(script.Parent.Prefs)
local Screen = require(script.Parent.Screen)

local QuestTracker = {}

local set = Assign.set
local box: Frame
local titleLabel: TextLabel
local progressLabel: TextLabel
local nav: TextButton
local navIcon: Frame
local questId: string? = nil
local complete = false
local goalArea: string? = nil

local function nameOf(id: string): string
	local key = "Quest_" .. id
	local text = Strings.get(key)
	return if text == key then id else text
end

local function pick(view: Types.ProfileView): string?
	local quests = view.quests
	if quests.tracked and quests.active[quests.tracked] ~= nil then
		return quests.tracked
	end
	local first: string? = nil
	for id in quests.active do
		if first == nil or id < first then
			first = id
		end
	end
	return first
end

local function refresh()
	local view = ProfileStore.get() :: Types.ProfileView?
	if not view then
		set(box, "Visible", false)
		return
	end
	local id = pick(view)
	questId = id
	set(box, "Visible", id ~= nil and Prefs.get("compactHud") ~= true and Prefs.get("hideHud") ~= true)
	if not id then
		return
	end
	local def = Data.quest(id)
	local have = view.quests.active[id] or 0
	local goal = if def and def.goal then def.goal else nil
	goalArea = if def then def.area else nil
	complete = goal ~= nil and have >= goal
	set(titleLabel, "Text", nameOf(id))
	local detailKey = "Quest_" .. id .. "_goal"
	local detail = if Strings.get(detailKey) ~= detailKey then Strings.format(detailKey, have, goal or 0) elseif goal then `{have}/{goal}` else tostring(have)
	set(progressLabel, "Text", detail)
	set(progressLabel, "TextColor3", if complete then Palette.Elements.Wind.dark else Palette.Brown)
	set(nav, "Visible", complete or goalArea ~= nil)
	set(nav, "BackgroundColor3", if complete then Palette.Gold else Palette.Elements.Wind.light)
	navIcon:ClearAllChildren()
	if complete then
		UiKit.icon(navIcon, "Check", 32, UDim2.fromScale(0.5, 0.5), Vector2.new(0.5, 0.5))
	else
		UiKit.icon(navIcon, "Map", 32, UDim2.fromScale(0.5, 0.5), Vector2.new(0.5, 0.5))
	end
end

function QuestTracker.init(gui: ScreenGui)
	Screen.init(gui)
	box = UiKit.frame(gui, UDim2.fromOffset(236, 52), UDim2.new(), Palette.Cream, 12)
	box.Name = "NhiemVu"
	box.BackgroundTransparency = 0.12
	box.Visible = false
	UiKit.stroke(box, Palette.Brown, 2)
	titleLabel = UiKit.label(box, "", 16, Palette.Brown, UDim2.new(1, -66, 0, 24), UDim2.fromOffset(8, 2))
	titleLabel.TextXAlignment = Enum.TextXAlignment.Left
	titleLabel.TextTruncate = Enum.TextTruncate.AtEnd
	titleLabel.TextWrapped = false
	progressLabel = UiKit.label(box, "", 16, Palette.Brown, UDim2.new(1, -66, 0, 24), UDim2.fromOffset(8, 26))
	progressLabel.TextXAlignment = Enum.TextXAlignment.Left
	progressLabel.TextTruncate = Enum.TextTruncate.AtEnd
	progressLabel.TextWrapped = false
	nav = UiKit.button(box, "", 16, UDim2.fromOffset(48, 48), UDim2.new(1, -50, 0, 2), Palette.Elements.Wind.light, Palette.Brown)
	nav.Name = "NutChiDuong"
	navIcon = Instance.new("Frame")
	navIcon.BackgroundTransparency = 1
	navIcon.Size = UDim2.fromScale(1, 1)
	navIcon.Parent = nav
	nav.Activated:Connect(function()
		AudioBridge.ui("Click")
		if complete and questId then
			Net.fire("ClaimQuest", questId)
		elseif goalArea then
			Guide.navigate(goalArea)
		end
	end)
	Screen.onChanged(function()
		local item = Screen.item("quest")
		box.Position = UDim2.fromOffset(item.x, item.y)
		box.Size = UDim2.fromOffset(item.w, item.h)
	end)
	ProfileStore.onChanged(refresh)
	Strings.onChanged(refresh)
	Prefs.onChanged("compactHud", refresh)
end

function QuestTracker.toggle()
	if box then
		box.Visible = not box.Visible
	end
end

return QuestTracker
