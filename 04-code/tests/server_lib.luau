-- server_lib: chạy Main.server thật trong một Roblox giả bằng bảng Lua thuần (nhanh hơn Instance của lune nhiều lần).
-- Thế giới (WorldBuilder, YardBuilder) được thay bằng mặt phẳng; dữ liệu rừng tre là BambooLayout thật.
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")
local Vector3, CFrame = roblox.Vector3, roblox.CFrame

local lib = {}
local pure = {} -- bản đồ là số thuần và dựng lâu: các server giả dùng chung một bản

-- extra(env): thêm hoặc thay biến môi trường trước khi chạy (ví dụ stub cho Story)
function lib.start(options: any?)
	local opts = options or {}
	local s = { clock = 1000, sent = {} :: { any }, errors = {} :: { string }, warnings = {} :: { string }, players = {} :: { any } }

	-- ===== Tín hiệu và Instance =====
	local function signal()
		local list = {}
		return {
			Connect = function(_, f)
				table.insert(list, f)
				return { Disconnect = function()
					table.remove(list, table.find(list, f) :: number)
				end }
			end,
			Fire = function(_, ...)
				for _, f in table.clone(list) do
					local ok, err = xpcall(f, debug.traceback, ...)
					if not ok then
						table.insert(s.errors, tostring(err))
					end
				end
			end,
		}
	end
	local BASE = { MeshPart = "BasePart", Part = "BasePart" }
	local methods = {}
	local meta = {}
	function meta.__index(self, key)
		local raw = rawget(self, "props")
		if raw[key] ~= nil then
			return raw[key]
		elseif methods[key] then
			return methods[key]
		elseif key == "Position" and raw.CFrame then
			return raw.CFrame.Position
		end
		return methods.FindFirstChild(self, key)
	end
	function meta.__newindex(self, key, value)
		local props = rawget(self, "props")
		if key == "Parent" then
			local old = props.Parent
			if old then
				old.children[self] = nil
			end
			if value then
				value.children[self] = true
			end
		end
		props[key] = value
	end
	local count = 0
	local function new(class)
		count += 1
		local item = setmetatable({ props = { ClassName = class, Name = class }, attributes = {}, children = {} }, meta) :: any
		if class == "RemoteEvent" or class == "UnreliableRemoteEvent" then
			item.props.OnServerEvent = signal()
		end
		return item
	end
	s.new = new
	function methods.SetAttribute(self, name, value)
		assert(value == value, "attribute NaN: " .. name)
		self.attributes[name] = value
	end
	function methods.GetAttribute(self, name)
		return self.attributes[name]
	end
	function methods.IsA(self, class)
		return self.props.ClassName == class or BASE[self.props.ClassName] == class
	end
	function methods.FindFirstChild(self, name)
		for child in self.children do
			if child.props.Name == name then
				return child
			end
		end
		return nil
	end
	function methods.WaitForChild(self, name)
		return assert(methods.FindFirstChild(self, name), "thiếu " .. tostring(name))
	end
	function methods.FindFirstChildOfClass(self, class)
		for child in self.children do
			if child.props.ClassName == class then
				return child
			end
		end
		return nil
	end
	function methods.GetChildren(self)
		local list = {}
		for child in self.children do
			table.insert(list, child)
		end
		return list
	end
	function methods.Destroy(self)
		self.Parent = nil
	end
	function methods.GetPivot(self)
		return self.HumanoidRootPart.CFrame
	end
	function methods.PivotTo(self, cf)
		self.HumanoidRootPart.CFrame = cf
	end
	function methods.GetNetworkPing()
		return s.ping or 0.05
	end
	local function record(self, to, ...)
		if s.onSend then
			s.onSend(self.Name, to, ...)
		end
		if not s.quiet then
			table.insert(s.sent, { name = self.Name, to = to, data = (...) })
		end
	end
	function methods.FireAllClients(self, ...)
		record(self, nil, ...)
	end
	function methods.FireClient(self, player, ...)
		assert(player.UserId, "FireClient cần người chơi")
		record(self, player.UserId, ...)
	end

	-- ===== Service =====
	local services: { [string]: any } = {}
	for _, name in { "Players", "ReplicatedStorage", "ServerScriptService", "Workspace", "RunService", "HttpService", "DataStoreService" } do
		services[name] = new(name)
	end
	local Players = services.Players
	Players.props.PlayerAdded, Players.props.PlayerRemoving = signal(), signal()
	rawset(Players, "GetPlayers", function()
		return table.clone(s.players)
	end)
	services.RunService.props.Heartbeat = signal()
	rawset(services.RunService, "IsStudio", function()
		return opts.studio ~= false
	end)
	rawset(services.RunService, "IsServer", function()
		return true
	end)
	rawset(services.HttpService, "GenerateGUID", function()
		return "guid"
	end)
	rawset(services.Workspace, "GetServerTimeNow", function()
		return s.clock
	end)
	local BambooLayout: any
	rawset(services.Workspace, "Raycast", function(_, from, direction)
		local y = BambooLayout.groundAt(from.X, from.Z)
		return if y <= from.Y and y >= from.Y + direction.Y then { Position = Vector3.new(from.X, y, from.Z) } else nil
	end)

	-- ===== Module =====
	local env: any
	local cache = {}
	local function node(name, path)
		local item = new(if path then "ModuleScript" else "Folder")
		item.props.Name = name
		rawset(item, "path", path)
		return item
	end
	local function mount(path, name)
		local init = path .. "/init.luau"
		local folder = node(name, if fs.isFile(init) then init else nil)
		for _, entry in fs.readDir(path) do
			local full = path .. "/" .. entry
			if fs.isDir(full) then
				if entry ~= "MeshData" then
					mount(full, entry).Parent = folder
				end
			elseif entry:find("%.luau$") and entry ~= "init.luau" then
				node((entry:gsub("%.server%.luau$", ""):gsub("%.luau$", "")), full).Parent = folder
			end
		end
		return folder
	end
	local function load(item)
		if pure[item.path] then
			return pure[item.path]
		end
		if not cache[item] then
			-- Đưa đồ giả vào bằng tham số chứ không thay môi trường: thay môi trường là Luau tắt tối ưu, chậm hơn chục lần
			local names, values = {}, {}
			for name, value in env do
				table.insert(names, name)
				table.insert(values, value)
			end
			local source = `local script, {table.concat(names, ", ")} = ... {fs.readFile(item.path)}`
			local chunk = luau.load(source, { debugName = item.path:gsub("^src/", "") })
			cache[item] = { chunk(item, table.unpack(values)) }
			if item.Name == "BambooLayout" or item.Name == "WorldLayout" then
				pure[item.path] = cache[item][1]
			end
		end
		return cache[item][1]
	end
	s.load = load
	local shared, server = mount("src/shared", "DBB"), mount("src/server", "DBB")
	shared.Parent, server.Parent = services.ReplicatedStorage, services.ServerScriptService
	s.shared, s.server = shared, server

	local function quietPart(cf)
		local part = new("Part")
		part.CFrame = cf
		return part
	end
	cache[server.World.YardBuilder] = { { build = function()
		return new("Folder"), quietPart(CFrame.new(0, 1, 0))
	end } }
	cache[server.World.WorldBuilder] = { { RINGS = { Vector3.new(0, 900, 0) }, build = function()
		return {}
	end } }
	cache[server.World.NestKit] = { {} }

	env = {
		game = {
			GameId = 0,
			JobId = "job",
			GetService = function(_, name)
				return services[name] or error("chưa giả service " .. name)
			end,
			BindToClose = function() end,
		},
		workspace = services.Workspace,
		Instance = { new = new },
		Vector3 = Vector3,
		CFrame = CFrame,
		Color3 = roblox.Color3,
		Enum = roblox.Enum,
		RaycastParams = { new = function()
			return {}
		end },
		Random = { new = function()
			return {
				NextNumber = function(_, a, b)
					return (a or 0) + math.random() * ((b or 1) - (a or 0))
				end,
				NextInteger = function(_, a, b)
					return math.random(a, b)
				end,
			}
		end },
		task = { spawn = function(f, ...)
			f(...)
		end, wait = function() end },
		warn = function(...)
			table.insert(s.warnings, table.concat({ ... }, " "))
		end,
		require = load,
	}
	if opts.env then
		opts.env(env, s)
	end
	s.Config = load(shared.Config)
	BambooLayout = load(shared.BambooLayout)
	s.layout = BambooLayout

	-- Bắt lấy bộ service mà Main đưa cho RemoteHandlers
	local handlers = load(server.RemoteHandlers)
	local bind = handlers.bind
	handlers.bind = function(list)
		s.services = list
		bind(list)
	end
	load(server.Main)

	-- ===== Điều khiển =====
	function s.join(userId, element, at, level, stage)
		local player = new("Player")
		player.props.UserId, player.props.DisplayName, player.props.CharacterAdded = userId, "P" .. userId, signal()
		player.Parent = Players
		local character, root, humanoid = new("Model"), new("Part"), new("Humanoid")
		root.props.Name, root.props.CFrame, humanoid.props.Health = "HumanoidRootPart", CFrame.new(at), 100
		root.Parent, humanoid.Parent = character, character
		player.props.Character = character
		table.insert(s.players, player)
		Players.PlayerAdded:Fire(player)
		local session = s.services.players:Get(userId)
		if element then
			session.profile.dragons = { {
				id = "d1", species = element .. "Common", level = level or 1, xp = 0, nameKey = "", locked = false, zone = 1,
				stage = stage or 1, stats = { hp = 0, atk = 0, skill = 0, mana = 0 }, autoStats = false, overflowXp = 0,
			} }
			session.profile.mainId, session.profile.nextId = "d1", 2
			s.services.dragons:ShowMain(userId)
		end
		return player, session
	end
	function s.leave(player)
		Players.PlayerRemoving:Fire(player)
		table.remove(s.players, table.find(s.players, player) :: number)
		player.Parent = nil
	end
	function s.at(player, position)
		player.Character:PivotTo(CFrame.new(position))
		s.services.motion:Reset(player.UserId)
	end
	function s.fire(player, name, ...)
		services.ReplicatedStorage.DBBRemotes[name].OnServerEvent:Fire(player, ...)
	end
	function s.run(seconds, each)
		for _ = 1, math.floor(seconds * 20 + 0.5) do
			s.clock += 0.05
			services.RunService.Heartbeat:Fire(0.05)
			if each then
				each()
			end
		end
	end
	function s.count(name, to)
		local n, last = 0, nil
		for _, item in s.sent do
			if item.name == name and (not to or item.to == to) then
				n += 1
				last = item.data
			end
		end
		return n, last
	end
	function s.clear()
		table.clear(s.sent)
	end
	return s
end

-- Quái gọi tay trong bài kiểm: bỏ qua lúc trồi từ đất (chưa ai đánh được)
function lib.skipRise(mobs: any)
	mobs.Spawn = function(self, ...)
		local id = getmetatable(self).__index.Spawn(self, ...)
		if id then
			self:Get(id).brain.state = "Idle"
		end
		return id
	end
end

return lib
