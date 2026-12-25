-- "Roblox giả" gọn nhẹ để chạy THẬT các module trong src/client/Vfx bằng lune (kiểm tra + dựng hình duyệt).
-- Instance là bảng Lua; Vector3/CFrame/Color3... lấy từ @lune/roblox. Mesh giả nhưng có đủ xương như MeshLoader tạo.
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")
local process = require("@lune/process")
local ROOT = process.cwd
if not fs.isDir(ROOT .. "src/client/Vfx") then
	ROOT = process.cwd .. "/"
end
local fake = { clock = 0, created = {}, live = 0, cloned = 0, warnings = {}, bulk = 0, moved = 0, raycasts = 0, camera = nil, emitted = 0, onEmit = nil }

local Object = {}
local function wrap(class)
	local self = { ClassName = class, Name = class, _children = {}, _attributes = {}, _id = 0, LocalTransparencyModifier = 0 }
	fake.created[class] = (fake.created[class] or 0) + 1
	return setmetatable(self, Object)
end
local methods = {}
Object.__index = function(self, key)
	if key == "Parent" then
		return rawget(self, "_parent")
	end
	local method = methods[key]
	if method then
		return method
	end
	for _, child in rawget(self, "_children") do
		if child.Name == key then
			return child
		end
	end
	return nil
end
Object.__newindex = function(self, key, value)
	if key == "Parent" then
		local old = rawget(self, "_parent")
		if old then
			local i = table.find(old._children, self)
			if i then
				table.remove(old._children, i)
			end
		end
		rawset(self, "_parent", value)
		if value then
			table.insert(value._children, self)
		end
	else
		assert(value == value, "NaN gán vào " .. tostring(key))
		rawset(self, key, value)
	end
end
function methods.FindFirstChild(self, name, deep)
	for _, child in self._children do
		if child.Name == name then
			return child
		end
	end
	if deep then
		for _, child in self._children do
			local found = child:FindFirstChild(name, true)
			if found then
				return found
			end
		end
	end
	return nil
end
function methods.WaitForChild(self, name)
	local child = self:FindFirstChild(name)
	assert(child, "WaitForChild treo: " .. name)
	return child
end
function methods.GetDescendants(self)
	local list = {}
	local function walk(node)
		for _, child in node._children do
			table.insert(list, child)
			walk(child)
		end
	end
	walk(self)
	return list
end
function methods.GetChildren(self)
	return table.clone(self._children)
end
function methods.IsA(self, class)
	local up = { MeshPart = { "BasePart", "PVInstance" }, Part = { "BasePart", "PVInstance" }, Bone = { "Attachment" } }
	return self.ClassName == class or class == "Instance" or table.find(up[self.ClassName] or {}, class) ~= nil
end
function methods.Clone(self)
	fake.cloned += 1
	local copy = wrap(self.ClassName)
	for key, value in self do
		if key ~= "_children" and key ~= "_parent" and key ~= "_attributes" then
			rawset(copy, key, value)
		end
	end
	copy._attributes = table.clone(self._attributes)
	for _, child in self._children do
		child:Clone().Parent = copy
	end
	return copy
end
function methods.Destroy(self)
	self.Parent = nil
	rawset(self, "destroyed", true)
	for _, child in table.clone(self._children) do
		child:Destroy()
	end
end
function methods.SetAttribute(self, key, value)
	self._attributes[key] = value
end
function methods.GetAttribute(self, key)
	return self._attributes[key]
end
function methods.Emit(self, n)
	rawset(self, "emitted", (rawget(self, "emitted") or 0) + n)
	fake.emitted += n
	assert(n == math.floor(n) and n > 0, "số hạt lẻ " .. tostring(n))
	local at = self.Parent and self.Parent.WorldCFrame
	if rawget(self, "lastFrame") == fake.clock and rawget(self, "lastAt") ~= at then
		error("một vòi bắn hai chỗ trong cùng một khung: engine chỉ lấy chỗ cuối")
	end
	rawset(self, "lastFrame", fake.clock)
	rawset(self, "lastAt", at)
	if fake.onEmit then
		fake.onEmit(self, n)
	end
end
function methods.Clear() end
function methods.SetTextureOffset(self, v)
	assert(v == v, "NaN offset")
	rawset(self, "offset", v)
end
function methods.PivotTo(self, cf)
	self.CFrame = cf * roblox.CFrame.new(self._attributes.Center or roblox.Vector3.zero)
end
fake.new = wrap

-- dịch vụ
local services = {}
local function service(name)
	services[name] = services[name] or wrap(name)
	return services[name]
