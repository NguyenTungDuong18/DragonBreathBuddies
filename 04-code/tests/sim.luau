-- Chạy thử toàn bộ server + client trong một "Roblox giả" (lune), không cần Roblox Studio.
-- Chạy: tools/lune run tests/sim.luau          (thiếu mọi module: rồng tạm, hiệu ứng tạm)
--       tools/lune run tests/sim.luau fakes    (module giả đúng giao diện hợp đồng)
--       tools/lune run tests/sim.luau real     (DragonAnimator và YouthAnimator thật, mesh giả)
--       tools/lune run tests/sim.luau soak     (thêm hiệu ứng thật, chơi lặp nhiều vòng để tìm rò rỉ)
-- Chỉ kiểm tra luồng logic và tên thuộc tính; hình ảnh và vật lý vẫn phải xem trong Studio.
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")
local KarstShape = require("../src/server/World/KarstShape")
local Instance, Vector3, CFrame, Vector2 = roblox.Instance, roblox.Vector3, roblox.CFrame, roblox.Vector2

local mode = require("@lune/process").args[1]
local useFakes = mode == "fakes"
local soak = mode == "soak" -- chơi dài, tìm thứ cứ tăng mãi (lag theo thời gian)
local useReal = mode == "real" or soak -- animator thật, chỉ giả phần dựng mesh

-- ===== Đồng hồ ảo =====
local clock = 1000
local queue = {}
local errors, warnings = {}, {}
local function resume(thread, ...)
	local ok, err = coroutine.resume(thread, ...)
	if not ok then
		table.insert(errors, tostring(err) .. "\n" .. debug.traceback(thread))
	end
end
local task = {}
function task.spawn(f, ...)
	local thread = if type(f) == "thread" then f else coroutine.create(f)
	resume(thread, ...)
	return thread
end
function task.delay(seconds, f, ...)
	table.insert(queue, { at = clock + seconds, thread = coroutine.create(f), args = { ... } })
end
function task.defer(f, ...)
	task.delay(0, f, ...)
end
function task.wait(seconds)
	table.insert(queue, { at = clock + (seconds or 0), thread = coroutine.running(), args = {} })
	coroutine.yield()
	return seconds or 0
end

-- ===== Signal và kho dữ liệu phụ cho Instance =====
local signals = {} -- mọi signal còn sống, để bài "soak" đếm kết nối
local function newSignal(owner)
	local listeners = {}
	table.insert(signals, { owner = owner, listeners = listeners })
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
	return signal
end
local nextId = 0
local extra = {}
local function dataOf(instance)
	local id = instance:GetAttribute("__id")
	if not id then
		nextId += 1
		id = nextId
		instance:SetAttribute("__id", id)
		extra[id] = {}
	end
	return extra[id]
end
local function signalProperty(class, name)
	roblox.implementProperty(class, name, function(instance)
		local data = dataOf(instance)
		data[name] = data[name] or newSignal(instance)
		return data[name]
	end)
end
-- lune biết thuộc tính nhưng nhiều cái không có giá trị mặc định, nên phải tự gán khi tạo Instance
local defaults = {}
local parts = {}
local playerList = {}
local function applyDefaults(instance)
	for _, item in defaults do
		if instance:IsA(item.class) then
			pcall(function()
				instance[item.name] = item.value
			end)
		end
	end
	if instance:IsA("BasePart") then
		table.insert(parts, instance)
	end
	return instance
end
local function syncPositions()
	for _, part in parts do
		pcall(function() -- khối đứng yên: đồng bộ một lần là đủ (bản đồ có hàng nghìn khối)
			part.Position = part.CFrame.Position
		end)
	end
	table.clear(parts)
	for _, player in playerList do
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		if root then
			root.Position = root.CFrame.Position
		end
	end
end
local function valueProperty(class, name, default)
	if default ~= nil then
		table.insert(defaults, { class = class, name = name, value = default })
	end
	roblox.implementProperty(class, name, function(instance)
		local value = dataOf(instance)[name]
		if value == nil then
			return if type(default) == "function" then default(instance) else default
		end
		return value
	end, function(instance, value)
		dataOf(instance)[name] = value
	end)
end

local game = Instance.new("DataModel")
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local UserInputService = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local localPlayer = nil
local isStudio = true
local watchers = {}
local effects = { breath = {}, tornado = {} }

for class, names in {
	RemoteEvent = { "OnServerEvent", "OnClientEvent" },
	UnreliableRemoteEvent = { "OnServerEvent", "OnClientEvent" },
	Players = { "PlayerAdded", "PlayerRemoving" },
	RunService = { "Heartbeat", "RenderStepped" },
	UserInputService = { "InputBegan", "InputEnded", "InputChanged", "WindowFocusReleased", "JumpRequest" },
	Player = { "CharacterAdded" },
	GuiButton = { "Activated", "MouseButton1Down", "MouseButton1Up", "MouseEnter", "MouseLeave", "SelectionGained", "SelectionLost" },
	GuiObject = { "InputBegan", "InputEnded", "InputChanged" },
	ValueBase = { "Changed" },
	Instance = { "ChildAdded", "ChildRemoved", "Destroying" },
	ProximityPrompt = { "Triggered" },
} do
	for _, name in names do
		signalProperty(class, name)
	end
end
valueProperty("Player", "Character", nil)
valueProperty("Player", "UserId", 0)
valueProperty("Player", "DisplayName", "Bạn")
valueProperty("Humanoid", "Health", 100)
valueProperty("Humanoid", "MoveDirection", Vector3.zero)
valueProperty("Humanoid", "Jump", false)
valueProperty("Humanoid", "PlatformStand", false)
valueProperty("Humanoid", "AutoRotate", true)
valueProperty("Humanoid", "FloorMaterial", roblox.Enum.Material.Plastic)
valueProperty("Sound", "IsLoaded", true)
valueProperty("Sound", "TimeLength", 2)
valueProperty("Player", "CameraMinZoomDistance", 0.5)
valueProperty("Player", "CameraMaxZoomDistance", 128)
valueProperty("Bone", "Transform", CFrame.new())
valueProperty("Motor6D", "C0", CFrame.new())
valueProperty("BasePart", "AssemblyLinearVelocity", Vector3.zero)
valueProperty("BasePart", "AssemblyAngularVelocity", Vector3.zero)
valueProperty("BasePart", "CFrame", CFrame.new())
table.insert(defaults, { class = "BasePart", name = "Position", value = Vector3.zero })
valueProperty("BasePart", "LocalTransparencyModifier", 0)
valueProperty("Attachment", "WorldCFrame", CFrame.new())
valueProperty("Attachment", "WorldPosition", Vector3.zero)
valueProperty("GuiBase2d", "AbsoluteSize", Vector2.new(1280, 720))
valueProperty("UserInputService", "PreferredInput", roblox.Enum.PreferredInput.KeyboardAndMouse)
valueProperty("UserInputService", "TouchEnabled", false)
valueProperty("UserInputService", "GamepadEnabled", false)
valueProperty("GuiService", "ReducedMotionEnabled", false)
valueProperty("GuiService", "TopbarInset", roblox.Rect.new(0, 0, 1280, 58))
valueProperty("GuiService", "SelectedObject", nil)
valueProperty("LocalizationService", "RobloxLocaleId", "en-us")
valueProperty("Players", "RespawnTime", 5)
valueProperty("Workspace", "CurrentCamera", nil)
valueProperty("Camera", "ViewportSize", Vector2.new(1280, 720))
valueProperty("UserInputService", "MouseBehavior", roblox.Enum.MouseBehavior.LockCenter)
roblox.implementProperty("Players", "LocalPlayer", function()
	return localPlayer
end)

for _, name in { "Players", "Workspace", "UserInputService", "GuiService", "LocalizationService" } do
	applyDefaults(game:GetService(name))
end
local rawInstance = Instance
Instance = { new = function(class)
	return applyDefaults(rawInstance.new(class))
end }

local method = roblox.implementMethod
method("Players", "GetPlayers", function()
	return table.clone(playerList)
end)
method("Players", "GetPlayerByUserId", function(_, userId)
	for _, player in playerList do
		if player.UserId == userId then
			return player
		end
	end
	return nil
end)
method("StarterGui", "SetCoreGuiEnabled", function() end)
method("RunService", "IsStudio", function()
	return isStudio
end)
method("Camera", "ViewportPointToRay", function(camera) -- luôn là tâm màn hình
	return { Origin = camera.CFrame.Position, Direction = camera.CFrame.LookVector }
end)
method("Camera", "WorldToViewportPoint", function(camera, point)
	local v = camera.CFrame:PointToObjectSpace(point)
	return Vector3.new(640 + v.X * 10, 360 - v.Y * 10, -v.Z), v.Z < 0
end)
method("GuiService", "GetGuiInset", function()
	return Vector2.zero, Vector2.zero
end)
method("UserInputService", "GetMouseLocation", function()
	return Vector2.new(640, 360)
end)
method("Player", "GetNetworkPing", function()
	return 0.05
end)
method("UserInputService", "IsMouseButtonPressed", function()
	return false
end)
local renderSteps: { [string]: (number) -> () } = {}
local renderPriority = {}
method("RunService", "BindToRenderStep", function(_, name, priority, fn)
	renderSteps[name] = fn
	renderPriority[name] = priority
end)
method("RunService", "UnbindFromRenderStep", function(_, name)
	renderSteps[name] = nil
end)
method("RunService", "IsServer", function()
	return true
end)
method("Workspace", "BulkMoveTo", function(_, list, frames)
	for i, part in list do
		part.CFrame = frames[i]
	end
end)
method("Workspace", "GetServerTimeNow", function()
	return clock
end)
-- Mặt đất giả: sân tròn cộng với đúng công thức đảo đá mà WorldBuilder ghi vào Terrain
local function rockAt(x, y, z)
	local best, found = -100, nil
	for _, islet in KarstShape.ISLETS do
		if math.abs(x - islet.x) < islet.reach and math.abs(z - islet.z) < islet.reach and y < islet.top then
			local depth = KarstShape.depth(islet, x, y, z)
			if depth > best then
				best, found = depth, islet
			end
		end
	end
	return best, found
end
local function groundAt(x, y, z, depth)
	local yard = if x * x + z * z < 3600 and y > 0.2 then 0.2 else -math.huge
	local bottom = math.max(yard, y - depth)
	local height = y
	while height > math.max(bottom, -5) do
		if rockAt(x, height, z) > 0 then
			return height
		end
		height -= 1.5
	end
	return if yard >= y - depth then yard else nil
end
local raycastHook = nil -- bài kiểm tra có thể dựng "bức tường" tạm để thử camera tránh vật che
method("Workspace", "Raycast", function(_, origin, direction)
	if raycastHook then
		local hit = raycastHook(origin, direction)
		if hit then
			return hit
		end
	end
	if Vector3.new(direction.X, 0, direction.Z).Magnitude > 0.3 * direction.Magnitude then -- tia ngang: dò dọc theo tia
		for d = 0, direction.Magnitude, 1.5 do
			local p = origin + direction.Unit * d
			if (p.Y < 0.2 and p.X * p.X + p.Z * p.Z < 3600) or rockAt(p.X, p.Y, p.Z) > 0 then
				return { Position = p, Normal = Vector3.yAxis, Instance = Workspace.Terrain }
			end
		end
		return nil
	end
	local y = groundAt(origin.X, origin.Y, origin.Z, -direction.Y)
	return if y then { Position = Vector3.new(origin.X, y, origin.Z), Normal = Vector3.yAxis, Instance = Workspace.Terrain } else nil
end)
method("Workspace", "Spherecast", function(_, origin, radius, direction)
	local length = direction.Magnitude
	for d = 0, length, 1.5 do
		local p = origin + direction.Unit * d
		local depth, islet = rockAt(p.X, p.Y, p.Z)
		if islet and depth > -radius then
			if d == 0 then
				return nil
			end
			local function at(dx, dy, dz)
				return KarstShape.depth(islet, p.X + dx, p.Y + dy, p.Z + dz)
			end
			local g = Vector3.new(at(-1, 0, 0) - at(1, 0, 0), at(0, -1, 0) - at(0, 1, 0), at(0, 0, -1) - at(0, 0, 1))
			return { Distance = d, Position = p, Normal = if g.Magnitude > 1e-4 then g.Unit else -direction.Unit }
		end
	end
	return nil
end)
local keysDown = {}
method("UserInputService", "IsKeyDown", function(_, code)
	return keysDown[code.Name] == true
end)
method("UserInputService", "IsGamepadButtonDown", function()
	return false
end)
method("UserInputService", "GetFocusedTextBox", function()
	return nil
end)
method("Humanoid", "ChangeState", function(humanoid, state)
	dataOf(humanoid).state = state
end)
method("Humanoid", "GetState", function(humanoid)
	return dataOf(humanoid).state or roblox.Enum.HumanoidStateType.Running
end)
method("Terrain", "SetMaterialColor", function() end)
method("Terrain", "FillBlock", function() end)
method("Terrain", "SetMaterialSlot", function() end)
method("Terrain", "ReadVoxelChannels", function()
	local function grid(depth)
		return setmetatable({}, { __index = function(t, k)
			local v = if depth > 1 then grid(depth - 1) else nil
			rawset(t, k, v)
			return v
		end })
	end
	return { LiquidOccupancy = {}, SolidMaterialIndex = grid(3), SolidOccupancy = {} }
end)
method("Terrain", "WriteVoxelChannels", function() end)
method("Instance", "WaitForChild", function(instance, name, timeout)
	local started = clock
	while true do
		local child = instance:FindFirstChild(name)
		if child or (timeout and clock - started > timeout) then
			return child
		end
		task.wait()
	end
end)
local function watch(instance, read)
	local signal = newSignal(instance)
	table.insert(watchers, { instance = instance, read = read, last = read(), signal = signal })
	return signal
