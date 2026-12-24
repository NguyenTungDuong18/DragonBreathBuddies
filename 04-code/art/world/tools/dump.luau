-- Xuất cảnh thật (khối, mesh, Terrain) ra JSON cho Blender. Chạy: tools/lune run art/world/tools/dump.luau <thư mục>
local fs = require("@lune/fs")
local serde = require("@lune/serde")
local scene = require("./scene")()
local out = require("@lune/process").args[1] or "/tmp/w"
local W = scene.server.World
local yard = scene.require(W.YardBuilder).build()
local result = scene.require(W.WorldBuilder).build(yard)
local kit = scene.require(W.NestKit)
for i, owner in { { 1, "Minh", "Fire" }, { 2, "Lan", "Wind" }, { 3, "Hà", "Ice" }, { 4, "Bảo", "Storm" }, { 6, "Vy", "Fire" }, { 5, "Nam", "Wind" }, { 8, "An", "Ice" }, { 7, "Sơn", "Storm" } } do
	kit.setOwner(owner[1], owner[2], owner[3])
end
local C = scene.client.World
local scenery, ambience, dress = scene.require(C.Scenery), scene.require(C.Ambience), scene.require(C.NestDress)
local builder = scene.require(W.CrystalBuilder)
local crystals = {}
for i, spot in result.crystals do
	builder.build("c" .. i, spot.position, yard, spot.zone)
end
for _, side in { -1, 1 } do
	for i = 0, 2 do
		local a = i / 3 * math.pi * 2
		builder.build("y" .. side .. i, scene.require(scene.shared.MeshLoader) and require("@lune/roblox").Vector3.new(side * 21 + math.sin(a) * 7, 0.1, -8 + math.cos(a) * 7), yard, 1)
	end
end
scenery.build("High")
ambience.build("High")
dress.buildEggs("High")
local V = require("@lune/roblox").Vector3
for _ = 1, 40 do
	scenery.step(V.new(0, 20, 0)) -- hiện hết những gì gần sân
end
ambience.step(3.3, V.new(-140, 20, -160), 0)
ambience.step(3.3, V.new(0, 20, -400), 1)
dress.step(1, 1, V.zero)
local parts, meshes, texts = {}, {}, {}
local function r(x)
	return math.floor(x * 1000 + 0.5) / 1000
end
local function visit(item, group)
	if item:IsA("BasePart") then
		local cf = {}
		for i, v in { item.CFrame:GetComponents() } do
			cf[i] = r(v)
		end
		local color = item.Color
		local entry = { n = item.Name, g = group, c = cf, s = { r(item.Size.X), r(item.Size.Y), r(item.Size.Z) }, k = { r(color.R), r(color.G), r(color.B) }, t = r(item.Transparency), m = item.Material.Name }
		local mesh = item:GetAttribute("Mesh")
		if mesh then
			entry.mesh, entry.part = mesh, item:GetAttribute("Part")
			table.insert(meshes, entry)
		else
			local special = item:FindFirstChildOfClass("SpecialMesh")
			entry.f = if special then "Sphere" elseif item.ClassName == "Part" then item.Shape.Name else item.ClassName
			table.insert(parts, entry)
		end
	end
	if item.ClassName == "SurfaceGui" then
		local on, label = item.Parent, item.Noi
		local axis = { Front = { 0, 0, -1 }, Back = { 0, 0, 1 }, Left = { -1, 0, 0 }, Right = { 1, 0, 0 } }
		local f = axis[item.Face.Name]
		local normal = V.new(f[1], f[2], f[3])
		local p = on.CFrame * require("@lune/roblox").CFrame.lookAt(normal * on.Size * 0.5 + normal * 0.06, normal * 50)
		local cf = {}
		for i, v in { p:GetComponents() } do
			cf[i] = r(v)
		end
		local c = label.TextColor3
		table.insert(texts, { c = cf, w = if f[1] == 0 then on.Size.X else on.Size.Z, h = on.Size.Y, text = label.Text, k = { r(c.R), r(c.G), r(c.B) } })
	end
	for _, child in item:GetChildren() do
		visit(child, if item:IsA("Folder") or item:IsA("Model") then item.Name else group)
	end
end
-- mọi vật cảnh, kể cả vật đang ẩn vì xa: đưa hết vào cây
for _, item in scene.Workspace:GetChildren() do
	visit(item, item.Name)
end
local seen = {}
for _, prop in scenery.all() do
	if not prop.shown then
		visit(prop.part, "Canh")
	end
end
local letters = { Limestone = "L", LeafyGrass = "G", Sand = "S", Slate = "D", Ground = "M" }
local tiles = {}
for i, v in scene.voxels do
	local rows = {}
	for _, mx in v.materials do
		for _, my in mx do
			local line = {}
			for k, material in my do
				line[k] = letters[material.Name] or "."
			end
			table.insert(rows, table.concat(line))
		end
	end
	local occ = {}
	for _, ox in v.occupancy do
		for _, oy in ox do
			local line = {}
			for k, o in oy do
				line[k] = string.char(48 + math.floor(o * 40 + 0.5))
			end
			table.insert(occ, table.concat(line))
		end
	end
	tiles[i] = { low = { v.center.X - v.size.X / 2, v.center.Y - v.size.Y / 2, v.center.Z - v.size.Z / 2 }, n = { #v.materials, #v.materials[1], #v.materials[1][1] }, mat = table.concat(rows), occ = table.concat(occ) }
end
fs.writeFile(out .. "/scene.json", serde.encode("json", { parts = parts, meshes = meshes, texts = texts, tiles = tiles }))
print("khối", #parts, "mesh", #meshes, "ô Terrain", #tiles)