end
local Workspace, RunService = service("Workspace"), service("RunService")
local steps = {}
rawset(RunService, "BindToRenderStep", function(_, name, _priority, fn) steps[name] = fn end)
rawset(RunService, "UnbindFromRenderStep", function(_, name) steps[name] = nil end)
rawset(RunService, "IsStudio", function() return true end)
rawset(Workspace, "BulkMoveTo", function(_, parts, frames)
	assert(#parts == #frames, "lệch số part và CFrame")
	fake.bulk += 1
	fake.moved += #parts
	local eye = fake.camera.CFrame
	local park = eye.Position - eye.LookVector * 45 -- chỗ Common giấu mảnh, xem Common.finish
	for i, part in parts do
		assert(not rawget(part, "destroyed"), "di chuyển part đã huỷ")
		part.CFrame = frames[i]
		rawset(part, "parked", (frames[i].Position - park).Magnitude < 0.01)
	end
end)
rawset(Workspace, "Raycast", function(_, origin, direction)
	fake.raycasts += 1
	local y = fake.groundY or 0
	if origin.Y < y or origin.Y + direction.Y > y then
		return nil
	end
	local ground = wrap("Part")
	ground.Anchored = true
	return { Position = roblox.Vector3.new(origin.X, y, origin.Z), Normal = roblox.Vector3.yAxis, Instance = ground }
end)
rawset(Workspace, "GetServerTimeNow", function() return fake.clock end)
fake.workspace = Workspace
fake.players = service("Players")
rawset(service("Players"), "GetPlayers", function() return {} end)
rawset(service("Players"), "GetPlayerByUserId", function() return nil end)
local camera = wrap("Camera")
camera.CFrame = roblox.CFrame.new(0, 12, 60)
Workspace.CurrentCamera = camera
fake.camera = camera

-- lịch
local queue = {}
local task = {}
local function resume(thread, ...)
	local ok, err = coroutine.resume(thread, ...)
	if not ok then
		error(tostring(err) .. "\n" .. debug.traceback(thread), 0)
	end
end
function task.spawn(f, ...)
	local thread = if type(f) == "thread" then f else coroutine.create(f)
	resume(thread, ...)
	return thread
end
function task.delay(seconds, f, ...)
	table.insert(queue, { at = fake.clock + seconds, thread = coroutine.create(f), args = { ... } })
end
function task.defer(f, ...)
	task.delay(0, f, ...)
end
function task.wait(seconds)
	table.insert(queue, { at = fake.clock + (seconds or 0), thread = coroutine.running(), args = {} })
	coroutine.yield()
	return seconds or 0
end
-- chạy một khung: hẹn giờ, rồi các bước render (hiệu ứng dùng Common.run)
function fake.frame(dt)
	fake.clock += dt
	local due = {}
	for i = #queue, 1, -1 do
		if queue[i].at <= fake.clock + 1e-9 then
			table.insert(due, table.remove(queue, i))
		end
	end
	table.sort(due, function(a, b) return a.at < b.at end)
	for _, item in due do
		resume(item.thread, table.unpack(item.args))
	end
	for _, fn in table.clone(steps) do
		fn(dt)
	end
end
function fake.running()
	return next(steps) ~= nil
end

-- cây module
local env
local loaded = {}
local sources = {} -- đọc trước: fs.readFile của lune nhường luồng, sẽ phá lịch giả
local function runModule(path, item)
	if not loaded[path] then
		local scriptEnv = table.clone(env)
		scriptEnv.script = item
		loaded[path] = { luau.load(luau.compile(sources[path], { optimizationLevel = 2, coverageLevel = 0, debugLevel = 1 }), { debugName = path:match("[^/]+$"), environment = scriptEnv, injectGlobals = true, codegenEnabled = true })() }
	end
	return loaded[path][1]
end
local function module(name, parent, path, value)
	local item = wrap("ModuleScript")
	item.Name = name
	rawset(item, "path", path)
	if path and (path:find("/client/") or path:find("/Vfx%w*%.luau$") or path:find("DragonAdult") or path:find("DragonYouth") or path:find("SizeLadder")) then
		sources[path] = fs.readFile(path)
	end
	rawset(item, "value", value)
	item.Parent = parent
	return item
end
local shared = wrap("Folder")
shared.Name = "DBB"
shared.Parent = service("ReplicatedStorage")
local meshData = wrap("Folder")
meshData.Name = "MeshData"
meshData.Parent = shared
for _, entry in fs.readDir(ROOT .. "src/shared/MeshData") do
	module(entry:gsub("%.luau$", ""), meshData, ROOT .. "src/shared/MeshData/" .. entry)
end
module("SizeLadder", shared, ROOT .. "src/shared/SizeLadder.luau")
-- Config giả: chỉ có bảng chiêu thật của LOI
local balanceSkills = require("../../src/shared/Balance/Skills")
module("Config", shared, nil, { Skills = balanceSkills.skills, Fusion2 = balanceSkills.fusion })
fake.meshOf = {}
module("MeshLoader", shared, nil, { create = function(data, kind)
	local part = wrap("MeshPart")
	part.CFrame = roblox.CFrame.new()
	local made = {}
	for i, info in data.bones or {} do
		local bone = wrap("Bone")
		bone.Name = info.name
		bone.Transform = roblox.CFrame.new()
		bone.rest = info.pos
		bone.Parent = if info.parent > 0 then made[info.parent] else part
		made[i] = bone
	end
	rawset(part, "kind", kind or "mesh")
	return part
end })
local client = wrap("Folder")
client.Name = "DBB"
local vfx = wrap("Folder")
vfx.Name = "Vfx"
vfx.Parent = client
local function addDir(dir, parent) -- thư mục con (Vfx/Skill) thành Folder, module bên trong nạp như thật
	for _, entry in fs.readDir(dir) do
		local full = dir .. "/" .. entry
		if fs.isDir(full) then
			local folder = wrap("Folder")
			folder.Name = entry
			folder.Parent = parent
			addDir(full, folder)
		else
			module(entry:gsub("%.luau$", ""), parent, full)
		end
	end
end
fake.client = client
addDir(ROOT .. "src/client/Vfx", vfx)
fake.particles = 1 -- giá trị Settings.get("particles") của máy giả
-- VFX_XEM=1: xem trước bằng ảnh tự vẽ dù chưa có mã (hat_ve.py đọc thẳng art/vfx/tex/<tên>.png)
module("ImageIds", client, ROOT .. "src/client/ImageIds.luau", if process.env.VFX_XEM then setmetatable({}, { __index = function(_, key) return if key == "VfxGlow" or key == "VfxStar" then nil else "tex/" .. key:sub(4) .. ".png" end }) else nil)
module("Settings", client, nil, { get = function(key) return if key == "particles" then fake.particles else nil end })
for _, name in { "YouthAnimator", "AdultAnimator" } do
	if fs.isFile(ROOT .. "src/client/" .. name .. ".luau") then
		module(name, client, ROOT .. "src/client/" .. name .. ".luau")
	end
end

local seed = 7
env = {
	game = { GetService = function(_, name) return service(name) end },
	workspace = Workspace,
	Instance = { new = wrap },
	task = task,
	os = { clock = function() return fake.clock end },
	warn = function(...)
		local words = {}
		for _, v in { ... } do table.insert(words, tostring(v)) end
		table.insert(fake.warnings, table.concat(words, " "))
	end,
	RaycastParams = { new = function() return {} end },
	Random = { new = function(s)
		local rng = (s or 0) * 7919 + seed
		return { NextNumber = function(_, a, b)
			rng = (rng * 16807 + 11) % 2147483647
			return (a or 0) + rng / 2147483647 * ((b or 1) - (a or 0))
		end, NextInteger = function(_, a, b)
			rng = (rng * 16807 + 11) % 2147483647
			return a + rng % (b - a + 1)
		end }
	end },
	require = function(item)
		return rawget(item, "value") or runModule(item.path, item)
	end,
}
for name, value in roblox do
	env[name] = env[name] or value
end
function fake.load(name) -- "Aura" trong Vfx, hoặc "AdultAnimator" ở client
	local item = vfx:FindFirstChild(name) or client:FindFirstChild(name)
	return item and env.require(item)
end
function fake.kit() return env.require(vfx:FindFirstChild("Kit", true)) end
function fake.fusion() return env.require(vfx:FindFirstChild("Fusion", true)) end
function fake.has(name)
	return (meshData:FindFirstChild(name) or client:FindFirstChild(name)) ~= nil
end
fake.folder = function() return Workspace:FindFirstChild("DBB_Vfx") end
fake.roblox = roblox
-- dải sáng và đèn của Soft đang bật
function fake.glowing()
	local beams, lights = 0, 0
	local host = Workspace:FindFirstChild("HatMem")
	for _, item in if host then host:GetDescendants() else {} do
		if item.ClassName == "Beam" and item.Enabled then beams += 1 elseif item.ClassName == "PointLight" and item.Enabled then lights += 1 end
	end
	return beams, lights
end
-- mọi mảnh đang hiện
function fake.visible()
	local list = {}
	local folder = Workspace:FindFirstChild("DBB_Vfx")
	for _, part in if folder then folder._children else {} do
		if part.ClassName == "MeshPart" and (part.Transparency or 0) < 0.99 and not rawget(part, "parked") then
			table.insert(list, part)
		end
	end
	return list
end
return fake
