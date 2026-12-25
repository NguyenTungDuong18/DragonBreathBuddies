-- Đồ dùng chung cho bài kiểm giao diện (tests/ui) và bộ vẽ ảnh duyệt (art/ui/xem): Roblox giả đủ để dựng cây giao diện thật.
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")

local Instance, Vector2, UDim2, Color3 = roblox.Instance, roblox.Vector2, roblox.UDim2, roblox.Color3
local H = { clock = 1000, queue = {} }
local errors = {}
local function resume(thread, ...)
	local ok, err = coroutine.resume(thread, ...)
	if not ok then
		table.insert(errors, tostring(err))
	end
end
local task = {
	spawn = function(f, ...)
		local thread = if type(f) == "thread" then f else coroutine.create(f)
		resume(thread, ...)
		return thread
	end,
	delay = function(seconds, f, ...)
		table.insert(H.queue, { at = H.clock + seconds, thread = coroutine.create(f), args = { ... } })
	end,
	defer = function(f, ...)
		resume(coroutine.create(f), ...)
	end,
	wait = function(seconds)
		table.insert(H.queue, { at = H.clock + (seconds or 0), thread = coroutine.running() })
		coroutine.yield()
		return seconds or 0
	end,
}
local function newSignal()
	local listeners = {}
	local signal = {}
	function signal:Connect(f)
		local item = { f = f }
		table.insert(listeners, item)
		return { Disconnect = function()
			local i = table.find(listeners, item)
			if i then
				table.remove(listeners, i)
			end
		end }
	end
	function signal:Fire(...)
		for _, item in table.clone(listeners) do
			task.spawn(item.f, ...)
		end
	end
	signal.Once = signal.Connect
	return signal
end
local store = {}
local nextId = 0
local function dataOf(instance)
	local id = instance:GetAttribute("__id")
	if not id then
		nextId += 1
		id = nextId
		instance:SetAttribute("__id", id)
		store[id] = {}
	end
	return store[id]
end
local function signalProperty(class, name)
	roblox.implementProperty(class, name, function(instance)
		local data = dataOf(instance)
		data[name] = data[name] or newSignal()
		return data[name]
	end)
end
local defaults = {}
local function valueProperty(class, name, default)
	table.insert(defaults, { class = class, name = name, value = default })
	roblox.implementProperty(class, name, function(instance)
		local value = dataOf(instance)[name]
		if value == nil then
			return default
		end
		return value
	end, function(instance, value)
		dataOf(instance)[name] = value
	end)
end
local game = Instance.new("DataModel")
local localPlayer
for class, names in {
	RemoteEvent = { "OnClientEvent", "OnServerEvent" },
	UnreliableRemoteEvent = { "OnClientEvent", "OnServerEvent" },
	UserInputService = { "InputBegan", "InputEnded", "InputChanged" },
	GuiButton = { "Activated", "MouseButton1Down", "MouseButton1Up" },
	GuiObject = { "InputBegan", "InputEnded", "MouseEnter", "MouseLeave", "SelectionGained", "SelectionLost" },
	ValueBase = { "Changed" },
	Instance = { "ChildAdded" },
	RunService = { "Heartbeat", "RenderStepped" },
	Players = { "PlayerAdded", "PlayerRemoving" },
} do
	for _, name in names do
		signalProperty(class, name)
	end
end
valueProperty("GuiBase2d", "AbsoluteSize", Vector2.new(844, 390))
valueProperty("TextLabel", "TextFits", true) -- Roblox giả không đo chữ: coi như vừa, bài cỡ chữ tự đặt nhãn nào chật
valueProperty("TextButton", "TextFits", true)
valueProperty("TextLabel", "TextBounds", Vector2.zero)
valueProperty("TextButton", "TextBounds", Vector2.zero)
valueProperty("GuiBase2d", "AbsolutePosition", Vector2.new(0, 0))
valueProperty("UserInputService", "PreferredInput", roblox.Enum.PreferredInput.Touch)
valueProperty("GuiService", "ReducedMotionEnabled", false)
valueProperty("GuiService", "SelectedObject", nil)
valueProperty("GuiService", "TouchControlsEnabled", true)
valueProperty("GuiService", "TopbarInset", roblox.Rect.new(215, 0, 844, 58))
valueProperty("Player", "UserId", 1)
valueProperty("LocalizationService", "RobloxLocaleId", "en-us")
local function applyDefaults(instance)
	for _, item in defaults do
		if instance:IsA(item.class) then
			pcall(function()
				instance[item.name] = item.value
			end)
		end
	end
	return instance
end
local rawNew = Instance.new
local function newInstance(class)
	return applyDefaults(rawNew(class))
end
localPlayer = newInstance("Player")
for _, name in { "Players", "UserInputService", "GuiService", "LocalizationService", "RunService", "Workspace", "ReplicatedStorage", "TweenService", "StarterGui", "CollectionService" } do
	pcall(function()
		applyDefaults(game:GetService(name))
	end)
end
game:GetService("Players").LocalPlayer = localPlayer
local function propertySignal(instance, name)
	local data = dataOf(instance)
	local key = "ps_" .. name
	data[key] = data[key] or newSignal()
	return data[key]
