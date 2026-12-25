-- Nạp BossAnimator, BossProps THẬT ngoài Roblox (dùng chung cho tests/bossview.luau và art/boss/dump_pose.luau)
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local fake = require("../art/vfx/fakeblox")
local SRC = process.cwd .. (if process.cwd:sub(-1) == "/" or process.cwd:sub(-1) == "\\" then "" else "/") .. "src/"
local E = { fake = fake, roblox = roblox, data = {}, live = 0, players = {} }

for _, name in { "BossMocTinhHigh", "BossMocTinhMedium", "BossMocTinhLight", "BossMocTinhPotato", "BossRoot", "BossRootLight", "BossStump", "BossStumpLight", "BossThorn" } do
	E.data[name] = luau.load(luau.compile(fs.readFile(SRC .. "shared/MeshData/" .. name .. ".luau")), { debugName = name })()
end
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
	game = { GetService = function(_, name) return if name == "Workspace" then workspace elseif name == "Players" then E.players else replicated end },
	workspace = workspace, Instance = { new = fake.new }, warn = warn, print = print, task = { spawn = function(f) f() end },
	require = function(item) return rawget(item, "value") end,
}
for name, value in roblox do
	env[name] = env[name] or value
end
local function load(name)
	local scriptEnv = table.clone(env)
	scriptEnv.script = { Parent = mobs }
	local result = luau.load(luau.compile(fs.readFile(SRC .. "client/Mobs/" .. name .. ".luau"), { optimizationLevel = 2, debugLevel = 1 }), { environment = scriptEnv, injectGlobals = true, debugName = name, codegenEnabled = true })()
	node(name, result).Parent = mobs
	return result
end
load("Veil")
E.Boss = load("BossAnimator")
E.Props = load("BossProps")
E.stage = fake.new("Folder")
return E
