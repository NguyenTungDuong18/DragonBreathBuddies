--!strict
-- Scenery: dựng mesh cảnh vật ở nền (mỗi loại một bản gốc rồi nhân bản), ẩn hiện theo khoảng cách.
-- Mỗi khung hình chỉ xét một phần danh sách nên rẻ dù có hàng trăm vật.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local MeshLoader = require(ReplicatedStorage.DBB.MeshLoader)
local SceneList = require(script.Parent.SceneList)

local Scenery = {}

export type Prop = {
	item: SceneList.Item,
	part: MeshPart,
	rim: MeshPart?,
	cf: CFrame,
	range: number,
	minRange: number,
	shown: boolean,
	size: Vector3,
	phase: number,
}

local NEON = Color3.new(0.62, 0.62, 0.62) -- Neon nhân sáng màu đỉnh nên phải hãm lại
local PER_FRAME = 70
local CELL = 128 -- lưới chia vật theo ô: chỉ xét vật ở ô gần, không duyệt cả nghìn vật mỗi khung hình
local SLACK = 2 * CELL
local folder: Folder? = nil
local props: { Prop } = {}
local moving: { Prop } = {}
local originals: { [string]: MeshPart | false } = {}
local cursor = 0
local cells: { [number]: { Prop } } = {}
local active: { Prop } = {} -- vật gần đủ để có thể hiện, đã lọc theo ô
local maxRange = 0
local lastCx, lastCz, lastK = 1e9, 1e9, 0
local quality = "High"
Scenery.moving = moving
Scenery.ready = false

-- Bản gốc của một mesh; nil nếu thiếu dữ liệu hoặc máy hết hạn mức
function Scenery.original(name: string, part: string?): MeshPart?
	local key = name .. (part or "")
	if originals[key] == nil then
		originals[key] = false
		local module = ReplicatedStorage.DBB.MeshData:FindFirstChild(name)
		if module then
			local ok, made = pcall(function()
				return MeshLoader.create((require :: any)(module), part)
			end)
			if ok then
				originals[key] = made
			else
				warn("[DBB] Không dựng được cảnh " .. key .. ": " .. tostring(made))
			end
		end
	end
	return originals[key] or nil
end

local function stamp(original: MeshPart, scale: Vector3): MeshPart
	local copy = original:Clone()
	if scale ~= Vector3.one then
		local center = original:GetAttribute("Center")
		copy.Size = original.Size * scale
		if typeof(center) == "Vector3" then
			copy.PivotOffset = CFrame.new(-center * scale)
		end
	end
	return copy
end

function Scenery.place(item: SceneList.Item): Prop?
	local original = Scenery.original(item.mesh)
	if not original then
		return nil
	end
	local part = stamp(original, item.scale)
	part.Name = item.mesh
	part.CastShadow = item.shadow == true
	if item.glow then
		part.Material = Enum.Material.Neon
		part.Transparency = item.glow
		local tint = item.tint or Color3.new(1, 1, 1)
		part.Color = Color3.new(tint.R * NEON.R, tint.G * NEON.G, tint.B * NEON.B)
	elseif item.tint then
		part.Color = item.tint
	end
	if item.fade then
		part.Transparency = item.fade
	end
	part:PivotTo(item.cf)
	local rim: MeshPart? = nil
	if item.outline and quality ~= "Light" then
		local hull = Scenery.original(item.mesh, "outline")
		if hull then
			local edge = stamp(hull, item.scale)
			edge.Name = item.mesh .. "_vien"
			edge.CastShadow = false
			edge:PivotTo(item.cf)
			rim = edge
		end
	end
	local prop: Prop = {
		item = item,
		part = part,
		rim = rim,
		cf = item.cf,
		range = item.range,
		minRange = item.minRange or 0,
		shown = false,
		size = part.Size,
		phase = (item.cf.X * 0.37 + item.cf.Z * 0.61) % (math.pi * 2),
	}
	table.insert(props, prop)
	if prop.range ~= math.huge then
		if quality == "Medium" and item.light == false then
			prop.range = item.range * 0.5 -- mức Vừa: chi tiết nhỏ chỉ hiện khi tới gần
		end
		local pos = item.cf.Position
		local key = math.floor(pos.X / CELL) * 4096 + math.floor(pos.Z / CELL)
		local list = cells[key]
		if not list then
			list = {}
			cells[key] = list
		end
		table.insert(list, prop)
		maxRange = math.max(maxRange, prop.range)
		lastCx = 1e9 -- vật mới: lọc lại ở khung hình sau
	end
	if item.motion then
		table.insert(moving, prop)
	end
	return prop
