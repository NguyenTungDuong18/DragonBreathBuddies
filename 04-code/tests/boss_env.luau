-- Nạp BossAnimator, BossProps THẬT ngoài Roblox (dùng chung cho tests/bossview.luau và art/boss/dump_pose.luau)
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local serde = require("@lune/serde")
local roblox = require("@lune/roblox")
local fake = require("../art/vfx/fakeblox")
local SRC = process.cwd .. (if process.cwd:sub(-1) == "/" or process.cwd:sub(-1) == "\\" then "" else "/") .. "src/"
local E = { fake = fake, roblox = roblox, data = {}, live = 0, players = {} }

for _, name in { "BossMocTinhHigh", "BossMocTinhLow", "BossMocTinhPotato", "BossRoot", "BossRootLight", "BossStump", "BossStumpLight", "BossThorn" } do
	E.data[name] = luau.load(luau.compile(fs.readFile(SRC .. "shared/MeshData/" .. name .. ".luau")), { debugName = name })()
end
local ALPHABET, DIGIT = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/", {}
for i = 1, 64 do
	DIGIT[ALPHABET:byte(i)] = i - 1
end
local encoding = {} -- đủ cho BossMesh: base64 thật, zstd thật
function encoding:Base64Decode(data)
	local n = buffer.len(data) // 4 * 3
	local out = buffer.create(n + 1)
	for i = 0, n // 3 - 1 do
		local v = 0
		for k = 0, 3 do v = v * 64 + (DIGIT[buffer.readu8(data, i * 4 + k)] or 0) end
		for k = 0, 2 do buffer.writeu8(out, i * 3 + k, bit32.band(bit32.rshift(v, 16 - 8 * k), 255)) end
	end
	local pad = if buffer.readu8(data, n // 3 * 4 - 2) == 61 then 2 elseif buffer.readu8(data, n // 3 * 4 - 1) == 61 then 1 else 0
	local cut = buffer.create(n - pad)
	buffer.copy(cut, 0, out, 0, n - pad)
	return cut
end
function encoding:Base64Encode(data) return data end -- bài kiểm đọc thẳng buffer
function encoding:DecompressBuffer(data) return buffer.fromstring(serde.decompress("zstd", buffer.tostring(data))) end
local function node(name, value) -- chỗ đứng của ModuleScript
	local item = fake.new("ModuleScript")
	item.Name = name
	rawset(item, "value", value)
	return item
end
local shared, meshData, replicated = fake.new("Folder"), fake.new("Folder"), fake.new("Folder")
shared.Name, meshData.Name = "DBB", "MeshData"
shared.Parent, meshData.Parent = replicated, shared
for name, data in E.data do
	node(name, data).Parent = meshData
end
node("MeshLoader", { create = function(data, layer)
	local part = fake.new("MeshPart")
	part.PivotOffset = roblox.CFrame.new()
	part.Name = layer
	part.packed = data.mesh
	E.meshes = E.meshes or {}
	E.meshes[data.mesh] = data.bones or {}
	local made = {}
	for i, info in data.bones or {} do
		local bone = fake.new("Bone")
		bone.Name = info.name
		bone.Parent = if info.parent > 0 then made[info.parent] else part
		made[i] = bone
	end
	return part
end }).Parent = shared
local workspace = { CurrentCamera = fake.camera, BulkMoveTo = function(_, parts, frames)
	E.moved = (E.moved or 0) + #parts
	for i, part in parts do
		part.CFrame = frames[i]
	end
end }
local mobs = fake.new("Folder")
mobs.Parent = fake.new("Folder")
local env = {
	game = { GetService = function(_, name) return if name == "Workspace" then workspace elseif name == "Players" then E.players elseif name == "EncodingService" then encoding else replicated end },
	workspace = workspace, Instance = { new = fake.new }, warn = warn, print = print, task = { spawn = function(f, ...) f(...) end },
	require = function(item) return rawget(item, "value") end,
}
for name, value in roblox do
	env[name] = env[name] or value
end
env.Enum = setmetatable({ CompressionAlgorithm = { Zstd = 1 } }, { __index = roblox.Enum })
local function load(name)
	local scriptEnv = table.clone(env)
	scriptEnv.script = { Parent = mobs }
	local result = luau.load(luau.compile(fs.readFile(SRC .. "client/Mobs/" .. name .. ".luau"), { optimizationLevel = 2, debugLevel = 1 }), { environment = scriptEnv, injectGlobals = true, debugName = name, codegenEnabled = true })()
	node(name, result).Parent = mobs
	return result
end
load("Veil")
load("BossMesh")
E.Boss = load("BossAnimator")
E.Props = load("BossProps")
E.stage = fake.new("Folder")
return E