end
roblox.implementMethod("Instance", "GetPropertyChangedSignal", function(instance, name)
	return propertySignal(instance, name)
end)
roblox.implementMethod("Instance", "GetAttributeChangedSignal", function(instance, name)
	return propertySignal(instance, "attr_" .. name)
end)
roblox.implementMethod("Instance", "WaitForChild", function(instance, name)
	return instance:FindFirstChild(name)
end)
roblox.implementMethod("RunService", "IsStudio", function()
	return true
end)
roblox.implementMethod("RunService", "IsServer", function()
	return false
end)
roblox.implementMethod("StarterGui", "SetCoreGuiEnabled", function() end)
roblox.implementMethod("Workspace", "GetServerTimeNow", function()
	return H.clock
end)
roblox.implementMethod("TweenService", "Create", function(_, instance, _, goal)
	return { Play = function()
		for key, value in goal do
			pcall(function()
				instance[key] = value
			end)
		end
	end, Cancel = function() end }
end)
roblox.implementMethod("GuiService", "GetGuiInset", function()
	return Vector2.new(0, 58), Vector2.zero
end)
roblox.implementMethod("GuiService", "Select", function() end)

-- Cây mã nguồn: shared -> ReplicatedStorage.DBB, client -> thư mục Root
local sources = {}
local function mount(path, parent, name)
	local folder = newInstance("Folder")
	folder.Name = name
	for _, entry in fs.readDir(path) do
		local full = path .. "/" .. entry
		if fs.isDir(full) then
			if not (entry == "MeshData" or entry == "Vfx" or entry == "World" or entry == "Audio" or entry == "Species" or entry == "Rider") then
				mount(full, folder, entry)
			end
		elseif entry:match("%.luau$") and not entry:match("%.client%.luau$") then
			local item = newInstance("ModuleScript")
			item.Name = entry:gsub("%.luau$", "")
			item:SetAttribute("Path", full)
			sources[full] = fs.readFile(full)
			item.Parent = folder
		end
	end
	folder.Parent = parent
	return folder
end
local replicated = game:GetService("ReplicatedStorage")
mount("src/shared", replicated, "DBB")
local remotes = newInstance("Folder")
remotes.Name = "DBBRemotes"
remotes.Parent = replicated
local remoteNames = {}
for list, class in { NAMES = "RemoteEvent", UNRELIABLE = "UnreliableRemoteEvent" } do
	local text = sources["src/shared/Remotes.luau"]:match(`local {list} = (%b\{})`):gsub("%-%-[^\n]*", "")
	for name in text:gmatch('"(%w+)"') do
		remoteNames[name] = true
		local remote = newInstance(class)
		remote.Name = name
		remote.Parent = remotes
	end
end
local root = mount("src/client", newInstance("Folder"), "Root")

local loadedModules = {}
local env
local function runModule(item)
	local path = item:GetAttribute("Path")
	if loadedModules[path] ~= nil then
		return loadedModules[path]
	end
	local scriptEnv = table.clone(env)
	scriptEnv.script = item
	local chunk = luau.load(sources[path], { debugName = path, environment = scriptEnv })
	local result = chunk()
	loadedModules[path] = result
	return result
end
env = {
	game = game,
	Instance = { new = newInstance },
	require = runModule,
	task = task,
	UDim2 = roblox.UDim2, UDim = roblox.UDim, Vector2 = roblox.Vector2, Vector3 = roblox.Vector3, Color3 = roblox.Color3,
	Font = roblox.Font, Enum = roblox.Enum, NumberSequence = roblox.NumberSequence, NumberSequenceKeypoint = roblox.NumberSequenceKeypoint,
	ColorSequence = roblox.ColorSequence, ColorSequenceKeypoint = roblox.ColorSequenceKeypoint, CFrame = roblox.CFrame, Rect = roblox.Rect,
	TweenInfo = { new = function() return {} end },
	typeof = function(value)
		return typeof(value)
	end,
	warn = function() end, print = print, os = os, math = math, string = string, table = table, pairs = pairs, ipairs = ipairs, next = next,
	pcall = pcall, error = error, select = select, tostring = tostring, tonumber = tonumber, type = type, setmetatable = setmetatable,
	getmetatable = getmetatable, assert = assert, unpack = table.unpack, rawset = rawset, rawget = rawget, utf8 = utf8, coroutine = coroutine,
	workspace = game:GetService("Workspace"), buffer = buffer, bit32 = bit32,
}

H.game, H.root, H.remotes, H.replicated, H.localPlayer = game, root, remotes, replicated, localPlayer
H.newInstance, H.dataOf, H.propertySignal, H.runModule, H.resume = newInstance, dataOf, propertySignal, runModule, resume
H.loadedModules, H.sources, H.remoteNames, H.errors = loadedModules, sources, remoteNames, errors

-- Chạy các luồng đang task.wait tới giờ hiện tại
function H.flush()
	local due = H.queue
	H.queue = {}
	for _, item in due do
		if item.at <= H.clock then
			resume(item.thread, table.unpack(item.args or {}))
		else
			table.insert(H.queue, item)
		end
	end
end

return H
