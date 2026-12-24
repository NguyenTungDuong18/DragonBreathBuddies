-- Chạy code thật của game ngoài Roblox (lune): Animator + SpeciesLook.dress + EggView với Instance giả,
-- rồi ghi vị trí từng mesh, từng xương và bảng đổi màu ra JSON cho look.py vẽ.
-- lune run art/species/sim.luau <jobs.json> <out.json>   (chạy ở thư mục gốc dự án)
local fs, serde, roblox, luau, process = require("@lune/fs"), require("@lune/serde"), require("@lune/roblox"), require("@lune/luau"), require("@lune/process")
local ROOT = "src/"
local M = {}
local datas: { [string]: any } = {}
local owner = {} -- khối dữ liệu -> tên file, tên phần
local function dataOf(name: string)
	if datas[name] == nil then
		local path = ROOT .. "shared/MeshData/" .. name .. ".luau"
		if not fs.isFile(path) then datas[name] = false return false end
		local d = luau.load(luau.compile(fs.readFile(path)), { debugName = name })()
		d.__name = name
		for k, v in d do if type(v) == 'table' and v.vertices then owner[v.pos] = { name, k, v.scale } end end
		datas[name] = d
	end
	return datas[name]
end
M.dataOf = dataOf

--------------------------------------------------------------- Instance giả
local meta = {}
local methods = {}
function methods.GetDescendants(self) local out = {} local function walk(x) for _, c in x._children do out[#out + 1] = c walk(c) end end walk(self) return out end
function methods.GetChildren(self) return self._children end
function methods.FindFirstChild(self, name, deep) for _, c in self._children do if c.Name == name then return c end end if deep then for _, c in self._children do local r = methods.FindFirstChild(c, name, true) if r then return r end end end return nil end
function methods.WaitForChild(self, name) return methods.FindFirstChild(self, name) end
function methods.IsA(self, class) return self.ClassName == class or (class == "BasePart" and (self.ClassName == "MeshPart" or self.ClassName == "Part")) end
function methods.GetAttribute(self, name) return self._attr[name] end
function methods.SetAttribute(self, name, v) self._attr[name] = v end
function methods.PivotTo(self, cf) if self.ClassName == "Model" then for _, p in self._children do if p.CFrame then p:PivotTo(cf) end end return end self.CFrame = cf * self.PivotOffset:Inverse() end
function methods.GetPivot(self) return self.CFrame * self.PivotOffset end
function methods.Destroy(self) self.Parent = nil self._dead = true end
function methods.Emit() end
function methods.Clone(self) error("không clone trong mô phỏng") end
meta.__index = function(self, k) return methods[k] or rawget(self, "_p")[k] end
meta.__newindex = function(self, k, v)
	if k == "Parent" then
		local old = self._p.Parent
		if old then local i = table.find(old._children, self) if i then table.remove(old._children, i) end end
		if v then table.insert(v._children, self) end
	end
	if typeof(v) == "CFrame" then local x = v.X if x ~= x then error("NaN ở " .. k .. " của " .. tostring(self._p.Name)) end end
	self._p[k] = v
end
local made = 0
local function inst(class, parent) made += 1 local self = setmetatable({ _p = { ClassName = class, Name = class, CFrame = roblox.CFrame.new(), Transform = roblox.CFrame.new(), PivotOffset = roblox.CFrame.new(), Color = roblox.Color3.new(1, 1, 1), Transparency = 0, LocalTransparencyModifier = 0 }, _children = {}, _attr = {} }, meta) if parent then self.Parent = parent end return self end
M.inst = inst
M.count = function() return made end

--------------------------------------------------------------- môi trường game giả
local v3 = roblox.Vector3
local folder = setmetatable({}, { __index = function(_, k)
	if k == "WaitForChild" or k == "FindFirstChild" then return function(_, name) return dataOf(name) or nil end end
end })
local Loader = {}
-- Hộp bao thô (tọa độ gốc của mesh) đọc thẳng từ MeshData: int16 * scale, base64
local B64 = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
local B64V = {} for i = 1, 64 do B64V[string.byte(B64, i)] = i - 1 end
local boxes = {}
local function b64bytes(text)
	local bytes, n = {}, 0
	for i = 1, #text - 3, 4 do
		local a, b, c, d = string.byte(text, i, i + 3)
		local v = B64V[a] * 262144 + B64V[b] * 4096 + (B64V[c] or 0) * 64 + (B64V[d] or 0)
		bytes[n + 1], bytes[n + 2], bytes[n + 3] = v // 65536, v // 256 % 256, v % 256 n += 3
	end
	return bytes
end
-- base64 -> buffer, để gọi các hàm thuần của MeshLoader thật ngoài Roblox
local function b64buffer(text) local b = b64bytes(text) local s = table.create(#b) for i, x in b do s[i] = string.char(x) end return buffer.fromstring(table.concat(s)) end
M.b64buffer = b64buffer
local function rawBox(packed)
	if boxes[packed] then return boxes[packed][1], boxes[packed][2] end
	local bytes = b64bytes(packed.pos)
	local low, high = v3.new(math.huge, math.huge, math.huge), v3.new(-math.huge, -math.huge, -math.huge)
	local function i16(k) local x = bytes[k] + bytes[k + 1] * 256 return if x >= 32768 then x - 65536 else x end
	for i = 0, packed.vertices - 1 do
		local p = v3.new(i16(i * 6 + 1) * packed.scale, i16(i * 6 + 3) * packed.scale, i16(i * 6 + 5) * packed.scale)
		low, high = low:Min(p), high:Max(p)
	end
	boxes[packed] = { low, high }
	return low, high
end
M.rawBox = rawBox
-- Bật thì MeshPart giả đặt PivotOffset = -tâm hộp bao như MeshLoader thật (mặc định tắt để không đổi hình xem trước)
M.faithfulPivot = false
function Loader.create(data, kind, look)
	local part = inst("MeshPart")
	local packed = data[kind or "mesh"] local own = owner[packed.pos]
	if M.faithfulPivot then
		local low, high = rawBox(packed)
		part.PivotOffset = roblox.CFrame.new(-(low + high) / 2)
		-- đỉnh thật nằm lệch đi đúng phần MeshLoader thật trừ lúc dựng (mesh không xương); vẽ thô quanh CFrame
		rawset(part, "_shift", M.load("shared/MeshLoader").vertexShift(packed, data.bones ~= nil, b64buffer))
	end
	rawset(part, "_info", { mesh = own[1], kind = own[2], look = look, data = data, ratio = packed.scale / own[3] })
	if data.bones then
		local list = {}
		for i, b in data.bones do
			local bone = inst("Bone") bone.Name = b.name
			local at = v3.new(b.pos[1], b.pos[2], b.pos[3])
			if b.parent > 0 then local q = data.bones[b.parent].pos bone.CFrame = roblox.CFrame.new(at - v3.new(q[1], q[2], q[3])) bone.Parent = list[b.parent]
			else bone.CFrame = roblox.CFrame.new(at) bone.Parent = part end
			list[i] = bone
		end
	end
	return part
end
local localPlayer = inst("Player") localPlayer:SetAttribute("VfxQuality", "High")
M.localPlayer = localPlayer
local ws = inst("Workspace") ws.CurrentCamera = inst("Camera") ws.CurrentCamera.CFrame = roblox.CFrame.new(0, 6, -30)
rawset(ws, "BulkMoveTo", function(_, parts, cfs) for i, p in parts do p.CFrame = cfs[i] end end)
local load
local shared = { WaitForChild = function(_, name) if name == "MeshLoader" then return Loader end if name == "MeshData" then return folder end return nil end, FindFirstChild = function(_, name) return if name == "Species" then load("shared/Species") else nil end }
local services = { ReplicatedStorage = { WaitForChild = function() return shared end }, Players = { LocalPlayer = localPlayer }, Workspace = ws }
local game_ = { GetService = function(_, n) return services[n] end }
local seed = 0
local rand = { new = function() seed += 1 local r = seed * 7.13 return { NextNumber = function(_, a, b) r = (r * 16807 + 11) % 2147483647 local u = (r % 10007) / 10007 a = a or 0 b = b or 1 return a + (b - a) * u end, NextInteger = function(_, a, b) r = (r * 16807 + 11) % 2147483647 return a + math.floor((r % 10007) / 10007 * (b - a + 0.999)) end } end }
local modules: { [string]: any } = {}
local function scriptAt(path)
	return setmetatable({ _path = path }, { __index = function(_, k)
		if k == "IsA" then return function(_, c) return c == "ModuleScript" end end
		if k == "Parent" then return scriptAt(string.match(path, "^(.*)/[^/]+$")) end
		if k == "WaitForChild" or k == "FindFirstChild" then return function(_, name) return scriptAt(path .. "/" .. name) end end
		return scriptAt(path .. "/" .. k)
	end })
end
function load(path)
	if modules[path] == nil then
		local env = { game = game_, workspace = ws, script = scriptAt(path), Random = rand, warn = warn, print = print, CFrame = roblox.CFrame, Vector3 = v3, Color3 = roblox.Color3, Vector2 = roblox.Vector2, Enum = roblox.Enum, NumberSequence = roblox.NumberSequence, ColorSequence = roblox.ColorSequence, NumberRange = roblox.NumberRange,
			Instance = { new = function(c, p) return inst(c, p) end }, task = { wait = function() end, spawn = function(f, ...) f(...) end, delay = function() end } }
		env.require = function(x) if type(x) == "table" and rawget(x, "_path") then return load(rawget(x, "_path")) end return x end
		modules[path] = luau.load(luau.compile(fs.readFile(ROOT .. path .. ".luau")), { environment = env, injectGlobals = true, debugName = path })()
	end
	return modules[path]
end
M.load = load
services.ReplicatedStorage.DBB = scriptAt("shared")

--------------------------------------------------------------- ghi ra JSON
local colors = if fs.isFile("/tmp/sp/colors.json") then serde.decode("json", fs.readFile("/tmp/sp/colors.json")) else {}
local maps = {}
local function dump(model, out)
	for _, part in model:GetDescendants() do
		local info = rawget(part, "_info")
		if info and part.Transparency < 0.98 then
			local bones = {}
			for _, b in part:GetDescendants() do if b.ClassName == "Bone" then bones[b.Name] = { b.Transform:GetComponents() } end end
			local key = info.look and info.look.key or ""
			local mk = info.mesh .. "|" .. key
			if key ~= "" and not maps[mk] then
				local m = {}
				for _, h in (colors[info.mesh] or {})[info.kind] or {} do m[h] = info.look.recolor(roblox.Color3.fromHex(h)):ToHex() end
				for _, h in (colors[info.mesh] or {})[info.kind == "mesh" and "outline" or "mesh"] or {} do m[h] = info.look.recolor(roblox.Color3.fromHex(h)):ToHex() end
				maps[mk] = m
			end
			local s = info.ratio
			out[#out + 1] = { mesh = info.mesh, kind = info.kind, key = key, cf = { (part.CFrame * part.PivotOffset):GetComponents() }, bones = bones, scale = s, color = part.Color:ToHex(), alpha = part.Transparency, neon = tostring(part.Material) == "Enum.Material.Neon" }
		end
	end
end

local ANIM = { Baby = "client/DragonAnimator", Youth = "client/YouthAnimator", Adult = "client/AdultAnimator" }
function M.scene(job)
	local parent = inst("Folder")
	local parts = {}
	if job.egg then
		local egg = load("client/Species/EggView").new(job.egg, job.rarity, parent, job.quality or "High")
		egg:SetPose(roblox.CFrame.new())
		for _, e in job.events or {} do
			for _ = 1, math.floor(e.wait * 60 + 0.5) do egg:Update(1 / 60) end
			if e.crack then egg:SetCrack(e.crack) end
			if e.wobble then egg:Wobble(e.wobble) end
			if e.glow then egg:Glow(roblox.Color3.fromHex(e.glow), e.amount or 1) end
			if e.open then egg:Open() end
		end
		dump(egg.model, parts)
	end
	if job.stage then
		local look = load("client/Species/SpeciesLook")
		local id = job.element .. (job.rarity or "Common")
		local dragon = load(ANIM[job.stage]).new(job.element, parent, job.quality or "High", look.of(id, job.stage))
		dragon.seed = 3
		if dragon.phase then dragon.phase = 0 end
		if dragon.blinkIn then dragon.blinkIn = 99 end
		local dress = look.dress(dragon, id, job.stage)
		local cf = roblox.CFrame.new(0, job.y or 0, 0)
		dragon:SetTarget(cf)
		dragon:SetState(job.state or "Idle")
		for i = 1, math.floor((job.time or 1.5) * 60) do
			if job.speed then
				cf = cf * roblox.CFrame.Angles(0, (job.turn or 0) / 60, 0) * roblox.CFrame.new(0, 0, -job.speed / 60)
				dragon:SetTarget(cf)
				if dragon.SetFlight then dragon:SetFlight(cf.LookVector * job.speed, job.turn or 0) end
			end
			dragon:Update(1 / 60)
			dress:Update(1 / 60)
		end
		dump(dragon.model, parts)
		if job.anchors then parts.anchors = {} for _, n in job.anchors do parts.anchors[n] = { dragon:GetAnchor(n):GetComponents() } end end
	end
	return parts
end

if process.args[1] then
	local out = {}
	for i, job in serde.decode("json", fs.readFile(process.args[1])) do out[i] = M.scene(job) end
	fs.writeFile(process.args[2], serde.encode("json", { scenes = out, maps = maps }))
end
return M
