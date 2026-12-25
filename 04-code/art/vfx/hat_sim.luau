-- Chạy hiệu ứng THẬT trong Roblox giả rồi mô phỏng hạt, dải sáng để art/vfx/hat_ve.py vẽ ra ảnh (không cần Studio).
--   tools/lune run art/vfx/hat_sim.luau <kịch bản> <ra.json> <t1,t2,...> [khóa=giá trị...]
-- Mô phỏng theo tài liệu ParticleEmitter: Drag giảm nửa vận tốc mỗi 1/Drag giây, Size/Transparency/Color nội suy theo tuổi,
-- vòi phát tại chỗ đứng CUỐI khung (nếu hai lần Emit cùng vòi trong một khung thì cả hai ra ở chỗ sau cùng).
local fs = require("@lune/fs")
local process = require("@lune/process")
local serde = require("@lune/serde")
local fake = require("./fakeblox")
local CFrame, Vector3 = fake.roblox.CFrame, fake.roblox.Vector3
local H = 1 / 60
local name, out = process.args[1], process.args[2]
local times, o = {}, {}
local lead = if name == "breath" then 0 else 0.7 -- cảnh khác chờ mesh dựng 0,7 giây rồi mới tung
for v in process.args[3]:gmatch("[^,]+") do table.insert(times, tonumber(v) + lead) end
for i = 4, #process.args do
	local k, v = process.args[i]:match("([^=]+)=(.*)")
	o[k] = tonumber(v) or v
end

local rand = math.random
math.randomseed(o.seed or 4)
local live, waiting = {}, {}
local function range(r) return r.Min + (r.Max - r.Min) * rand() end
local function pick(seq) -- mỗi hạt chốt một lần biên ngẫu nhiên của từng mốc
	local list = {}
	for i, k in seq.Keypoints do list[i] = { k.Time, k.Value + (rand() * 2 - 1) * (k.Envelope or 0) } end
	return list
