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
	shown: boolean,
	size: Vector3,
	phase: number,
}

local NEON = Color3.new(0.62, 0.62, 0.62) -- Neon nhân sáng màu đỉnh nên phải hãm lại
local PER_FRAME = 70
local folder: Folder? = nil
local props: { Prop } = {}
local moving: { Prop } = {}
local originals: { [string]: MeshPart | false } = {}
local cursor = 0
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
		shown = false,
		size = part.Size,
		phase = (item.cf.X * 0.37 + item.cf.Z * 0.61) % (math.pi * 2),
	}
	table.insert(props, prop)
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

function Scenery.step(eye: Vector3)
	local total = #props
	if total == 0 then
		return
	end
	local k = if quality == "Light" then 0.6 elseif quality == "Medium" then 0.8 else 1
	for _ = 1, math.min(PER_FRAME, total) do
		cursor = cursor % total + 1
		local prop = props[cursor]
		if prop.range ~= math.huge then
			local reach = prop.range * k
			local distance = (prop.cf.Position - eye).Magnitude
			-- Biên trễ 12 stud để không nhấp nháy ở mép tầm nhìn
			show(prop, distance < (if prop.shown then reach + 12 else reach))
		end
	end
end

return Scenery
