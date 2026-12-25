-- Chạy đúng các file dựng cảnh trong một "Roblox giả" tối thiểu. Dùng chung cho dump.luau (ảnh duyệt) và tests/world.luau.
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")

-- options (tùy chọn): { services = { [tên] = dịch vụ giả }, env = { [tên] = giá trị ghi đè môi trường }, cho bài kiểm tra cần thêm dịch vụ
return function(options)
	options = options or {}
	local game = roblox.Instance.new("DataModel")
	local Workspace = game:GetService("Workspace")
	local scene = { game = game, Workspace = Workspace, voxels = {}, waits = 0, clock = 0 }
	-- lune chỉ cho đăng ký một lần mỗi tiến trình: dựng cảnh lần hai (bài kiểm tra cần nhiều máy) thì dùng lại bản đã đăng ký
	local function method(...)
		pcall(roblox.implementMethod, ...)
	end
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
	method("Terrain", "WriteVoxels", function(_, region, _, materials, occupancy)
		table.insert(scene.voxels, { center = region.CFrame.Position, size = region.Size, materials = materials, occupancy = occupancy })
	end)
	method("PVInstance", "PivotTo", function(part, cf)
		part.CFrame = cf * part.PivotOffset:Inverse()
	end)
	-- thuộc tính không có mặc định trong lune
	local extra = setmetatable({}, { __mode = "k" })
	local store = {}
	local n = 0
	local function slot(o)
		local id = o:GetAttribute("__id")
		if not id then
			n += 1
			id = n
			o:SetAttribute("__id", id)
			store[id] = {}
		end
		return store[id]
	end
	for class, names in { BasePart = { LocalTransparencyModifier = 0 }, Bone = { Transform = roblox.CFrame.new() } } do
		for name, default in names do
			pcall(roblox.implementProperty, class, name, function(o)
				local v = slot(o)[name]
				return if v == nil then default else v
			end, function(o, v)
				slot(o)[name] = v
			end)
		end
	end
	local sources, loaded = {}, {}
	local function mount(path, parent, name)
		local folder = roblox.Instance.new("Folder")
		folder.Name = name
		for _, entry in fs.readDir(path) do
			local full = path .. "/" .. entry
			if fs.isDir(full) then
				mount(full, folder, entry)
			elseif entry:find("%.luau$") and not entry:find("^Dragon") and not entry:find("^Vfx") then
				local item = roblox.Instance.new("ModuleScript")
				item.Name = entry:gsub("%.luau$", ""):gsub("%.%a+$", "")
				item:SetAttribute("Path", full)
				item.Parent = folder
				sources[full] = true
			end
		end
		folder.Parent = parent
		return folder
	end
	local env
	local instance = { new = function(class)
		local o = roblox.Instance.new(class)
		if o:IsA("BasePart") then
			for k, v in { Transparency = 0, CanCollide = true, CanQuery = true, CastShadow = true, PivotOffset = roblox.CFrame.new(), Material = roblox.Enum.Material.Plastic, LocalTransparencyModifier = 0 } do
				o[k] = v
			end
		end
		return o
	end }
	-- MeshLoader giả: chỉ ghi tên mesh, tâm (0,0,0) nên CFrame của khối chính là gốc Blender
	local names = {}
	local meshLoader = { create = function(data, part)
		local o = instance.new("MeshPart")
		o.Size = roblox.Vector3.one
		o.Color = roblox.Color3.new(1, 1, 1)
		o.Material = roblox.Enum.Material.SmoothPlastic
		o:SetAttribute("Mesh", names[data])
		o:SetAttribute("Part", part or "mesh")
		for _, bone in data.bones or {} do
			local b = roblox.Instance.new("Bone")
			b.Name = bone.name
			b.Parent = o
		end
		return o
	end }
	env = {
		game = { JobId = "", GetService = function(_, name)
			if options.services and options.services[name] then
				return options.services[name]
			end
			if name == "Players" then
				return { LocalPlayer = { GetAttribute = function() end } }
			end
			if name == "CollectionService" then
				return { AddTag = function() end }
			end
			return game:GetService(name)
		end },
		workspace = Workspace,
		Instance = instance,
		task = { spawn = function(f, ...)
			f(...)
		end, wait = function()
			scene.waits += 1
		end },
		os = { clock = function()
			return 0
		end },
		warn = function(...)
			print("WARN", ...)
			scene.warned = true
		end,
		Random = { new = function()
			local s = 7
			return { NextNumber = function(_, a, b)
				s = (s * 48271) % 2147483647
				return a + (b - a) * s / 2147483647
			end }
		end },
		require = function(item)
			if options.modules and options.modules[item.Name] then
				return options.modules[item.Name]
			elseif item.Name == "MeshLoader" then
				return meshLoader
			elseif item.Name == "LeafSkin" then -- cần EditableImage thật
				return { load = function()
					return true
				end, put = function(mesh, _, tint)
					local skin = roblox.Instance.new("SurfaceAppearance")
					skin.Color = tint or roblox.Color3.new(1, 1, 1)
					skin.Parent = mesh
					return true
				end }
			elseif item.Name == "BamGate" then -- cần Remote và ProximityPrompt thật
				return { new = function() end }
			end
			local path = item:GetAttribute("Path")
			if not loaded[path] then
				local e = table.clone(env)
				e.script = item
				loaded[path] = { luau.load(fs.readFile(path), { debugName = path, environment = e })() }
				if type(loaded[path][1]) == "table" then
					names[loaded[path][1]] = item.Name
				end
			end
			return loaded[path][1]
		end,
	}
	for k, v in roblox do
		env[k] = env[k] or v
	end
	for k, v in options.env or {} do
		env[k] = v
	end
	-- nhân bản phải kèm thuộc tính phụ mặc định; Clone của lune đủ dùng
	local shared = mount("src/shared", game:GetService("ReplicatedStorage"), "DBB")
	scene.server = mount("src/server", game:GetService("ServerScriptService"), "DBB")
	scene.client = mount("src/client", game:GetService("StarterPlayer"), "DBB")
	scene.shared = shared
	scene.require = env.require
	return scene
end