end
method("Instance", "GetAttributeChangedSignal", function(instance, name)
	return watch(instance, function()
		return instance:GetAttribute(name)
	end)
end)
method("Instance", "GetPropertyChangedSignal", function(instance)
	return newSignal(instance)
end)
method("PVInstance", "GetPivot", function(model)
	return model.HumanoidRootPart.CFrame
end)
local pivots = 0 -- số lần server dịch chuyển nhân vật
method("PVInstance", "PivotTo", function(model, cf)
	if model:IsA("BasePart") then
		model.CFrame = cf
		return
	end
	if not model:FindFirstChild("HumanoidRootPart") then
		return -- trứng, đồ trang trí: không phải nhân vật
	end
	pivots += 1
	model.HumanoidRootPart.CFrame = cf
end)
local tagged = {}
-- Service này trùng tên hàm có sẵn của lune nên dùng bảng Lua thay thế
local collectionService = {
	AddTag = function(_, instance, tag)
		table.insert(tagged, { instance = instance, tag = tag })
	end,
	GetTagged = function(_, tag)
		local list = {}
		for _, item in tagged do
			if item.tag == tag then
				table.insert(list, item.instance)
			end
		end
		return list
	end,
	GetInstanceAddedSignal = newSignal,
	GetInstanceRemovedSignal = newSignal,
}
method("ParticleEmitter", "Emit", function() end)
method("Beam", "SetTextureOffset", function() end)
for _, name in { "Play", "Stop", "Pause" } do method("Sound", name, function() end) end
method("ParticleEmitter", "Clear", function() end)
method("Trail", "Clear", function() end)
method("TweenService", "Create", function(_, instance, _info, goal)
	for name in goal do
		local _ = instance[name] -- báo lỗi nếu thuộc tính không tồn tại
	end
	return { Play = function() end }
end)
method("Debris", "AddItem", function(_, instance, seconds)
	task.delay(seconds, function()
		instance:Destroy()
	end)
end)
for _, class in { "RemoteEvent", "UnreliableRemoteEvent" } do
	method(class, "FireServer", function(remote, ...)
		remote.OnServerEvent:Fire(localPlayer, ...)
	end)
	method(class, "FireAllClients", function(remote, ...)
		remote.OnClientEvent:Fire(...)
	end)
	method(class, "FireClient", function(remote, player, ...)
		if player.UserId == localPlayer.UserId then
			remote.OnClientEvent:Fire(...)
		end
	end)
end

-- ===== Nạp mã nguồn thành cây ModuleScript =====
local sources = {}
local function mount(path, parent, name)
	local folder = Instance.new("Folder")
	folder.Name = name
	for _, entry in fs.readDir(path) do
		local full = path .. "/" .. entry
		if fs.isDir(full) then
			-- Module của đội khác: chỉ nạp ở chế độ real, còn lại thử cảnh vắng mặt
			if (entry ~= "Vfx" or soak) and (useReal or path:find("server") or not table.find({ "Species", "Audio", "Mobs" }, entry)) then
				mount(full, folder, entry)
			end
		elseif (soak or not entry:find("^Vfx")) and (useReal or not path:find("MeshData")) and (useReal or (entry ~= "DragonAnimator.luau" and entry ~= "YouthAnimator.luau" and entry ~= "AdultAnimator.luau")) then
			local base, class = entry:gsub("%.luau$", ""), "ModuleScript"
			if base:find("%.server$") or base:find("%.client$") then
				base, class = base:gsub("%.%a+$", ""), if base:find("server") then "Script" else "LocalScript"
			end
			local item = Instance.new(class)
			item.Name = base
			item:SetAttribute("Path", full)
			item.Parent = folder
			sources[full] = fs.readFile(full)
			if base == "MobService" then -- lune không cho đọc Instance đã Destroy; ở đây chỉ gỡ khỏi cây, frame() báo ChildRemoved
				sources[full] = sources[full]:gsub("([%w%.]+):Destroy%(%)", "%1.Parent = nil")
			elseif base == "WorldBuilder" then
				-- Ghi Terrain mất nửa phút và đã có tests/world, tests/bamboo lo: ở đây chỉ dùng công thức độ cao
				sources[full] = sources[full]:gsub("(local function write%a+%(islet: KarstShape%.Islet%)\n)", "%1	do return end\n")
			end
		end
	end
	folder.Parent = parent
	return folder
end
local loaded = {}
local env
local meshLoader = { create = function(data)
	local part = Instance.new("MeshPart")
	local made = {}
	for i, info in data.bones or {} do
		local bone = Instance.new("Bone")
		bone.Name = info.name
		bone.Parent = if info.parent and info.parent > 0 then made[info.parent] else part
		made[i] = bone
	end
	return part
end }
local function runScript(item)
	local path = item:GetAttribute("Path")
	local scriptEnv = table.clone(env)
	scriptEnv.script = item
	local chunk = luau.load(sources[path], { debugName = path, environment = scriptEnv })
	return chunk()
end
-- Kho DataStore giả, mỗi lần gọi mất 0.2 giây
local stored = {}
local closeServer = nil
local dataStoreService = { GetDataStore = function()
	return { UpdateAsync = function(_, storeKey, transform)
		task.wait(0.2)
		local result = transform(stored[storeKey])
		if result ~= nil then
			stored[storeKey] = result
		end
	end }
end }
local worldReady = false
local eggRoll = 0 -- 0 = Thường; đặt số khác để ép độ hiếm
env = {
	game = {
		GameId = 1, -- "đã đăng" để DataStoreBackend chạy với kho giả bên dưới
		PlaceId = 1,
		JobId = "job1",
		GetService = function(_, name)
			return if name == "CollectionService" then collectionService elseif name == "DataStoreService" then dataStoreService else game:GetService(name)
		end,
		BindToClose = function(_, f)
			closeServer = f
		end,
	},
	workspace = Workspace,
	Instance = Instance,
	task = task,
	os = { time = function()
		return math.floor(clock)
	end, clock = function()
		return clock
	end },
	warn = function(...)
		table.insert(warnings, table.concat({ ... }, " "))
	end,
	RaycastParams = { new = function()
		return {}
	end },
	TweenInfo = { new = function()
		return {}
	end },
	Random = { new = function()
		return {
			NextNumber = function(_, a, b)
				if not a and worldReady then
					return eggRoll
				end
				return (a or 0) + math.random() * ((b or 1) - (a or 0))
			end,
			NextInteger = function(_, a, b)
				return math.random(a, b)
			end,
		}
	end },
	require = function(item)
		if useReal and item.Name == "MeshLoader" then
			return meshLoader
		end
		if item:GetAttribute("Fake") then
			return effects.modules[item.Name]
		end
		local path = item:GetAttribute("Path")
		if not loaded[path] then
			loaded[path] = { runScript(item) }
			if item.Name == "CombatService" then -- giữ lại đối tượng của server để bài thử chỉnh máu, miễn thương
				local new = loaded[path][1].new
				loaded[path][1].new = function(...)
					effects.combat = new(...)
					return effects.combat
				end
			end
		end
		return loaded[path][1]
	end,
}
for name, value in roblox do
	env[name] = env[name] or value
end

-- ChildAdded và ChildRemoved của kho quái (lune không tự bắn)
local mobFolder, mobKnown = nil, {}
local function syncMobFolder()
	mobFolder = mobFolder or game:GetService("ReplicatedStorage"):FindFirstChild("DBBMobs")
	if not mobFolder then
		return
	end
	local now = {}
	for _, item in mobFolder:GetChildren() do
		now[item.Name] = item
		if not mobKnown[item.Name] then
			mobFolder.ChildAdded:Fire(item)
		end
	end
	for name, item in mobKnown do
		if not now[name] then
			mobFolder.ChildRemoved:Fire(item)
		end
	end
	mobKnown = now
end
local function frame(dt)
	clock += dt
	syncPositions()
	local due = {}
	for i = #queue, 1, -1 do
		if queue[i].at <= clock then
			table.insert(due, table.remove(queue, i))
		end
	end
	table.sort(due, function(a, b)
		return a.at < b.at
	end)
	for _, item in due do
		if coroutine.status(item.thread) == "suspended" then
			resume(item.thread, table.unpack(item.args))
		end
	end
	RunService.Heartbeat:Fire(dt)
	syncMobFolder()
	for _, watcher in watchers do
		local value = watcher.read()
		if value ~= watcher.last then
			watcher.last = value
			watcher.signal:Fire()
		end
	end
	RunService.RenderStepped:Fire(dt)
	local names = {}
	for name in renderSteps do
		table.insert(names, name)
	end
	table.sort(names, function(a, b)
		return renderPriority[a] < renderPriority[b]
	end)
	for _, name in names do
		local fn = renderSteps[name]
		if fn then
			local ok, err = pcall(fn, dt)
			if not ok then
				table.insert(errors, name .. ": " .. tostring(err))
			end
		end
	end
	-- Vật lý tối giản: LinearVelocity đẩy nhân vật, đá chặn lại; rời rồng giữa trời thì rơi
	for _, player in playerList do
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if root then
			local mover = root:FindFirstChildOfClass("LinearVelocity")
			local turner = root:FindFirstChildOfClass("AlignOrientation")
			local position = root.CFrame.Position
			if mover then
				local velocity = mover.VectorVelocity
				local goal = position + velocity * dt
				if rockAt(goal.X, goal.Y, goal.Z) > -1 then
					goal, velocity = position, Vector3.zero
				end
				root.CFrame = CFrame.new(goal) * (if turner then turner.CFrame else root.CFrame).Rotation
				root.AssemblyLinearVelocity = velocity
			elseif dataOf(root).falls then
				local velocity = root.AssemblyLinearVelocity - Vector3.new(0, 196 * dt, 0)
				local ground = groundAt(position.X, position.Y, position.Z, 4)
				local humanoid = character:FindFirstChildOfClass("Humanoid")
				if ground then
					velocity = Vector3.zero
					position = Vector3.new(position.X, ground + 3, position.Z)
					humanoid.FloorMaterial = roblox.Enum.Material.Plastic
				else
					if position.Y < -4 then
						velocity = Vector3.zero -- nổi trên mặt nước
					end
					humanoid.FloorMaterial = roblox.Enum.Material.Air
				end
				root.AssemblyLinearVelocity = velocity
				root.CFrame = root.CFrame.Rotation + (position + velocity * dt)
			end
		end
	end
end
local function advance(seconds, eachFrame, rate)
	rate = rate or 30
	for _ = 1, math.ceil(seconds * rate) do
		frame(1 / rate)
		if eachFrame then
			eachFrame()
		end
	end
end

local function addPlayer(userId, name, at)
	local player = Instance.new("Player")
	player.Name = name
	player.UserId = userId
	player.DisplayName = name
	local gui = Instance.new("Folder")
	gui.Name = "PlayerGui"
	gui.Parent = player
	local character = Instance.new("Model")
	character.Name = name
	local root = Instance.new("Part")
	root.Name = "HumanoidRootPart"
	root.CFrame = CFrame.new(at)
	root.Position = at
	root.Parent = character
	local torso = Instance.new("Part")
	torso.Name = "LowerTorso"
	torso.Parent = character
	local joint = Instance.new("Motor6D")
	joint.Name = "Root"
	joint.Parent = torso
	Instance.new("Humanoid").Parent = character
	character.Parent = Workspace
	player.Character = character
	player.Parent = Players
	table.insert(playerList, player)
	return player, root
end
local function key(code, begin)
	keysDown[code] = begin
	local input = { KeyCode = roblox.Enum.KeyCode[code], UserInputType = roblox.Enum.UserInputType.Keyboard }
	local signal = if begin then UserInputService.InputBegan else UserInputService.InputEnded
	signal:Fire(input, false)
end
local function remote(name)
	return game:GetService("ReplicatedStorage").DBBRemotes[name]
