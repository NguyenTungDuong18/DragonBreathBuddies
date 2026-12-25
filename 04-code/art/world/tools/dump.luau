-- Xuất cảnh thật (khối, mesh, Terrain) ra JSON cho Blender. Chạy: tools/lune run art/world/tools/dump.luau <thư mục>
local fs = require("@lune/fs")
local serde = require("@lune/serde")
local scene = require("./scene")()
local out = require("@lune/process").args[1] or "/tmp/w"
local W = scene.server.World
local yard = scene.require(W.YardBuilder).build()
scene.require(W.WorldBuilder).build(yard)
local kit = scene.require(W.NestKit)
for i, owner in { { 1, "Minh", "Fire" }, { 2, "Lan", "Wind" }, { 3, "Hà", "Ice" }, { 4, "Bảo", "Storm" }, { 6, "Vy", "Fire" }, { 5, "Nam", "Wind" }, { 8, "An", "Ice" }, { 7, "Sơn", "Storm" } } do
	kit.setOwner(owner[1], owner[2], owner[3])
end
local C = scene.client.World
local scenery, ambience, dress = scene.require(C.Scenery), scene.require(C.Ambience), scene.require(C.NestDress)
scenery.build("High")
ambience.build("High")
dress.build()
local V = require("@lune/roblox").Vector3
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
	if item.Name ~= "DBBScenery" then
		visit(item, item.Name)
	end
end
for _, prop in scenery.all() do
	local item = prop.item
	if prop.range > 0 then
		local cf = {}
		for i, v in { item.cf:GetComponents() } do
			cf[i] = r(v)
		end
		local k = item.tint
		table.insert(meshes, { mesh = item.mesh, part = "mesh", n = item.mesh, c = cf, s = { r(item.scale.X), r(item.scale.Y), r(item.scale.Z) }, k = if k then { r(k.R), r(k.G), r(k.B) } else { 1, 1, 1 }, t = item.glow or item.fade or 0, m = if item.glow then "Neon" else "", far = math.min(prop.range, 1e5), near = prop.minRange })
	end
end
local letters = { Limestone = "L", LeafyGrass = "G", Sand = "S", Slate = "D", Ground = "M", Sandstone = "E", Mud = "U", Rock = "R", Cobblestone = "C", Grass = "Y", Glacier = "W" } -- màu ở render_world.py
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
