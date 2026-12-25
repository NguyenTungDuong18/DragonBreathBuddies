-- Đếm vật và tam giác rừng tre hiện ở từng chỗ, từng mức đồ họa, chạy BambooDress thật. Chạy: tools/lune run art/bamboo/dem
local fs = require("@lune/fs")
local now = 0
local scene = require("../world/tools/scene")({ env = { os = { clock = function() return now end }, TweenInfo = { new = function() end } }, services = { TweenService = { Create = function() return { Play = function() end } end } }, modules = { Remotes = { get = function() return { OnClientEvent = { Connect = function() end } } end } } })
local V = require("@lune/roblox").Vector3
local D = scene.require(scene.client.World.BambooDress)
D.build("High")
local tris = {}
local function count(name)
	if not tris[name] then tris[name] = tonumber(fs.readFile("src/shared/MeshData/" .. name .. ".luau"):match("triangles=(%d+)")) end
	return tris[name]
end
for _, q in { { "High", 1, true }, { "Medium", 0.8, true }, { "Light", 0.6, false }, { "Potato", 0.32, false } } do
	D.setQuality({ decor = q[3], view = q[2], level = q[1] })
	for _, p in { { "cổng Bìa Rừng", 566, 776 }, { "giữa Bìa Rừng", 640, 835 }, { "cổng Suối", 768, 862 }, { "cầu suối", 830, 880 }, { "cổng Rừng Sâu", 780, 1032 }, { "Rừng Sâu", 762, 1208 }, { "cửa sân boss", 582, 1200 } } do
		for _ = 1, 250 do D.step(0.3, V.new(p[2], 20, p[3])) end
		local n, t, all, cast, blocks = 0, 0, 0, 0, 0
		for _, item in scene.Workspace.DBBBamboo:GetDescendants() do
			all += 1
			blocks += if item:IsA("BasePart") then 1 else 0
			if item:IsA("MeshPart") then
				n += 1
				t += count(item:GetAttribute("Mesh"))
				cast += if item.CastShadow then 1 else 0
			end
		end
		print(string.format("%-7s %-18s %5d khối, %5d mesh %6d vật %7.0f nghìn tam giác, %d đổ bóng", q[1], p[1], blocks, n, all, t / 1000, cast))
	end
end