end
local passed, failed = 0, 0
local reported = 0
local function check(name, condition, detail)
	for i = reported + 1, math.min(#errors, reported + 2) do
		print("       lỗi chạy: " .. table.concat(errors[i]:sub(1, 260):split("\n"), " | ")) -- in ngay chỗ nó xảy ra
	end
	reported = #errors
	if condition then
		passed += 1
		print("  OK   " .. name)
	else
		failed += 1
		print("  LỖI  " .. name .. " -> " .. tostring(detail))
	end
end

-- ===== Kịch bản =====
mount("src/shared", game:GetService("ReplicatedStorage"), "DBB")
local server = mount("src/server", game:GetService("ServerScriptService"), "DBB")
local client = Instance.new("Folder")
client.Parent = game:GetService("StarterPlayer")
client = mount("src/client", client, "DBB")
if not useReal then
	for _, look in { "Baby", "Youth" } do
		for _, element in { "Fire", "Ice", "Storm", "Wind" } do
			local item = Instance.new("ModuleScript")
			item.Name = "Dragon" .. look .. element
			item.Parent = game:GetService("ReplicatedStorage").DBB.MeshData
		end
	end
end
local camera = Instance.new("Camera")
camera.CFrame = CFrame.new(0, 10, 40)
Workspace.CurrentCamera = camera

-- Module giả đúng giao diện trong 06-tai-lieu/08-HOP-DONG-MOC-6-7.md để kiểm tra cách gọi; phần đầu kịch bản dùng bản tạm
if useFakes then
	local calls = effects
	calls.egg = {}
	calls.cues = {}
	calls.modules = {
		DragonAnimator = { new = function(element, _parent, quality)
			assert(element and quality)
			task.wait(2) -- dựng chậm: rồng tạm phải hiện trước
			local dragon = { cf = CFrame.new() }
			function dragon:SetTarget(cf)
				self.cf = cf
			end
			function dragon:SetState(state)
				assert(table.find({ "Idle", "Run", "Breath", "Happy", "Sleep" }, state))
				calls.state = state
			end
			function dragon:GetMouth()
				return self.cf * CFrame.new(0, 3, -2)
			end
			function dragon:Update(dt)
				if calls.breakDragon then
					calls.breakDragon = false
					error("thử lỗi rồng")
				end
				assert(dt > 0)
			end
			function dragon:Destroy()
				calls.destroyed = (calls.destroyed or 0) + 1
			end
			calls.dragons = (calls.dragons or 0) + 1
			return dragon
		end },
		YouthAnimator = { new = function(element, _parent, quality)
			assert(element and quality)
			task.wait(0.5)
			local dragon = { cf = CFrame.new(), lean = 0, state = "Idle", rootRest = Vector3.new(0, 2.3, 0) }
			function dragon:SetTarget(cf)
				-- giống bản thật: khi bay thì đích là tâm thân
				local air = self.state == "Fly" or self.state == "FlyFast" or self.state == "Hover"
				self.cf = if air then cf * CFrame.new(-self.rootRest) else cf
			end
			function dragon:SetState(state)
				assert(table.find({ "Idle", "Run", "Breath", "Happy", "Sleep", "Fly", "FlyFast", "Hover" }, state), state)
				self.state = state
				calls.youthState = state
				calls.youthStates = calls.youthStates or {}
				calls.youthStates[state] = true
			end
			function dragon:SetFlight(velocity, turn)
				assert(math.abs(turn) <= 1 and velocity.Magnitude < 90)
				self.lean = turn
				calls.maxTurn = math.max(calls.maxTurn or 0, math.abs(turn))
			end
			function dragon:SetBreathing(on)
				calls.youthBreathed = calls.youthBreathed or on
			end
			function dragon:SetRidden(on)
				self.ridden = on
				calls.ridden = on
			end
			function dragon:GetSeat()
				return self.cf * CFrame.Angles(0, 0, -self.lean * 0.3) * CFrame.new(0, 4.2, -1)
			end
			function dragon:GetMouth()
				return self.cf * CFrame.new(0, 4, -6)
			end
			function dragon:Update(dt)
				if calls.breakDragon then
					calls.breakDragon = false
					error("thử lỗi rồng")
				end
				assert(dt > 0)
			end
			function dragon:Destroy()
				calls.youthDestroyed = (calls.youthDestroyed or 0) + 1
			end
			calls.youths = (calls.youths or 0) + 1
			calls.lastYouth = dragon
			return dragon
		end },
		Breath = { start = function(element, getMouth, getTarget, quality, reduced)
			local entry = { element = element, on = true, mouth = getMouth(), target = getTarget() }
			assert(quality and reduced ~= nil)
			table.insert(calls.breath, entry)
			return { Stop = function()
				entry.on = false
			end }
		end },
		EggView = { new = function(element, rarity, parent, quality)
			assert(element and parent and quality and rarity == nil, "không được lộ độ hiếm")
			local egg = {}
			for _, name in { "SetPose", "SetCrack", "Wobble", "Glow", "Open", "Update", "Destroy" } do
				egg[name] = function()
					calls.egg[name] = (calls.egg[name] or 0) + 1
				end
			end
			return egg
		end },
		HatchFx = {
			crack = function(cf, element, rarity, step, opts)
				assert(cf and element and rarity and opts.quality and step >= 1 and step <= 3)
				calls.cracks = (calls.cracks or 0) + 1
			end,
			burst = function(cf, element, rarity, opts)
				assert(cf and element and rarity and opts.quality)
				calls.bursts = (calls.bursts or 0) + 1
			end,
			pillar = function(position, rarity, opts)
				assert(position and opts and (rarity == "Legendary" or rarity == "Mythic"))
				calls.pillars = (calls.pillars or 0) + 1
			end,
		},
		AudioController = {
			init = function() end,
			step = function(dt)
				assert(dt > 0)
			end,
			ui = function(name)
				assert(table.find({ "Click", "Open", "Close", "Error", "Buy" }, name))
			end,
			setMusic = function(on)
				calls.music = on
			end,
			setSound = function() end,
			cue = function(kind, at)
				assert(typeof(at) == "CFrame")
				table.insert(calls.cues, { name = kind, at = clock })
			end,
		},
		FireTornado = { play = function(position, opts)
			assert(#opts.from == 2)
			table.insert(calls.tornado, { position = position, opts = opts })
		end },
	}
	local homes = {}
	for _, name in { "Vfx", "Species", "Audio" } do
		homes[name] = Instance.new("Folder")
		homes[name].Name = name
		homes[name].Parent = client
	end
	local place = { DragonAnimator = client, YouthAnimator = client, EggView = homes.Species, AudioController = homes.Audio }
	for name in calls.modules do
		local fake = Instance.new("ModuleScript")
		fake.Name = name
		fake:SetAttribute("Fake", true)
		fake.Parent = place[name] or homes.Vfx
	end
end

local me, myRoot = addPlayer(-1, "Player1", Vector3.new(-21, 3, 10)) -- id âm như khi thử nhiều người trong Studio
localPlayer = me
Players.LocalPlayer = me
task.spawn(runScript, server.Main)
assert(#errors == 0, errors[1])
syncPositions()
local ended = 0
remote("BreathEnded").OnClientEvent:Connect(function()
	ended += 1
end)
task.spawn(runScript, client.Main)
assert(#errors == 0, errors[1])
advance(0.5)
local gui = me.PlayerGui:FindFirstChild("DBBGui")
-- Cảnh nở có giao diện riêng (thanh đen, nút Bỏ qua, thẻ tên) nằm trong DBBHatchUi
local function hatchUi() return me.PlayerGui:FindFirstChild("DBBHatchUi") :: any end
local function hatchCard() local ui = hatchUi() return if ui then ui:FindFirstChild("TheNoTrung") else nil end
check("giao diện hiện và bảng chọn rồng mở", gui and gui.ChonRong.Visible, "không có gui")
check("nhân vật có sẵn được đưa về chỗ xuất phát", (myRoot.Position - Vector3.new(0, 4, 20)).Magnitude < 1, myRoot.Position)
key("E", true)
advance(1)
check("chưa chọn rồng thì không thổi được", #effects.breath == 0 and ended == 0, "đã thổi")
key("E", false)

local hatched = {}
remote("Hatched").OnClientEvent:Connect(function(p)
	table.insert(hatched, p)
end)
worldReady = true
local function tap(button)
	button.Activated:Fire()
end

if soak then
	-- Chơi lặp cùng một chuỗi việc. Sau vài vòng làm nóng, mọi con số phải đứng yên: cái gì tăng đều là rò rỉ.
	local function census()
		local count = { ["việc hẹn giờ"] = #queue }
		-- Destroy trong Roblox tự ngắt kết nối, nên chỉ đếm signal của Instance còn nằm trong game
		for _, signal in signals do
			local ok, live = pcall(function()
				-- Thẻ rồng trong bảng Rồng: mỗi vòng ấp thêm một con thì thêm một thẻ là đúng, giống phần đếm Instance bên dưới
				return signal.owner and signal.owner:IsDescendantOf(game) and not signal.owner:IsDescendantOf(gui.BangRong)
			end)
			if ok and live then
				local name = "kết nối của " .. signal.owner.ClassName .. ":" .. signal.owner.Name
				count[name] = (count[name] or 0) + #signal.listeners
			end
		end
		for _, root in { Workspace, me, game:GetService("SoundService"), game:GetService("Lighting"), game:GetService("ReplicatedStorage").DBBMobs } do
			for _, item in root:GetDescendants() do
				local name = item.ClassName .. ":" .. (if item.ClassName == "Configuration" then "Quai" else item.Name)
				if item.ClassName == "Beam" or item.ClassName == "Attachment" or item.ClassName == "Frame" then
					name ..= " trong " .. (if item.Parent then item.Parent.Name else "?")
				end
				if not item:IsDescendantOf(gui.BangRong) then -- mỗi vòng ấp thêm một con nên bảng Rồng thêm một thẻ là đúng
					count[name] = (count[name] or 0) + 1
				end
			end
		end
		return count
	end
	local function press(name, seconds)
		key(name, true)
		advance(seconds or 0.1)
		key(name, false)
		advance(0.2)
	end
	local character = me.Character
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	tap(gui.ChonRong:FindFirstChild("The_Fire", true) or gui.ChonRong:FindFirstChildWhichIsA("TextButton", true))
	advance(12)
	local go = me.PlayerGui:FindFirstChild("DiThoi", true)
	if go then
		tap(go)
	end
	advance(2)
	check("bắt đầu chơi được", me:GetAttribute("Element") ~= nil, "chưa có rồng")
	local function debugAction(action)
		advance(0.4)
		remote("DebugAction"):FireServer(action)
		advance(0.2)
	end
	for _ = 1, 2 do -- Bé lên Thiếu niên rồi Trưởng thành
		for _ = 1, 8 do
			debugAction("Grow")
		end
		debugAction("Evolve")
		advance(10)
	end
	check("đã lên Trưởng thành", me:GetAttribute("Stage") == "Adult", me:GetAttribute("Stage"))
	-- Lỗi 24/12: màn leo lên bị các thanh gợi ý che và rồng nằm sát mép dưới màn hình
	press("F")
	advance(0.9)
	do
		local cf, root = camera.CFrame, character:FindFirstChild("HumanoidRootPart").CFrame.Position
		local angle = math.deg(math.acos(math.clamp(cf.LookVector:Dot((root - cf.Position).Unit), -1, 1)))
		check("màn leo lên: người ở gần giữa khung hình", angle < 22, `lệch {angle} độ`)
		local shown = {}
		for _, item in gui:GetDescendants() do
			if item:IsA("TextLabel") and item.Text:find("Space: bay") and item.Parent.Visible then
				table.insert(shown, item.Text)
			end
		end
		check("màn leo lên: ẩn thanh nhắc phím", me:GetAttribute("Mounted") == true and #shown == 0, shown[1] or "chưa cưỡi")
	end
	advance(4)
	press("F")
	advance(3)
	local mostMobs = 0
	local function round(i)
		press("F")
		advance(4)
		press("Space", 1.5)
		humanoid.MoveDirection = Vector3.new(0, 0, -1)
		advance(2)
		humanoid.MoveDirection = Vector3.zero
		press("E", 1.5)
		press("C", 2.5)
		press("F")
		advance(3)
		humanoid.MoveDirection = Vector3.new(1, 0, 0)
		advance(1)
		humanoid.MoveDirection = Vector3.zero
		-- Đánh nhau trong rừng: phun (tự lên rồng), chiêu, hạ được con nào hay con đó; rồi về Quảng trường
		debugAction("God")
		debugAction("Mana")
		debugAction("BiaRung")
		advance(1.5)
		local MobView = loaded["src/client/Combat/MobView.luau"][1]
		key("E", true)
		for second = 1, 14 do
			local best, bestD = nil, 60
			for _, info in MobView.list() do
				local d = (info.ground - character.HumanoidRootPart.CFrame.Position).Magnitude
				if info.alive and d < bestD then
					best, bestD = info, d
				end
			end
			if best then
				camera.CFrame = CFrame.lookAt(character.HumanoidRootPart.CFrame.Position + Vector3.new(0, 8, 0), best.position)
			end
			if second % 5 == 1 then
				press("R")
			elseif second % 7 == 2 then
				press("V")
			end
			advance(1)
		end
		key("E", false)
		for _ = 1, 15 do -- vừa đánh thì server chưa cho đi
			debugAction("Plaza")
			advance(0.6)
			if me:GetAttribute("Area") == nil then
				break
			end
		end
		mostMobs = math.max(mostMobs, #game:GetService("ReplicatedStorage").DBBMobs:GetChildren())
		press(if i % 2 == 0 then "J" else "K")
		advance(9)
		local later = me.PlayerGui:FindFirstChild("DeSau", true)
		if later then
			tap(later)
		end
		advance(0.5)
		tap(gui.ThanhMenu.NutBook)
		advance(1.5)
		tap(gui.ThanhMenu.NutBook)
		tap(gui.ThanhMenu.NutDragons)
		advance(1.5)
		tap(gui.ThanhMenu.NutDragons)
		press("C")
		advance(3)
	end
	local function timed()
		local from = os.clock()
		advance(5)
		return (os.clock() - from) / 150 * 1000
	end
	for i = 1, 4 do
		round(i)
	end
	collectgarbage("count")
	local before, cost0, memory0 = census(), timed(), collectgarbage("count")
	for i = 5, 10 do
		round(i)
	end
	local after, cost1, memory1 = census(), timed(), collectgarbage("count")
	local leaks = {}
	for name, n in after do
		local grown = n - (before[name] or 0)
		-- Dải trong bảng vệt báo tăng theo số vệt chồng nhau, không theo thời gian: canh bằng trần số bảng (kho giữ 8, thêm 4 đang hiện)
		local board = name:find("trong VetBao", 1, true) ~= nil or name == "Part:VetBao"
		if board and (after["Part:VetBao"] or 0) <= 12 then
			continue
		end
		if grown >= 5 then -- 6 vòng mà tăng từ 5 trở lên thì coi như mỗi vòng để sót một cái
			table.insert(leaks, string.format("%s %d -> %d", name, before[name] or 0, n))
		end
	end
	table.sort(leaks)
	for _, line in leaks do
		print("       tăng mãi: " .. line)
	end
	print(string.format("       mỗi khung %.2f -> %.2f ms (lune), bộ nhớ %.0f -> %.0f KB", cost0, cost1, memory0, memory1))
	check("chơi lâu không có Instance, kết nối hay hẹn giờ nào cứ tăng mãi", #leaks == 0, table.concat(leaks, "; "))
	-- Lỗi 24/12: ngọn lửa và hào quang đổi Size mỗi khung hình, mỗi cỡ là một bản mesh mới nên game lag dần.
	-- Đứng yên cạnh rồng 6 giây và nhìn cỡ của mọi mesh trong từng khung hình.
	local meshes = {}
	for _, item in Workspace:GetDescendants() do
		if item.ClassName == "MeshPart" then
			table.insert(meshes, { part = item, last = item.Size, kinds = {}, count = 0 })
		end
	end
	local changes, worst, worstName = 0, 0, ""
	advance(6, function()
		for _, mesh in meshes do
			local size = mesh.part.Size
			if size ~= mesh.last then
				mesh.last = size
				changes += 1
				if not mesh.kinds[tostring(size)] then
					mesh.kinds[tostring(size)] = true
					mesh.count += 1
					if mesh.count > worst then
						worst, worstName = mesh.count, mesh.part.Name
					end
				end
			end
		end
	end)
	print(string.format("       đứng yên 6 giây, %d mesh: %d lần đổi cỡ, nhiều nhất %d cỡ (%s)", #meshes, changes, worst, worstName))
	check("mỗi mesh chỉ dùng vài cỡ cố định", #meshes > 50 and worst <= 20, `{#meshes} mesh, {worst} cỡ ở {worstName}`)
	print("       nhiều nhất " .. mostMobs .. " con quái cùng lúc")
	check("chơi lâu script mỗi khung không chậm dần", cost1 < cost0 * 1.35, cost1 / cost0)
	check("không có lỗi chạy nào", #errors == 0, errors[1])
	local seen = {}
	for _, text in warnings do
		text = text:split("\n")[1]
		if not seen[text] then
			seen[text] = true
			print("  warn: " .. text)
		end
	end
	print(string.format("Kết quả chơi dài: %d đạt, %d lỗi", passed, failed))
	if failed > 0 then
		error("Có test lỗi", 0)
	end
	return
end
-- Ấp một quả hệ này rồi chọn làm rồng chính (thay cho việc đổi hệ ở mốc 2)
local function take(player, element)
	advance(1.6)
	player.leaderstats["Vảy Vàng"].Value += 60
	local count = #hatched
	remote("HatchEgg").OnServerEvent:Fire(player, element)
	advance(0.1)
	local new = hatched[count + 1]
	assert(new and new.element == element, "không ấp được trứng " .. element)
	remote("SelectDragon").OnServerEvent:Fire(player, new.dragonId)
	return new
end
remote("HatchEgg"):FireServer("Earth")
advance(0.1)
check("server từ chối nguyên tố chưa mở", #hatched == 0, "nhận Earth")
tap(gui.ChonRong:FindFirstChild("Fire", true))
advance(1)
check("chạm trứng Lửa: miễn phí, màn chọn đóng, trứng đang rung", #hatched == 1 and hatched[1].isFirst and hatched[1].isNew and not gui.ChonRong.Visible, #hatched)
check("rồng chưa đi theo trước khi trứng nở xong", me:GetAttribute("Element") == nil, "lộ sớm")
check("lần đầu không có nút bỏ qua", not hatchUi().NutBoQua.Visible, "có nút")
-- Lỗi 24/12: cảnh nở quay từ sau lưng nên nhân vật che mất quả trứng
advance(1)
do
	local egg, eye, man = hatched[1].position, camera.CFrame.Position, myRoot.CFrame.Position
	local toEye, toMan = eye - egg, man - egg
	toEye, toMan = Vector3.new(toEye.X, 0, toEye.Z), Vector3.new(toMan.X, 0, toMan.Z)
	local angle = math.deg(math.acos(math.clamp(toEye.Unit:Dot(toMan.Unit), -1, 1)))
	check("cảnh nở: camera đứng khác phía với nhân vật, không bị che", angle > 60 and toEye.Magnitude < 20, `{angle} độ, cách {toEye.Magnitude}`)
end
advance(7) -- phim dài ~9 giây, thẻ hiện ở giây thứ 8,2
check("hiện thẻ tên rồng mới", hatchCard() ~= nil, "không có thẻ")
check("rồng con của cảnh nở có mặt", #Workspace.DBBHatch:GetChildren() >= 1 or useFakes or useReal, "không thấy")
tap(hatchCard().DiThoi)
advance(2.5)
check("xong cảnh thì dọn sạch", hatchCard() == nil and #Workspace.DBBHatch:GetChildren() == 0, #Workspace.DBBHatch:GetChildren())
check("chọn Lửa, bảng chọn đóng", me:GetAttribute("Element") == "Fire" and not gui.ChonRong.Visible, "chưa đóng")
do -- quả trứng đầu nở là Tổ phải đổi theo hệ, không đợi đổi rồng chính
	local own
	for _, d in Workspace:GetDescendants() do
		own = if d:GetAttribute("Owner") == me.DisplayName then d else own
	end
	check("Tổ lên màu hệ sau quả trứng đầu", own ~= nil and own:GetAttribute("Element") == "Fire", own and own:GetAttribute("Element") or "không thấy Tổ")
end
myRoot.CFrame = CFrame.new(-21, 3, 10)
local stats = me.leaderstats
local character = me.Character
local humanoid = character:FindFirstChildOfClass("Humanoid")

-- ===== Mốc 6 và 7: đi tới quái, phun, chiêu, lướt, hạ, nhận thưởng, lên cấp, ngất, tỉnh =====
local mobs = game:GetService("ReplicatedStorage"):WaitForChild("DBBMobs")
local clientModule = function(path)
	return loaded["src/client/" .. path .. ".luau"][1]
end
local Combat, MobView = clientModule("Combat/Combat"), clientModule("Combat/MobView")
local seenEvents = { Hits = {}, MobDown = {}, Reward = {}, SkillFired = {}, SkillDenied = {}, MobAct = {}, PlayerHit = {}, PlayerDown = {}, PlayerUp = {}, LevelUp = {}, BreathBegan = {}, BreathEnded = {} }
for name, list in seenEvents do
	remote(name).OnClientEvent:Connect(function(payload)
		if name:find("^Player[DU]") and payload.userId ~= me.UserId then
			return -- bạn cùng đánh cũng có thể ngất, ở đây chỉ xét mình
		end
		table.insert(list, payload)
	end)
end
local function debugAction(action)
	advance(0.4)
	remote("DebugAction"):FireServer(action)
	advance(0.2)
end
local function mobPosition(mob)
	return Vector3.new(mob:GetAttribute("X"), mob:GetAttribute("Y"), mob:GetAttribute("Z"))
end
local function nearestMob()
	local best, bestD = nil, math.huge
	for _, info in MobView.list() do
		local d = (info.ground - myRoot.CFrame.Position).Magnitude
		if info.alive and d < bestD then
			best, bestD = info, d
		end
	end
	return best, bestD
end
-- Đứng cách quái `distance` stud và nhìn vào nó (ngắm bằng tâm màn hình)
local function face(info, distance)
	local toward = Vector3.new(info.ground.X - myRoot.CFrame.Position.X, 0, info.ground.Z - myRoot.CFrame.Position.Z)
	toward = if toward.Magnitude > 0.5 then toward.Unit else Vector3.new(0, 0, -1)
	local stand = info.ground - toward * distance + Vector3.new(0, 3, 0)
	myRoot.CFrame = CFrame.lookAt(stand, Vector3.new(info.ground.X, stand.Y, info.ground.Z))
	camera.CFrame = CFrame.lookAt(stand - toward * 12 + Vector3.new(0, 7, 0), info.position)
end
local function attribute(name)
	return me:GetAttribute(name)
end

check("vào game đã có quái, đủ máu và cấp", #mobs:GetChildren() > 10 and mobs:GetChildren()[1]:GetAttribute("Hp") > 0, #mobs:GetChildren())
local pivotsStart = pivots
remote("Travel"):FireServer("BiaRung")
advance(1.5)
check("đi tới Bìa Rừng: server đưa tới cổng, đổi vùng", attribute("Area") == "BiaRung" and pivots == pivotsStart + 1, attribute("Area"))
local target = nearestMob()
face(target, 12)
advance(1)
target = nearestMob()
face(target, 12)
advance(0.1)
assert(#errors == 0, errors[1])
local _, shown = MobView.count()
check("client dựng hình quái ở gần", shown > 0 and #Workspace.DBBMobView:GetChildren() >= shown, shown)
check("ngắm trúng con quái ở tâm màn hình", Combat.target() ~= nil, "không có mục tiêu")

-- Phun: phản hồi ngay trong khung hình bấm, không đợi server
local breathing = #effects.breath
key("E", true)
advance(1 / 30)
check("bấm phun: hiệu ứng có ngay khung đầu", Combat.isHolding() and (not useFakes or #effects.breath == breathing + 1), #effects.breath - breathing)
local kills, foughtFor = #seenEvents.MobDown, 0
while #seenEvents.MobDown == kills and foughtFor < 14 do
	local at = nearestMob()
	if at then
		face(at, 10)
	end
	advance(0.25)
	foughtFor += 0.25
end
key("E", false)
advance(0.3)
local reward = seenEvents.Reward[#seenEvents.Reward]
check("phun hạ được quái đầu tiên trong 3-14 giây", #seenEvents.MobDown > kills and foughtFor > 1, foughtFor)
print(string.format("       hạ con đầu sau %.1f giây phun, %d gói Hits", foughtFor, #seenEvents.Hits))
check("có số sát thương từ server và nhãn số trên màn hình", #seenEvents.Hits > 3 and #me.PlayerGui.DBBFeel.So:GetChildren() > 0, #seenEvents.Hits)
check("nhận thưởng: vàng và kinh nghiệm", reward ~= nil and reward.gold > 0 and stats["Vảy Vàng"].Value >= reward.gold and (attribute("Xp") > 0 or attribute("Level") > 1), stats["Vảy Vàng"].Value)
check("thả nút thì hết phun ở cả hai phía", not Combat.isHolding() and #seenEvents.BreathEnded == #seenEvents.BreathBegan, #seenEvents.BreathBegan)

-- Nhân vật xoay mặt về hướng đánh
target = nearestMob()
face(target, 9)
local behind = CFrame.Angles(0, math.pi, 0)
myRoot.CFrame *= behind
key("E", true)
for _ = 1, 5 do -- quái đang đi, máy quay theo nó
	local at = MobView.positionOf(target.id)
	if at then
		camera.CFrame = CFrame.lookAt(myRoot.CFrame.Position + Vector3.new(0, 8, 0), at)
	end
	advance(0.1)
end
local toMob = clientModule("Combat/Aim").point() - myRoot.CFrame.Position
check("đang quay lưng mà phun thì xoay mặt về quái trong nửa giây", Vector3.new(toMob.X, 0, toMob.Z).Unit:Dot(myRoot.CFrame.LookVector) > 0.9, toMob)
key("E", false)
advance(1)
check("thôi đánh thì trả quyền xoay cho Roblox", humanoid.AutoRotate, "còn khóa")

-- Chiêu 1
debugAction("God")
debugAction("Mana")
-- Quái đang trồi lên, hoặc máy chưa dựng xong hình: không được khóa, không được mất máu
local temp = clientModule("Combat/MobTemp")
local newTemp = temp.new
temp.new = function(...)
	task.wait(2) -- máy yếu: nặn mesh lâu
	return newTemp(...)
end
key("E", true)
debugAction("Mobs")
local early, unseen, lockedAfter = nil, nil, false
advance(5, function()
	local id = Combat.target()
	local config = id and mobs:FindFirstChild(id)
	if config and config:GetAttribute("State") == "Spawn" then
		early = id
	end
	if id and not MobView.get(id).shown then
		unseen = id
	end
	lockedAfter = lockedAfter or id ~= nil
	for _, mob in mobs:GetChildren() do
		if mob:GetAttribute("State") == "Spawn" and mob:GetAttribute("Hp") < mob:GetAttribute("HpMax") then
			early = mob.Name
		end
	end
end)
key("E", false)
temp.new = newTemp
check("quái đang trồi từ đất thì chưa bị khóa, chưa mất máu", early == nil, early)
check("chỉ khóa con đã hiện hình, hiện rồi thì khóa được", unseen == nil and lockedAfter, unseen or "không khóa con nào")
debugAction("Mobs")
advance(2)
target = nearestMob()
face(target, 10)
advance(0.2)
local mana, fired = attribute("Mana"), #seenEvents.SkillFired
key("R", true)
key("R", false)
check("chiêu 1: hồi chiêu chạy ngay trên máy mình", Combat.cooldown(1) < 0.1, Combat.cooldown(1))
advance(1)
check("chiêu 1: server nhận, trừ mana", #seenEvents.SkillFired == fired + 1 and attribute("Mana") < mana, `{#seenEvents.SkillFired - fired} lần, mana {mana} -> {attribute("Mana")}`)
local skillHits = 0
for _, list in seenEvents.Hits do
	for _, hit in list do
		skillHits += if hit.kind == "Skill" then 1 else 0
	end
end
check("chiêu 1: trúng và có số riêng", skillHits > 0, skillHits)
key("R", true)
key("R", false)
advance(0.5)
check("đang hồi: bấm nữa không ra chiêu, không gửi rác", #seenEvents.SkillFired == fired + 1 and #seenEvents.SkillDenied == 0, #seenEvents.SkillFired - fired)
advance(4.35, function() end)
while Combat.cooldown(1) < 0.985 do
	advance(1 / 30)
end
key("R", true)
key("R", false)
advance(0.4)
check("đệm phím: bấm sớm một chút thì tự ra lúc sẵn sàng", #seenEvents.SkillFired == fired + 2, #seenEvents.SkillFired - fired)
remote("SkillDenied"):FireClient(me, { slot = 1, reason = "Cooldown" })
advance(1 / 30)
check("server từ chối thì trả lại hồi chiêu", Combat.cooldown(1) == 1, Combat.cooldown(1))
key("V", true)
key("V", false)
advance(0.2)
check("rồng bé chưa có chiêu 2: khóa ngay tại máy", Combat.lastDenied().reason == "Locked", Combat.lastDenied().reason)

-- Hợp Hơi: chưa có rồng phụ thì khóa, trừ bước học được mượn rồng. Quay lưng lại quái vẫn nhắm đúng con gần nhất.
do
	local Store = clientModule("ProfileStore")
	local sent = {}
	local link = remote("FusionCast").OnServerEvent:Connect(function(_, point, id)
		table.insert(sent, { point = point, id = id })
	end)
	local function press()
		target = nearestMob()
		face(target, 14)
		myRoot.CFrame *= behind
		camera.CFrame = CFrame.lookAt(camera.CFrame.Position, camera.CFrame.Position + myRoot.CFrame.LookVector * 10)
		advance(1 / 30)
		key("X", true)
		key("X", false)
		advance(1 / 30)
	end
	advance(0.3) -- lần từ chối ở trên còn chặn tiếng báo trong 0,25 giây
	press()
	check("Hợp Hơi khi chưa có rồng phụ: khóa, không gửi", #sent == 0 and Combat.lastDenied().slot == 3, #sent)
	local real = Store.get()
	local lesson = table.clone(real)
	lesson.quests = { active = { m03_fusion = 0 }, done = {} }
	remote("ProfileSync"):FireClient(me, lesson)
	advance(1 / 30)
	press()
	local near = sent[1] and MobView.get(sent[1].id)
	check("bước học: mượn rồng phụ mà tung được, nhắm con gần nhất sau lưng", near ~= nil and (near.position - sent[1].point).Magnitude < 3, #sent)
	link:Disconnect()
	remote("ProfileSync"):FireClient(me, real)
	advance(2)
end

-- Lên cấp nhờ đánh
local level = attribute("Level")
foughtFor = 0
key("E", true)
while attribute("Level") == level and foughtFor < 60 do
	local at = nearestMob()
	if at then
		face(at, 9)
	end
	advance(0.5)
	foughtFor += 0.5
end
key("E", false)
check("đánh quái thì lên cấp", attribute("Level") > level and #seenEvents.LevelUp > 0, foughtFor)

-- Bạn bè cùng đánh: thấy hơi thở và chiêu của họ
local friend, friendRoot = addPlayer(2, "Player2", Vector3.new(10, 3, 10)) -- ấp trứng ở Quảng trường rồi mới vào rừng
Players.PlayerAdded:Fire(friend)
advance(1)
remote("HatchEgg").OnServerEvent:Fire(friend, "Wind")
advance(0.5)
remote("SelectDragon").OnServerEvent:Fire(friend, "d1") -- rồng theo ngay, khỏi đợi hết phim nở
for _ = 1, 20 do
	advance(0.3)
	if friend:GetAttribute("Element") then
		break
	end
	remote("HatchEgg").OnServerEvent:Fire(friend, "Wind")
	advance(0.3)
	remote("SelectDragon").OnServerEvent:Fire(friend, "d1")
end
advance(1)
check("bạn có rồng", friend:GetAttribute("Element") == "Wind" and (useFakes or #Workspace.DBBDragons:GetChildren() >= 2), friend:GetAttribute("Element"))
remote("Travel").OnServerEvent:Fire(friend, "BiaRung")
advance(1)
myRoot.CFrame = CFrame.new(friendRoot.CFrame.Position + Vector3.new(5, 0, 0))
advance(0.3)
breathing = #effects.breath
remote("BreathStart").OnServerEvent:Fire(friend, friendRoot.CFrame.Position + Vector3.new(0, 0, -20))
advance(0.5)
local EffectsController = clientModule("EffectsController")
check("thấy hơi thở của bạn", EffectsController.isBreathing("p2"), "không thấy")
remote("SkillCast").OnServerEvent:Fire(friend, 1, friendRoot.CFrame.Position + Vector3.new(0, 0, -20), nil)
advance(0.5)
check("thấy chiêu của bạn", seenEvents.SkillFired[#seenEvents.SkillFired].key == "p2", seenEvents.SkillFired[#seenEvents.SkillFired].key)
remote("BreathStop").OnServerEvent:Fire(friend)
advance(0.3)
check("bạn thôi phun thì tắt", not EffectsController.isBreathing("p2"), "còn")

-- Client gian lận hoặc hỏng
local before = #errors
local huge, nan = Vector3.new(1e30, 0, 0), Vector3.new(0 / 0, 0, 0)
for _, bad in { "x", 5, nan, huge, {}, true } do
	remote("BreathStart").OnServerEvent:Fire(friend, bad)
	remote("BreathAim").OnServerEvent:Fire(friend, bad)
	remote("SkillCast").OnServerEvent:Fire(friend, bad, bad, bad)
	remote("Travel").OnServerEvent:Fire(friend, bad)
	advance(0.3)
end
remote("BreathStop").OnServerEvent:Fire(friend)
check("dữ liệu rác không gây lỗi", #errors == before, errors[#errors])
advance(5) -- cho vết cháy cũ tắt hẳn
local far, farD = nil, 0 -- con xa nhất trong khu: phun về phía nó từ tận đây
for _, mob in mobs:GetChildren() do
	local d = (mobPosition(mob) - friendRoot.CFrame.Position).Magnitude
	if d > farD and d < 380 and mob:GetAttribute("Hp") >= mob:GetAttribute("HpMax") then
		far, farD = mob, d
	end
end
remote("BreathStart").OnServerEvent:Fire(friend, mobPosition(far))
advance(1)
check("phun từ quá xa không gây sát thương", farD > 60 and far:GetAttribute("Hp") >= far:GetAttribute("HpMax"), farD)
Players.PlayerRemoving:Fire(friend)
table.remove(playerList, 2)
friend.Parent = nil
advance(1)
check("bạn rời giữa lúc phun không gây lỗi", #errors == before, errors[#errors])

-- Bị ngất rồi tỉnh
local acts, hurts = #seenEvents.MobAct, #seenEvents.PlayerHit -- đếm trước khi chờ: đòn báo ngay lúc này vẫn tính
advance(1)
effects.combat:SetImmune(me.UserId, 0, clock)
effects.combat:Get(me.UserId).immuneUntil = 0
foughtFor = 0
key("E", true)
while #seenEvents.PlayerDown == 0 and foughtFor < 90 do
	local f = effects.combat:Get(me.UserId)
	f.hp = math.min(f.hp, 12)
	local at = nearestMob()
	if at then
		face(at, 3)
	end
	advance(0.5)
	foughtFor += 0.5
end
check("quái báo đòn trước rồi mới trúng", #seenEvents.MobAct > acts and #seenEvents.PlayerHit > hurts and seenEvents.MobAct[#seenEvents.MobAct].hitAt > seenEvents.MobAct[#seenEvents.MobAct].at + 0.4, #seenEvents.MobAct - acts)
check("hết máu thì ngất: nằm nghỉ, khóa điều khiển, hết phun", #seenEvents.PlayerDown == 1 and humanoid.PlatformStand and not Combat.isHolding() and attribute("DownUntil") ~= nil, #seenEvents.PlayerDown)
local firedDown = #seenEvents.SkillFired
key("R", true)
key("R", false)
advance(1)
check("đang ngất thì không ra chiêu", #seenEvents.SkillFired == firedDown, "ra chiêu")
advance(8)
check("giữ nút phun suốt lúc ngất: tỉnh dậy là phun tiếp", Combat.isHolding(), "không phun lại")
key("E", false)
advance(0.2)
check("tỉnh lại ở cổng vùng, đầy máu, điều khiển được", #seenEvents.PlayerUp == 1 and not humanoid.PlatformStand and attribute("DownUntil") == nil and attribute("Hp") > 0.5 * attribute("HpMax"), attribute("Hp"))
check("không có lỗi chạy nào ở phần đánh", #errors == 0, errors[1])
debugAction("God")
for _ = 1, 20 do -- vừa đánh xong thì chưa cho đi: thử lại tới khi được
	advance(1)
	remote("Travel"):FireServer("Plaza")
	advance(0.3)
	if attribute("Area") == nil then
		break
	end
end
check("hết đánh thì về được Quảng trường", attribute("Area") == nil, attribute("Area"))

-- ===== Mốc 2: lớn lên, cưỡi và bay =====
local function ride(want)
	if (me:GetAttribute("Mounted") == true) ~= want then
		advance(0.4)
		key("F", true)
		key("F", false)
		advance(0.1)
	end
end
local function flat(v)
	return Vector3.new(v.X, 0, v.Z)
end
-- Bay về hướng này: camera nhìn theo hướng đó, giữ W
local function steer(direction)
	camera.CFrame = CFrame.lookAt(myRoot.CFrame.Position - direction.Unit * 15, myRoot.CFrame.Position)
	humanoid.MoveDirection = if flat(direction).Magnitude > 0.01 then flat(direction).Unit else Vector3.zero
end
local function hands()
	humanoid.MoveDirection = Vector3.zero
end
clientModule("Settings").set("quality", "High")
clientModule("Settings").set("reducedEffects", false)
local partCount = 0
for _, name in { "DBBYard", "DBBWorld" } do
	for _, item in Workspace[name]:GetDescendants() do
		if item:IsA("BasePart") and item.Name ~= "LuaCo" and item.Name ~= "HuyHieu" then -- hai loại này do client vẽ
			partCount += 1
		end
	end
end
check("cả thế giới dưới 5.000 khối", partCount < 5000, partCount)
print("       số khối: " .. partCount)
ride(true)
check("rồng bé thì chưa cưỡi được", me:GetAttribute("Mounted") ~= true, "đã cưỡi")
for _ = 1, 4 do
	debugAction("Grow")
end
advance(1)
debugAction("Evolve")
advance(1)
if not useFakes then
	check("cảnh tiến hóa: rồng bé đang phát sáng", Workspace.DBBDragons:FindFirstChild("TienHoa", true) ~= nil, "không thấy")
end
advance(4.5)
check("tiến hóa xong thì hết phát sáng", Workspace.DBBDragons:FindFirstChild("TienHoa", true) == nil, "còn sáng")
check("đủ cấp 20 và tiến hóa: rồng thiếu niên", me:GetAttribute("Level") >= 20 and me:GetAttribute("Stage") == "Youth", me:GetAttribute("Stage"))

if useReal then
	check("đang dùng model thiếu niên thật", Workspace.DBBDragons:FindFirstChild("DragonYouthFire") ~= nil, "là rồng tạm")
end
-- Đi bộ tới sân (đặt phịch một phát thì server coi là gian lận và nắn về)
local function walkToYard()
	for _ = 1, 200 do
		local to = Vector3.new(-21, 3, 10) - myRoot.CFrame.Position
		if to.Magnitude < 0.5 then
			break
		end
		myRoot.CFrame += to.Unit * math.min(1, to.Magnitude)
		advance(1 / 30)
	end
end
walkToYard()
advance(0.5)
-- Còn dưới đất mà bấm phun: tự nhảy lên rồng rồi phun ngay
check("rồng lớn mà đứng dưới đất: báo cần lên rồng", Combat.view().needMount == true, "không báo")
camera.CFrame = CFrame.lookAt(myRoot.CFrame.Position + Vector3.new(0, 6, 12), myRoot.CFrame.Position)
local boardAt, boardedIn = clock, nil
key("E", true)
advance(1.5, function()
	if not boardedIn and Combat.isHolding() then
		boardedIn = clock - boardAt
	end
end, 60)
check("bấm phun dưới đất: lên rồng và phun trong 0,7 giây", boardedIn ~= nil and boardedIn < 0.7 and me:GetAttribute("Mounted") == true, boardedIn or "không phun")
print(string.format("       từ lúc bấm tới lúc phun %.2f giây", boardedIn or -1))
key("E", false)
advance(1)
ride(false)
advance(2)
local cast = #seenEvents.SkillFired
debugAction("Mana")
key("R", true)
key("R", false)
advance(1.2, nil, 60)
check("bấm chiêu dưới đất: lên rồng rồi chiêu vẫn ra", #seenEvents.SkillFired == cast + 1 and me:GetAttribute("Mounted") == true, #seenEvents.SkillFired - cast)
-- Lơ lửng tại chỗ, ngắm ra sau lưng: cả thân xoay cho miệng với tới
local back = -flat(myRoot.CFrame.LookVector).Unit
key("E", true)
advance(1.5, function()
	camera.CFrame = CFrame.lookAt(myRoot.CFrame.Position - back * 12 + Vector3.new(0, 6, 0), myRoot.CFrame.Position + back * 12)
end, 60)
check("đang cưỡi mà ngắm ra sau: rồng quay lại phun đúng hướng", flat(myRoot.CFrame.LookVector).Unit:Dot(back) > 0.8, flat(myRoot.CFrame.LookVector).Unit:Dot(back))
key("E", false)
advance(2)
ride(false)
advance(2)
walkToYard() -- bật khỏi rồng có thể rơi lên bậc thềm
advance(0.5)
ride(true)
advance(4, nil, 60)
check("lên rồng: server ghi nhận, ngồi đúng độ cao", me:GetAttribute("Mounted") and math.abs(myRoot.CFrame.Y - 4.5) < 0.7, myRoot.CFrame.Y)
steer(Vector3.new(1, 0, 0))
advance(1.2, nil, 60)
local speed = flat(myRoot.AssemblyLinearVelocity).Magnitude
check("chạy trên sân gần 28 stud/giây", speed > 25 and speed < 30, speed)
hands()
advance(1)
key("Space", true)
advance(0.6, nil, 60)
key("Space", false)
check("nhấn nhảy là cất cánh", myRoot.CFrame.Y > 9, myRoot.CFrame.Y)
local pivotsBefore = pivots
local joint = character.LowerTorso.Root
check("cất cánh êm: người không bị hất khỏi yên", joint.C0.Position.Magnitude < 1.5, joint.C0.Position)

-- Độ mượt: bay một vòng cua gắt, đo thay đổi vận tốc và khoảng cách người với yên
local lastOffset, jitter = nil, 0
local lastVelocity, worst, worstSeat, topSpeed = nil, 0, 0, 0
local turnAngle = 0
advance(6, function()
	turnAngle += 0.02
	steer(Vector3.new(math.cos(turnAngle), 0.25, math.sin(turnAngle)))
	local velocity = myRoot.AssemblyLinearVelocity
	if lastVelocity then
		worst = math.max(worst, (velocity - lastVelocity).Magnitude)
	end
	lastVelocity = velocity
	topSpeed = math.max(topSpeed, velocity.Magnitude)
	worstSeat = math.max(worstSeat, joint.C0.Position.Magnitude)
	if lastOffset then
		jitter = math.max(jitter, (joint.C0.Position - lastOffset).Magnitude)
	end
	lastOffset = joint.C0.Position
end, 60)
check("bay đạt gần 45 stud/giây, không vượt", topSpeed > 40 and topSpeed < 50, topSpeed)
check("vận tốc đổi mượt, không giật khung nào", worst < 3, worst)
print(string.format("       đổi vận tốc mỗi khung %.2f, lệch yên %.2f, rung yên mỗi khung %.3f stud", worst, worstSeat, jitter))
check("yên không rung", jitter < 0.12, jitter)
check("người luôn dính yên", worstSeat < 1.6, worstSeat)
hands()
advance(2, nil, 60)
check("thả tay thì lơ lửng", myRoot.AssemblyLinearVelocity.Magnitude < 2, myRoot.AssemblyLinearVelocity.Magnitude)
local hoverY = myRoot.CFrame.Y
advance(3, nil, 60)
check("lơ lửng không trôi", math.abs(myRoot.CFrame.Y - hoverY) < 1.5, myRoot.CFrame.Y - hoverY)

-- Trần bay
key("Space", true)
local top = 0
advance(14, function()
	steer(Vector3.new(0.05, 1, 0))
	humanoid.MoveDirection = Vector3.new(1, 0, 0)
	top = math.max(top, myRoot.CFrame.Y)
end)
key("Space", false)
local ceiling = loaded["src/shared/Config.luau"][1].World.Ceiling
check("trần " .. ceiling, top > ceiling - 15 and top < ceiling + 2, top)
hands()

check("bay hợp lệ thì server không nắn lần nào", pivots == pivotsBefore, pivots - pivotsBefore)

-- Lái tự động qua hết đường đua, trong đó có hai vòm đá
local rings = loaded["src/server/World/WorldBuilder.luau"][1].RINGS
local start = rings[1] + Vector3.new(-6, 0, 40)
local function flyTo(goal, near, limit)
	local waited = 0
	while (goal - myRoot.CFrame.Position).Magnitude > near and waited < limit do
		steer(goal - myRoot.CFrame.Position)
		advance(1 / 30)
		waited += 1 / 30
	end
	return waited < limit
end
-- Đi vòng trên cao qua mọi núi rồi mới hạ xuống
local function travel(goal)
	hands()
	key("Space", true)
	for _ = 1, 400 do
		if myRoot.CFrame.Y > 185 then
			break
		end
		advance(1 / 30)
	end
	key("Space", false)
	flyTo(Vector3.new(goal.X, 190, goal.Z), 12, 40)
	return flyTo(goal, 6, 20)
end
travel(start)
local goldBeforeRings = stats["Vảy Vàng"].Value
local lapStart, missed = clock, nil
for i, ring in rings do
	if not flyTo(ring, 7, 14) then
		missed = missed or i
	end
end
advance(0.3)
check("bay lọt qua mọi vòng kể cả hai vòm đá", missed == nil, "kẹt ở vòng " .. tostring(missed))
print(string.format("       một lượt đua: %.1f giây", clock - lapStart))
check("đủ vòng thì có thưởng", stats["Vảy Vàng"].Value == goldBeforeRings + 40, stats["Vảy Vàng"].Value - goldBeforeRings)
check("lượt đua hợp lệ không bị nắn", pivots == pivotsBefore, pivots - pivotsBefore)

if missed then
	-- Đường đua hỏng thì về tổ rồi thử tiếp phần sau, để một lỗi không kéo theo lỗi khác
	hands()
	remote("Travel"):FireServer("Plaza")
	advance(1)
	ride(true)
	advance(1)
	key("Space", true)
	advance(1)
	key("Space", false)
end
-- Bay hết tốc lực vào vách đá
local crashed = false
local rock = KarstShape.ISLETS[1]
local core = Vector3.new(rock.x, 30, rock.z)
travel(core - flat(core).Unit * (rock.reach + 25))
advance(6, function()
	steer(core - myRoot.CFrame.Position)
	local p = myRoot.CFrame.Position
	crashed = crashed or rockAt(p.X, p.Y, p.Z) > 0
end)
check("vách đá cản êm, không chui vào đá", not crashed, "chui vào đá")
-- Vật lý giả không trượt dọc vách được như Roblox, nên lùi ra khỏi mỏm đá rồi mới bay lên
advance(1.5, function()
	steer(flat(myRoot.CFrame.Position - core))
end)

-- Phun và tung chiêu khi đang bay, cả chiêu 2 của rồng Thiếu niên
travel(Vector3.new(-21, 22, 6))
hands()
debugAction("Mana")
fired = #seenEvents.SkillFired
key("E", true)
advance(1)
check("đang bay vẫn phun được", Combat.isHolding(), "không phun")
local function lookDown()
	camera.CFrame = CFrame.lookAt(myRoot.CFrame.Position + Vector3.new(0, 15, 0.1), myRoot.CFrame.Position)
end
advance(0.1, lookDown)
key("V", true)
key("V", false)
advance(0.6, lookDown)
check("đang bay, nhìn thẳng xuống vẫn tung được chiêu 2", #seenEvents.SkillFired == fired + 1 and seenEvents.SkillFired[#seenEvents.SkillFired].skill == "FireCoil", #seenEvents.SkillFired - fired)
key("E", false)
advance(4)

-- Hạ cánh
key("C", true)
advance(5)
key("C", false)
advance(1)
check("giữ C hạ xuống sân rồi đáp", math.abs(myRoot.CFrame.Y - 4.6) < 1.2, myRoot.CFrame.Y)

-- Rời rồng giữa trời: rơi nhẹ, rớt xuống biển thì được đưa vào bờ
key("Space", true)
advance(2)
key("Space", false)
-- Tìm một chỗ trống trên biển, xa mọi vách đá
local open = nil
for degrees = 0, 350, 10 do
	local a = math.rad(degrees)
	local p = Vector3.new(math.sin(a) * 170, 45, math.cos(a) * 170)
	local clear = true
	for _, islet in KarstShape.ISLETS do
		clear = clear and (flat(p) - Vector3.new(islet.x, 0, islet.z)).Magnitude > islet.reach + 20
	end
	open = open or (clear and p)
end
travel(open)
hands()
dataOf(myRoot).falls = true
ride(false)
local fastest = 0
advance(1.5, function()
	fastest = math.min(fastest, myRoot.AssemblyLinearVelocity.Y)
end)
check("rời rồng giữa trời thì rơi nhẹ", me:GetAttribute("Mounted") == false and fastest < -10 and fastest > -30, fastest)
check("rời rồng thì khớp người trở lại như cũ", joint.C0.Position.Magnitude < 1e-4, joint.C0.Position)
advance(6)
check("rơi xuống biển được đưa về chỗ khô", myRoot.CFrame.Y > 1, myRoot.CFrame.Y)

-- Ngã khi đang cưỡi
advance(1)
ride(true)
advance(1)
check("cưỡi lại được", me:GetAttribute("Mounted") == true, "không lên được")
humanoid.Health = 0
advance(0.5)
check("ngã khi đang cưỡi thì tự rời rồng", me:GetAttribute("Mounted") == false and myRoot:FindFirstChildOfClass("LinearVelocity") == nil, "còn cưỡi")
me.Character = nil
advance(1)
humanoid.Health = 100
me.Character = character
me.CharacterAdded:Fire(character)
myRoot.CFrame = CFrame.new(-21, 3, 14)
advance(1)

-- Bạn cùng cưỡi, gian lận vị trí, rời server khi đang cưỡi
local other, otherRoot = addPlayer(77, "Player3", Vector3.new(10, 3, 10))
Players.PlayerAdded:Fire(other)
advance(0.5)
remote("HatchEgg").OnServerEvent:Fire(other, "Storm")
advance(0.2)
remote("SelectDragon").OnServerEvent:Fire(other, "d1")
remote("Mount").OnServerEvent:Fire(other, true)
advance(0.3)
check("người khác còn rồng bé: server không cho cưỡi", other:GetAttribute("Mounted") ~= true, "đã cưỡi")
for _ = 1, 4 do
	remote("DebugAction").OnServerEvent:Fire(other, "Grow")
	advance(0.5)
end
remote("DebugAction").OnServerEvent:Fire(other, "Evolve")
advance(4)
otherRoot.CFrame = CFrame.new(200, 3, 200)
advance(0.3)
check("dịch chuyển gian lận bị nắn về chỗ cũ", (otherRoot.CFrame.Position - Vector3.new(10, 3, 10)).Magnitude < 5, otherRoot.CFrame.Position)
remote("Mount").OnServerEvent:Fire(other, true)
otherRoot.CFrame = CFrame.new(10, 30, 10)
advance(2)
check("thấy bạn cưỡi rồng", other:GetAttribute("Mounted") == true, "không")
Players.PlayerRemoving:Fire(other)
table.remove(playerList, 2)
other.Parent = nil
advance(1)
check("bạn rời server khi đang cưỡi không gây lỗi", #errors == 0, errors[1])

if useFakes then
	check("dùng YouthAnimator, đủ các trạng thái bay", effects.youths >= 1 and effects.youthStates.FlyFast and effects.youthStates.Hover and effects.youthStates.Run, effects.youths)
	check("nghiêng khi rẽ, thổi khi đang cưỡi", effects.maxTurn > 0.5 and effects.youthBreathed, effects.maxTurn)
	take(me, "Fire")
	advance(1)
end

local function dragonFaults()
	local n = 0
	for _, text in warnings do
		n += if text:find("bị lỗi", 1, true) then 1 else 0
	end
	return n
end
if useFakes then
	check("module Breath được gọi", #effects.breath > 3, #effects.breath)
	local running = 0
	for _, entry in effects.breath do
		if entry.on then
			running += 1
		end
	end
	check("mọi hơi thở đã tắt", running == 0, running)
	effects.breakDragon = true
	advance(1)
	check("rồng lỗi thì chuyển sang rồng tạm, chỉ báo một lần", #errors == before and dragonFaults() == 1, dragonFaults())
	check("rồng cũ được hủy", effects.destroyed >= 3, effects.destroyed)
else
	check("thiếu module thì cảnh báo rồi vẫn chạy", #warnings >= (if useReal then 2 else 4), #warnings)
end
check("không có lỗi chạy nào", #errors == 0, errors[1])
-- Hợp Hơi lúc cưỡi: rồng thật bay theo phần dời, nhân vật vật lý đứng yên; quên trả thì tự về
ride(true)
advance(4, nil, 60)
do
	local Dragons = clientModule("DragonController")
	local key = "p" .. me.UserId
	local mouth, stay = Dragons.getMouth(key).Position.Y, myRoot.CFrame.Position
	advance(1, function()
		Dragons.setStage(key, CFrame.new(0, 8, 0))
	end, 60)
	check("Hợp Hơi khi cưỡi: dời hình rồng lên, không dời nhân vật", Dragons.getMouth(key).Position.Y - mouth > 6 and (myRoot.CFrame.Position - stay).Magnitude < 1, Dragons.getMouth(key).Position.Y - mouth)
	check("Hợp Hơi khi cưỡi: chỗ gốc của rồng không tính phần dời", Dragons.standPose(key) ~= nil and Dragons.standPose(key).Position.Y < 2, tostring(Dragons.standPose(key)))
	advance(1.5, nil, 60)
	check("màn diễn hỏng giữa chừng thì rồng tự về chỗ", math.abs(Dragons.getMouth(key).Position.Y - mouth) < 1.5, Dragons.getMouth(key).Position.Y - mouth)
end
-- Bị hạ khi đang bay: rơi khỏi rồng xuống nằm, không nhảy lộn
key("Space", true)
advance(1, nil, 60)
key("Space", false)
local fellFrom = myRoot.CFrame.Y
me:SetAttribute("DownUntil", clock + 3)
local rose = 0
advance(2.5, function()
	rose = math.max(rose, myRoot.CFrame.Y - fellFrom)
end, 60)
check("bị hạ khi đang cưỡi: rơi khỏi rồng, nằm dưới đất", fellFrom > 8 and rose < 1 and myRoot.CFrame.Y < fellFrom - 5 and humanoid.PlatformStand and myRoot:FindFirstChildOfClass("LinearVelocity") == nil, myRoot.CFrame.Y)
remote("Mount"):FireServer(false)
me:SetAttribute("DownUntil", nil)
advance(1)
-- ===== Mốc 3 và 4: bộ sưu tập, Sổ Tay, tổ, lưu hồ sơ =====
ride(false)
key("E", false)
myRoot.CFrame = CFrame.new(0, 3, 14)
advance(3)
local view = nil
remote("ProfileSync").OnClientEvent:Connect(function(v)
	view = v
end)
local gold = stats["Vảy Vàng"]
gold.Value = 59
local count = #hatched
remote("HatchEgg"):FireServer("Fire")
advance(0.2)
check("thiếu 1 vàng thì không ấp được", #hatched == count and gold.Value == 59, gold.Value)
local owned = 0
gold.Value = 100
remote("HatchEgg"):FireServer("Ice")
remote("HatchEgg"):FireServer("Ice") -- bấm hai lần liền
advance(0.2)
owned = #view.dragons
check("ấp trừ đúng 60, bấm đúp chỉ tính một lần", #hatched == count + 1 and gold.Value == 40, gold.Value)
check("quả sau có nút bỏ qua", hatchUi().NutBoQua.Visible, "không có")
tap(hatchUi().NutBoQua)
advance(0.2)
check("bỏ qua thì hiện thẻ ngay", hatchCard() ~= nil, "chưa hiện")
tap(hatchCard().DeSau)
advance(0.5)
-- ===== Phim nở trứng (24/12): mượt, đúng giờ, độc lập FPS, và LUÔN trả camera, giao diện, nhân vật =====
do
	local CameraType = roblox.Enum.CameraType
	local humanoid = me.Character:FindFirstChildOfClass("Humanoid")
	local function restored()
		return camera.CameraType ~= CameraType.Scriptable and gui.Enabled and hatchUi():FindFirstChild("ThanhTren") == nil and humanoid.WalkSpeed > 0 and math.abs(camera.FieldOfView - 70) < 0.5
	end
	local function hatchOne(element)
		advance(1.7) -- server giữ nhịp giữa hai lần ấp
		gold.Value = 5000
		local n = #hatched
		remote("HatchEgg"):FireServer(element)
		advance(0.15)
		return hatched[n + 1]
	end
	local function reset()
		advance(0.5)
		if hatchCard() then tap(hatchCard().DeSau) end
		advance(0.5)
		myRoot.CFrame = CFrame.new(0, 4, 20)
		advance(0.2)
	end
	camera.CameraType = CameraType.Custom
	camera.FieldOfView = 70
	-- Thay camera của Roblox: ngoài lúc quay phim thì luôn đứng sau lưng nhân vật
	renderPriority.RobloxCam = 200
	renderSteps.RobloxCam = function()
		if camera.CameraType ~= CameraType.Scriptable then
			camera.CFrame = CFrame.lookAt(myRoot.CFrame.Position + Vector3.new(0, 8, 14), myRoot.CFrame.Position)
		end
	end
	-- (a) một cú nở trọn vẹn: mốc giờ, độ mượt, khoảng cách tới trứng, trả mọi thứ
	local payload = hatchOne("Fire")
	local start = clock - 0.15 -- mốc 0 của phim = lúc client nhận sự kiện Hatched
	local egg = payload.position + Vector3.new(0, 2.1, 0)
	local last, lastStep, maxStep, maxJerk, closest, scriptable, cardAt, freedAt = camera.CFrame.Position, nil, 0, 0, math.huge, 0, nil, nil
	local speedDuring, barsSeen, hiddenSeen = nil, false, false
	-- rồng chính và rồng phụ của mình đứng gần trứng phải mờ đi trong lúc quay (độ mờ ghi lên LocalTransparencyModifier)
	local dragonsRoot = Workspace:FindFirstChild("DBBDragons")
	local nearParts, fadedMost = 0, 0
	local function bystanders(fn)
		for _, model in if dragonsRoot then dragonsRoot:GetChildren() else {} do
			local ok, pivot = pcall(function() return model:GetPivot().Position end)
			if model.ClassName == "Model" and ok and (pivot - payload.position).Magnitude < 12 then
				for _, part in model:GetChildren() do
					if part:IsA("BasePart") then fn(part) end
				end
			end
		end
	end
	bystanders(function() nearParts += 1 end)
	advance(11, function()
		local at = camera.CFrame.Position
		local step = at - last
		if lastStep then maxJerk = math.max(maxJerk, (step - lastStep).Magnitude) end
		maxStep, lastStep, last = math.max(maxStep, step.Magnitude), step, at
		if camera.CameraType == CameraType.Scriptable then
			scriptable += 1
			closest = math.min(closest, (at - egg).Magnitude)
			speedDuring = math.min(speedDuring or 99, humanoid.WalkSpeed)
			barsSeen = barsSeen or hatchUi():FindFirstChild("ThanhTren") ~= nil
			hiddenSeen = hiddenSeen or not gui.Enabled
			if clock - start > 2 and clock - start < 7 then bystanders(function(part) fadedMost = math.max(fadedMost, part.LocalTransparencyModifier) end) end
		elseif not freedAt and scriptable > 30 then
			freedAt = clock - start
		end
		if not cardAt and hatchCard() then cardAt = clock - start end
	end)
	print(string.format("       phim nở: camera chiếm %.1f giây, thẻ ở giây %.1f, nhả camera ở giây %.1f; bước lớn nhất %.2f stud/khung, giật nhất %.2f; gần trứng nhất %.1f", scriptable / 30, cardAt or -1, freedAt or -1, maxStep, maxJerk, closest))
	check("phim: camera chiếm 8-10 giây rồi nhả", scriptable / 30 >= 8 and scriptable / 30 <= 10.2 and freedAt ~= nil, scriptable / 30)
	check("phim: thẻ tên hiện ở giây 8,2", cardAt ~= nil and math.abs(cardAt - 8.35) < 0.35, cardAt)
	check("phim: camera đi mượt, không nhảy cóc", maxStep < 2.2 and maxJerk < 0.9, `bước {maxStep}, giật {maxJerk}`)
	check("phim: camera không chui vào trứng", closest > 3.2, closest)
	check("phim: thanh đen hiện, giao diện chính ẩn, nhân vật đứng yên", barsSeen and hiddenSeen and speedDuring == 0, `{barsSeen} {hiddenSeen} {speedDuring}`)
	check("phim xong: camera, giao diện, nhân vật được trả", restored(), `{camera.CameraType} {gui.Enabled} {humanoid.WalkSpeed}`)
	check("phim: rồng đứng gần trứng mờ đi lúc quay và hiện lại sau phim", nearParts == 0 or fadedMost > 0.8, `{nearParts} mảnh gần, mờ nhất {fadedMost}`)
	do
		local left = 0
		bystanders(function(part) if part.LocalTransparencyModifier > 0.5 and part.LocalTransparencyModifier ~= 1 then left += 1 end end)
		check("phim xong: rồng hiện lại", left == 0, left)
	end
	reset()
	-- (b) độc lập FPS: cùng thời điểm phim thì camera đứng đúng một chỗ dù 20 hay 120 khung/giây
	local function cameraAt(seconds, rate)
		local p = hatchOne("Ice")
		local eye
		advance(seconds - 0.15, nil, rate)
		eye = camera.CFrame.Position - p.position
		advance(1, nil, rate)
		reset()
		return eye
	end
	local slow, fast = cameraAt(3.5, 20), cameraAt(3.5, 120)
	check("phim: camera cùng chỗ ở 20 và 120 khung/giây", (slow - fast).Magnitude < 0.25, (slow - fast).Magnitude)
	-- (c) ngắt giữa chừng: chết, đi xa, đổi rồng, bỏ qua
	local function interrupted(label, act, expectCard)
		hatchOne("Wind")
		advance(3)
		check(`phim {label}: đang chiếu`, camera.CameraType == CameraType.Scriptable and not gui.Enabled, camera.CameraType)
		act()
		advance(1.4)
		check(`phim {label}: camera, giao diện, nhân vật được trả`, restored(), `{camera.CameraType} {gui.Enabled} {humanoid.WalkSpeed}`)
		if expectCard then check(`phim {label}: hiện thẻ ngay`, hatchCard() ~= nil, "chưa") end
		humanoid.Health = 100
		reset()
	end
	interrupted("khi người chơi đi xa", function() myRoot.CFrame = CFrame.new(90, 4, 20) end)
	local stage = me:GetAttribute("Stage")
	interrupted("khi đổi rồng", function() me:SetAttribute("Stage", if stage == "Baby" then "Youth" else "Baby") end)
	me:SetAttribute("Stage", stage)
	interrupted("khi bấm Bỏ qua", function() tap(hatchUi().NutBoQua) end, true)
	do -- chết giữa chừng: cảnh bị hủy, nhân vật hồi sinh vẫn chạy được
		hatchOne("Storm")
		advance(3)
		humanoid.Health = 0
		advance(1)
		check("phim khi chết: camera, giao diện, nhân vật được trả", restored() and #Workspace.DBBHatch:GetChildren() == 0, `{camera.CameraType} {gui.Enabled}`)
		humanoid.Health = 100
		reset()
	end
	-- (d) ấp liên tiếp: quả sau nhường chỗ, vẫn trả đủ khi xong
	hatchOne("Fire") advance(2) hatchOne("Ice") advance(11)
	check("phim ấp liên tiếp: trả đủ", restored(), `{camera.CameraType} {gui.Enabled}`)
	reset()
	-- (d2) người chơi khác nở trứng: thấy cảnh nở nhưng camera, giao diện, nhân vật của mình không bị đụng
	do
		local before = camera.CFrame
		remote("Hatched"):FireClient(me, { userId = 424242, dragonId = "x1", species = "FireCommon", rarity = "Common", element = "Fire", isNew = true, isFirst = false, position = myRoot.Position + Vector3.new(6, -3, 0) })
		advance(3)
		check("người khác nở trứng: không chiếm camera, không ẩn giao diện, không giữ nhân vật", camera.CameraType ~= CameraType.Scriptable and gui.Enabled and humanoid.WalkSpeed > 0 and hatchUi():FindFirstChild("ThanhTren") == nil and hatchUi().NutBoQua.Visible == false, `{camera.CameraType} {gui.Enabled} {humanoid.WalkSpeed}`)
		check("người khác nở trứng: trứng của họ có mặt, không hiện thẻ", (#Workspace.DBBHatch:GetChildren() >= 1 or useFakes) and hatchCard() == nil, #Workspace.DBBHatch:GetChildren())
		advance(14)
		check("người khác nở trứng: xong thì dọn sạch", #Workspace.DBBHatch:GetChildren() == 0, #Workspace.DBBHatch:GetChildren())
	end
	-- (d3) có tường chắn phía sau trứng (phía xa chủ nhân): camera chọn bên trống và không bao giờ nằm sau tường
	do
		local owner = myRoot.Position
		local p3 = hatchOne("Ice")
		local away = Vector3.new(p3.position.X - owner.X, 0, p3.position.Z - owner.Z).Unit
		raycastHook = function(origin, direction)
			local flat = Vector3.new(direction.X, 0, direction.Z)
			if direction.Magnitude > 2 and flat.Magnitude > 0.5 and flat.Unit:Dot(away) > 0.85 and origin.Y > p3.position.Y + 0.5 then
				return { Position = origin + direction.Unit * 3.5, Instance = Workspace.Terrain, Normal = -direction.Unit }
			end
			return nil
		end
		local focus = p3.position + Vector3.new(0, 2.1, 0)
		local behind, closest = 0, math.huge
		advance(9, function()
			local rel = camera.CFrame.Position - focus
			local flat = Vector3.new(rel.X, 0, rel.Z)
			if flat.Magnitude > 0.1 and flat.Unit:Dot(away) > 0.85 and rel.Magnitude > 3.7 then behind += 1 end
			closest = math.min(closest, rel.Magnitude)
		end)
		raycastHook = nil
		check("phim: có tường chắn thì camera không bao giờ nằm sau tường", behind == 0, `{behind} khung`)
		check("phim: bị chắn thì kéo vào gần chứ không chui vào trứng", closest > 1.4, closest)
		reset()
	end
	-- (e) giảm hiệu ứng: camera đứng yên, không thanh đen, bản ngắn
	clientModule("Settings").set("reducedEffects", true)
	local p2 = hatchOne("Fire")
	advance(1.5)
	local a = camera.CFrame.Position
	advance(1)
	local b = camera.CFrame.Position
	check("giảm hiệu ứng: camera đứng yên, không thanh đen, giao diện không ẩn", (a - b).Magnitude < 0.5 and hatchUi():FindFirstChild("ThanhTren") == nil and gui.Enabled, `{camera.CameraType} {(a - b).Magnitude} {gui.Enabled}`)
	advance(4)
	check("giảm hiệu ứng: bản ngắn, thẻ hiện trước giây 5", hatchCard() ~= nil, "chưa")
	clientModule("Settings").set("reducedEffects", false)
	reset()
	-- (g) bỏ qua cảnh đã xem: không chiếm camera, thẻ tên (ra con gì) hiện trong 2 giây; quả đầu tiên thì vẫn chiếu đủ
	clientModule("Settings").set("skipSeenCutscenes", true)
	hatchOne("Fire")
	local taken = false
	advance(2, function() taken = taken or camera.CameraType == CameraType.Scriptable or not gui.Enabled end)
	check("bỏ qua cảnh đã xem: không chiếm camera, thẻ tên hiện trong 2 giây", not taken and hatchCard() ~= nil, `{taken} {hatchCard()}`)
	reset()
	clientModule("Settings").set("skipSeenCutscenes", false)
	hatchOne("Fire")
	advance(2)
	check("tắt bỏ qua thì phim chiếu lại đủ", camera.CameraType == CameraType.Scriptable and hatchCard() == nil, camera.CameraType)
	advance(10)
	reset()
	check("sau mọi trường hợp ngắt, camera và nhân vật vẫn bình thường", restored(), `{camera.CameraType} {gui.Enabled} {humanoid.WalkSpeed}`)
	if useFakes then
		local order = {}
		for _, c in effects.cues do order[#order + 1] = c.name end
		local text = table.concat(order, ",")
		check("phim gọi đủ tên tiếng theo nhịp", text:find("EggShake,EggCrack1", 1, true) and text:find("EggCrack2", 1, true) and text:find("EggCrack3", 1, true) and text:find("EggHold,EggBurst,HatchReveal_Common,BabyPeek,BabyShake", 1, true) ~= nil, text:sub(1, 200))
	end
end
renderSteps.RobloxCam = nil
gold.Value = 5000
remote("HatchEgg"):FireServer(5)
remote("HatchEgg"):FireServer("Dat")
advance(1.6)
check("hệ sai không gây lỗi, không mất tiền", gold.Value == 5000, gold.Value)
eggRoll = 0.999
remote("HatchEgg"):FireServer("Storm")
advance(1.7)
local mythic = view.dragons[#view.dragons]
check("ra Thần thoại thì tự khóa, bảo hiểm về 0", mythic.species == "StormMythic" and mythic.locked and view.pity == 0, mythic.species)
eggRoll = 0
remote("SelectDragon"):FireServer(mythic.id)
advance(0.3)
check("đổi rồng chính: attribute mới, rồng mới vẫn cấp 1", me:GetAttribute("Species") == "StormMythic" and me:GetAttribute("Rarity") == "Mythic" and me:GetAttribute("Level") == 1, me:GetAttribute("Level"))
remote("NameDragon"):FireServer(mythic.id, "Chửi bậy")
remote("NameDragon"):FireServer(mythic.id, "Sam")
advance(1.2)
check("chỉ nhận tên trong danh sách", me:GetAttribute("DragonName") == "Sam", me:GetAttribute("DragonName"))
remote("ReleaseDragon"):FireServer(mythic.id)
advance(0.2)
local before2 = #view.dragons
local twin = nil
for _, dragon in view.dragons do
	if dragon.species == "FireCommon" then
		twin = dragon.id
	end
end
local xpBefore = me:GetAttribute("Level") * 1e6 + me:GetAttribute("Xp")
remote("LockDragon"):FireServer(twin, true)
remote("ReleaseDragon"):FireServer(twin)
advance(1.2)
check("rồng chính và rồng khóa không thả được", #view.dragons == before2, #view.dragons)
remote("LockDragon"):FireServer(twin, false)
remote("ReleaseDragon"):FireServer(twin)
advance(0.3)
check("thả rồng trùng: bớt một con, rồng chính thêm XP", #view.dragons == before2 - 1 and me:GetAttribute("Level") * 1e6 + me:GetAttribute("Xp") > xpBefore, #view.dragons)
advance(6)
if hatchCard() then
	tap(hatchCard().DeSau)
end

-- Mở từng bảng bằng nút thật
local function cards(window)
	local n = 0
	for _, item in window:GetDescendants() do
		if item.ClassName == "ScrollingFrame" then
			for _, child in item:GetChildren() do
				n += if child.ClassName == "TextButton" then 1 else 0
			end
		end
	end
	return n
end
tap(gui.ThanhMenu.NutBook)
advance(1)
check("Sổ Tay có đủ 20 loài", gui.BangSoTay.Visible and cards(gui.BangSoTay) == 20, cards(gui.BangSoTay))
tap(gui.ThanhMenu.NutDragons)
advance(1)
check("mở bảng Rồng thì Sổ Tay đóng; đủ số rồng", gui.BangRong.Visible and not gui.BangSoTay.Visible and cards(gui.BangRong) == #view.dragons, cards(gui.BangRong))
tap(gui.ThanhMenu.NutEgg)
advance(0.2)
gold.Value = 60
count = #hatched
tap(gui.BangTrung:FindFirstChild("TrungIce", true))
tap(gui.BangTrung:FindFirstChild("Ap", true))
advance(0.2)
check("ấp qua bảng Trứng, bảng tự đóng", #hatched == count + 1 and hatched[#hatched].element == "Ice" and not gui.BangTrung.Visible, #hatched - count)
advance(8.8) -- thẻ hiện ở giây 8,2 của phim
tap(hatchCard().DeSau)
remote("SaveSettings"):FireServer({ volMusic = 0.25, bay = "x", quality = 5 })
advance(0.2)
local corrected = pivots
dataOf(myRoot).falls = false -- mặt đất giả không có sàn của tổ
tap(gui.ThanhMenu.NutNest)
advance(3)
check("về tổ: có số tổ, chỉ dịch chuyển một lần", me:GetAttribute("Nest") == 1 and pivots == corrected + 1, pivots - corrected)
myRoot.CFrame = CFrame.new(0, 3, 14)
advance(3)

-- Bệ trứng và kết quả dựng thế giới dạng mới
local WorldResult = loaded["src/server/WorldResult.luau"][1]
local parsed = WorldResult.read({ nests = { CFrame.new() }, eggStand = CFrame.new(1, 2, 3) })
check("đọc được kết quả thế giới dạng mới", #parsed.nests == 1 and parsed.stands ~= nil, #parsed.nests)
if not Workspace:FindFirstChild("DBBStandEgg") then
	WorldResult.markStands(parsed.stands, Workspace)
	Workspace.ChildAdded:Fire(Workspace.DBBStandEgg)
end
Workspace.DBBStandEgg.MoBang.Triggered:Fire()
advance(0.1)
check("lại gần bệ trứng mở được bảng Trứng", gui.BangTrung.Visible, "không mở")
clientModule("PanelKit").close()

-- Hồ sơ thật sự được ghi, rời đi vào lại vẫn còn
local again = addPlayer(900, "Player9", Vector3.new(5, 3, 14))
Players.PlayerAdded:Fire(again)
advance(1)
remote("HatchEgg").OnServerEvent:Fire(again, "Wind")
advance(1.7)
remote("SelectDragon").OnServerEvent:Fire(again, "d1")
again.leaderstats["Vảy Vàng"].Value = 321
advance(0.5)
local nest = again:GetAttribute("Nest")
Players.PlayerRemoving:Fire(again)
table.remove(playerList, table.find(playerList, again))
again.Parent = nil
advance(1)
check("rời đi: hồ sơ đã ghi và mở khóa", stored.p_900 and stored.p_900.data.gold == 321 and stored.p_900.lock == nil, stored.p_900 and stored.p_900.data.gold)
again = addPlayer(900, "Player9", Vector3.new(5, 3, 14))
Players.PlayerAdded:Fire(again)
advance(1.5)
check("vào lại: còn nguyên tiền và rồng, rồng đi theo ngay", again.leaderstats["Vảy Vàng"].Value == 321 and again:GetAttribute("Element") == "Wind" and again:GetAttribute("Nest") == nest, again:GetAttribute("Element"))
gold.Value = 777
task.spawn(closeServer)
advance(2)
check("server tắt: mọi hồ sơ được lưu", stored["p_-1"].data.gold == 777 and stored["p_-1"].lock == nil and stored["p_-1"].data.settings.volMusic == 0.25, stored["p_-1"].data.gold)
if useFakes then
	check("trứng, hiệu ứng nở và âm thanh thật được gọi đủ", effects.egg.Open >= 4 and effects.egg.Destroy >= effects.bursts and effects.cracks >= 12 and effects.bursts >= 4 and effects.pillars == 1, `{effects.cracks} {effects.bursts} {effects.pillars} {effects.egg.Destroy}/{effects.egg.SetPose}`)
end
check("không có lỗi chạy nào ở mốc 3 và 4", #errors == 0, errors[1])

print(`\nKết quả mô phỏng: {passed} đạt, {failed} lỗi`)
for i = 1, math.min(3, #errors) do
	print(errors[i])
end
local seen = {}
for _, text in warnings do
	if not seen[text] then
		seen[text] = true
		print("  warn: " .. text)
	end
end
if failed > 0 then
	error("Có test lỗi")
end