end

local function show(prop: Prop, on: boolean)
	if prop.shown ~= on then
		prop.shown = on
		local parent = if on then folder else nil
		prop.part.Parent = parent
		if prop.rim then
			prop.rim.Parent = parent
		end
	end
end

-- Gọi trong task.spawn: có chờ giữa các mesh
function Scenery.build(level: string)
	quality = level
	local home = Instance.new("Folder")
	home.Name = "DBBScenery"
	home.Parent = Workspace
	folder = home
	local count = 0
	for _, item in SceneList.build() do
		if level == "Light" and item.light == false then
			continue
		end
		local prop = Scenery.place(item)
		if prop then
			-- Vật luôn hiện thì hiện ngay; vật có tầm nhìn chờ step xét
			if prop.range == math.huge then
				show(prop, true)
			end
			count += 1
			if count % 25 == 0 then
				task.wait()
			end
		end
	end
	Scenery.ready = true
end

-- Mọi vật đã đặt (công cụ xuất ảnh và bài kiểm tra dùng)
function Scenery.all(): { Prop }
	return props
end

function Scenery.setQuality(level: string)
	quality = level
end

-- Lọc lại danh sách vật đang xét khi mắt sang ô khác (hoặc đổi mức chất lượng). Vật rời danh sách thì ẩn ngay.
local function refresh(eye: Vector3, k: number)
	local ex, ez = math.floor(eye.X / CELL), math.floor(eye.Z / CELL)
	local reach = math.ceil((maxRange * k + SLACK) / CELL)
	local fresh: { Prop } = {}
	local freshSet: { [Prop]: boolean } = {}
	for cx = ex - reach, ex + reach do
		for cz = ez - reach, ez + reach do
			local list = cells[cx * 4096 + cz]
			if list then
				for _, prop in list do
					local p = prop.cf.Position
					local dx, dz = p.X - eye.X, p.Z - eye.Z
					local limit = prop.range * k + SLACK
					if dx * dx + dz * dz < limit * limit then
						table.insert(fresh, prop)
						freshSet[prop] = true
					end
				end
			end
		end
	end
	for _, prop in active do
		if not freshSet[prop] then
			show(prop, false)
		end
	end
	active = fresh
	cursor = 0
	lastCx, lastCz, lastK = ex, ez, k
end

function Scenery.activeCount(): number
	return #active
end

function Scenery.step(eye: Vector3)
	local k = if quality == "Light" then 0.6 elseif quality == "Medium" then 0.8 else 1
	if math.floor(eye.X / CELL) ~= lastCx or math.floor(eye.Z / CELL) ~= lastCz or k ~= lastK then
		refresh(eye, k)
	end
	local total = #active
	for _ = 1, math.min(PER_FRAME, total) do
		cursor = cursor % total + 1
		local prop = active[cursor]
		local reach, floor = prop.range * k, prop.minRange * k
		local distance = (prop.cf.Position - eye).Magnitude
		-- Biên trễ 12 stud để không nhấp nháy ở mép tầm nhìn
		local pad = if prop.shown then 12 else 0
		show(prop, distance < reach + pad and distance >= floor - pad)
	end
end

return Scenery