end
local function sample(list, u)
	for i = 2, #list do
		if u <= list[i][1] then
			local a, b = list[i - 1], list[i]
			return a[2] + (b[2] - a[2]) * (u - a[1]) / math.max(1e-6, b[1] - a[1])
		end
	end
	return list[#list][2]
end
fake.onEmit = function(e, n) table.insert(waiting, { e, n, e.Speed, e.SpreadAngle }) end
local peak, busy = 0, {}
local function settle()
	for _, item in waiting do
		local e, n = item[1], item[2]
		local at = e.Parent.WorldCFrame or e.Parent.CFrame or CFrame.new(e.Parent.WorldPosition or Vector3.zero)
		for _ = 1, n do
			local spread = item[4]
			local a, b = math.rad((rand() * 2 - 1) * spread.X), math.rad((rand() * 2 - 1) * spread.Y)
			local v = (at * CFrame.Angles(a, b, 0)).LookVector
			if e.EmissionDirection and e.EmissionDirection.Name == "Top" then v = (at * CFrame.Angles(a, 0, b)).UpVector end
			table.insert(live, { e = e, p = at.Position, v = v * range(item[3]), life = range(e.Lifetime), age = rand() * H, size = pick(e.Size), clear = pick(e.Transparency),
				rot = range(e.Rotation or { Min = 0, Max = 0 }), turn = range(e.RotSpeed or { Min = 0, Max = 0 }), frame = rand(0, 15) })
		end
	end
	table.clear(waiting)
	for i = #live, 1, -1 do
		local p = live[i]
		p.age += H
		if p.age >= p.life then
			live[i] = live[#live]
			live[#live] = nil
		else
			p.v = (p.v + (p.e.Acceleration or Vector3.zero) * H) * 0.5 ^ ((p.e.Drag or 0) * H)
			p.p += p.v * H
			p.rot += p.turn * H
		end
	end
	peak = math.max(peak, #live)
end
local function tex(id) return tostring(id):match("([%w_]+)%.%w+$") or tostring(id) end
local function rgb(seq, u)
	local keys = seq.Keypoints
	for i = 2, #keys do
		if u <= keys[i].Time then
			local c = keys[i - 1].Value:Lerp(keys[i].Value, (u - keys[i - 1].Time) / math.max(1e-6, keys[i].Time - keys[i - 1].Time))
			return { c.R, c.G, c.B }
		end
	end
	local c = keys[#keys].Value
	return { c.R, c.G, c.B }
end
local function vec(v) return { v.X, v.Y, v.Z } end
local actors = {} -- rồng thật (realdragon) để vẽ cùng
local function shot()
	local sprites, beams, meshes, lamps = {}, {}, {}, {}
	for _, p in live do
		local e, u = p.e, p.age / p.life
		local grid = if e.FlipbookLayout then (if e.FlipbookLayout.Name == "Grid2x2" then 2 else 4) else 0
		local cells = grid * grid
		local f = 0
		if grid > 0 then
			local mode = e.FlipbookMode.Name
			if mode == "OneShot" then f = u * (cells - 1) elseif mode == "Random" then f = (p.frame * 7 + math.floor(p.age * e.FlipbookFramerate.Max) * 5) % cells else f = (p.frame + p.age * e.FlipbookFramerate.Max) % cells end
		end
		table.insert(sprites, { tex = tex(e.Texture), grid = grid, f = f, p = vec(p.p), v = vec(p.v), s = math.max(0, sample(p.size, u)), rot = p.rot, c = rgb(e.Color, u), a = 1 - math.clamp(sample(p.clear, u), 0, 1),
			le = e.LightEmission or 0, li = e.LightInfluence or 0, b = e.Brightness or 1, o = if e.Orientation then e.Orientation.Name else "FacingCamera", sq = if e.Squash then sample(pick(e.Squash), u) else 0, z = e.ZOffset or 0 })
	end
	local function walk(node)
		for _, item in node:GetChildren() do
			if item.ClassName == "Beam" and item.Enabled and item.Attachment0 then
				local a, b = item.Attachment0.WorldCFrame, item.Attachment1.WorldCFrame
				if a and b and math.max(item.Width0, item.Width1) > 0.01 then
					local c0, c1 = item.CurveSize0 or 0, item.CurveSize1 or 0
					local p0, p3 = a.Position, b.Position
					local p1, p2 = p0 + a.RightVector * c0, p3 - b.RightVector * c1
					local pts, n = {}, item.Segments or 10
					for i = 0, n do
						local t = i / n
						pts[i + 1] = vec(p0 * (1 - t) ^ 3 + p1 * (3 * t * (1 - t) ^ 2) + p2 * (3 * t * t * (1 - t)) + p3 * t ^ 3)
					end
					local keys = {}
					for i, k in item.Transparency.Keypoints do keys[i] = { k.Time, k.Value } end
					table.insert(beams, { tex = tex(item.Texture or ""), pts = pts, w0 = item.Width0, w1 = item.Width1, clear = keys, c = rgb(item.Color, 0), le = item.LightEmission, b = item.Brightness or 1, face = item.FaceCamera, side = vec(a.UpVector),
						off = rawget(item, "offset") or 0, rep = if item.TextureMode and item.TextureMode.Name == "Wrap" then (a.Position - b.Position).Magnitude / item.TextureLength else item.TextureLength or 1, z = item.ZOffset or 0 })
				end
			elseif item.ClassName == "PointLight" and item.Enabled then
				table.insert(lamps, { p = vec(item.Parent.WorldPosition or item.Parent.CFrame.Position), b = item.Brightness, r = item.Range, c = { item.Color.R, item.Color.G, item.Color.B } })
			end
			walk(item)
		end
	end
	walk(fake.workspace)
	local META = fake.load("Common").META
	for _, part in fake.visible() do
		local info = META[part.Name]
		local item = { name = part.Name, cf = { part.CFrame:GetComponents() }, k = { part.Size.X / info.size[1], part.Size.Y / info.size[2], part.Size.Z / info.size[3] }, center = info.center, c = { part.Color.R, part.Color.G, part.Color.B }, tr = part.Transparency, neon = part.Material.Name == "Neon" }
		local root = part:FindFirstChild("root")
		if root then
			item.bones, item.rest = {}, info.rest
			for _, bone in root._children do
				item.bones[tonumber(bone.Name:sub(2))] = { bone.Transform:GetComponents() }
			end
		end
		table.insert(meshes, item)
	end
	local list = {}
	for _, d in actors do table.insert(list, { mesh = d.mesh, bones = d.dragon:skin() }) end
	return { sprites = sprites, beams = beams, meshes = meshes, lamps = lamps, dragons = list }
end

local scenes = require("./hat_canh")
local step = scenes[name](fake, o, actors)
local frames, k, t = {}, 1, 0
while k <= #times do
	t += H
	if step then step(t, H) end
	fake.frame(H)
	settle()
	if t >= times[k] - 1e-6 then
		frames[k] = shot()
		k += 1
	end
end
fs.writeFile(out, serde.encode("json", { times = (function() local list = {} for i, v in times do list[i] = v - lead end return list end)(), frames = frames, scene = scenes.view and scenes.view[name] or nil }))
for _, w in fake.warnings do print("CẢNH BÁO " .. w) end
print(`{name}: đỉnh {peak} hạt, {fake.emitted} hạt đã bắn`)
