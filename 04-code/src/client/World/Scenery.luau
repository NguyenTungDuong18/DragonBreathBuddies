--!strict
-- Scenery: dựng mesh cảnh vật theo nhu cầu: mỗi loại một bản gốc, rồi nhân bản đúng lúc vật vào tầm nhìn và bỏ đi khi ra xa.
-- Danh sách vật xét theo ô lưới và theo khoảng cách (gần trước); mỗi khung hình chỉ xét một phần và dựng trong hạn mức thời gian,
-- nên bay vào vùng mới không giật. Tầm nhìn, trang trí, viền do Quality/Applier đặt qua Scenery.configure.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local MeshLoader = require(ReplicatedStorage.DBB.MeshLoader)
local Spec = require(script.Parent.Parent.Quality.Spec)
local SceneList = require(script.Parent.SceneList)

local Scenery = {}

export type Prop = {
	item: SceneList.Item,
	part: MeshPart?, -- chỉ có khi vật đang trong danh sách xét
	rim: MeshPart?,
	cf: CFrame,
	range: number,
	minRange: number,
	shown: boolean,
	size: Vector3?,
	phase: number,
	small: boolean, -- chi tiết nhỏ (light = false): trang trí, bỏ khi tắt decor
	d: number, -- khoảng cách lúc lọc, để xếp gần trước
}

local NEON = Color3.new(0.62, 0.62, 0.62) -- Neon nhân sáng màu đỉnh nên phải hãm lại
local PER_FRAME = 70
local BUDGET = 0.003 -- giây dựng tối đa mỗi khung hình
local CELL = 128 -- lưới chia vật theo ô: chỉ xét vật ở ô gần, không duyệt cả nghìn vật mỗi khung hình
local SLACK = 2 * CELL
local folder: Folder? = nil
local props: { Prop } = {}
local moving: { Prop } = {}
local originals: { [string]: MeshPart | false } = {} -- false: đang dựng hoặc không có dữ liệu
local creating: { [string]: boolean } = {}
local pinned: { [string]: boolean } = {} -- bản gốc có module khác giữ, không được giải phóng
local cursor = 0
local cells: { [number]: { Prop } } = {}
local forever: { Prop } = {}
local active: { Prop } = {} -- vật gần đủ để có thể hiện, đã lọc theo ô, gần trước
local maxRange = 0
local lastCx, lastCz, version, seen = 1e9, 1e9, 0, -1
local cfg = { k = 1, small = 1, decor = true, outlines = true }
local needs: { { key: string, name: string, part: string? } } = {}
local workerRunning = false
Scenery.moving = moving
Scenery.ready = false

local function create(name: string, part: string?): MeshPart?
	local key = name .. (part or "")
	if originals[key] == nil then
		originals[key] = false
		creating[key] = true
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
		creating[key] = nil
	else
		while creating[key] do
			task.wait() -- chỗ khác đang dựng đúng bản này
		end
	end
	return originals[key] or nil
end

-- Bản gốc của một mesh cho module khác dùng (chim, thác, cờ...); nil nếu thiếu dữ liệu hoặc máy hết hạn mức. Có thể yield.
function Scenery.original(name: string, part: string?): MeshPart?
	pinned[name .. (part or "")] = true
	return create(name, part)
end

-- Module khác trả bản gốc khi không dùng nữa
function Scenery.release(name: string, part: string?)
	pinned[name .. (part or "")] = nil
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

local function allowed(prop: Prop): boolean
	return cfg.decor or not prop.small
end

-- Tầm hiện và tầm ẩn gần của một vật theo cài đặt. Bản Far (minRange) nhẹ nên giữ tầm xa hơn.
local function reach(prop: Prop): (number, number)
	if prop.range == math.huge then
		return math.huge, 0
	end
	if prop.minRange > 0 then
		return prop.range * math.max(cfg.k, 0.7), prop.minRange * cfg.k
	end
	return prop.range * cfg.k * (if prop.small then cfg.small else 1), 0
end

-- Lấy bản gốc đã dựng; chưa có thì nhờ dựng ở luồng riêng (step không được yield)
local function peek(name: string, part: string?): MeshPart?
	local key = name .. (part or "")
	if originals[key] == nil then
		task.spawn(create, name, part)
	end
	return originals[key] or nil
end

local function makeRim(prop: Prop)
	local item = prop.item
	local hull = peek(item.mesh, "outline")
	if hull and prop.part then
		local edge = stamp(hull, item.scale)
		edge.Name = item.mesh .. "_vien"
		edge.CastShadow = false
		edge:PivotTo(item.cf)
		edge.Parent = if prop.shown then folder else nil
		prop.rim = edge
	end
end

local function build(prop: Prop): boolean
	local item = prop.item
	local original = peek(item.mesh)
	if not original then
		return false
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
	prop.part = part
	prop.size = part.Size
	return true
end

local function free(prop: Prop)
	prop.shown = false
	if prop.part then
		prop.part:Destroy()
		prop.part = nil
	end
	if prop.rim then
		prop.rim:Destroy()
		prop.rim = nil
	end
end

local function show(prop: Prop, on: boolean)
	local part = prop.part
	if part and prop.shown ~= on then
		prop.shown = on
		local parent = if on then folder else nil
		part.Parent = parent
		if prop.rim then
			prop.rim.Parent = parent
		end
	end
end

function Scenery.place(item: SceneList.Item): Prop
	local prop: Prop = {
		item = item,
		cf = item.cf,
		range = item.range,
		minRange = item.minRange or 0,
		shown = false,
		phase = (item.cf.X * 0.37 + item.cf.Z * 0.61) % (math.pi * 2),
		small = item.light == false,
		d = 0,
	}
	table.insert(props, prop)
	if prop.range == math.huge then
		table.insert(forever, prop)
	else
		local pos = item.cf.Position
		local key = math.floor(pos.X / CELL) * 4096 + math.floor(pos.Z / CELL)
		local list = cells[key]
		if not list then
			list = {}
			cells[key] = list
		end
		table.insert(list, prop)
		maxRange = math.max(maxRange, prop.range)
	end
	if item.motion then
		table.insert(moving, prop)
	end
	return prop
end

-- Việc dựng bản gốc chạy nền, theo thứ tự danh sách (quảng trường trước), chỉ những loại còn cần
local function ensureWorker()
	if workerRunning then
		return
	end
	workerRunning = true
	task.spawn(function()
		local progressed = true
		while progressed do
			progressed = false
			for _, need in needs do
				if originals[need.key] == nil then
					create(need.name, need.part)
					progressed = true
					task.wait()
					break
				end
			end
		end
		workerRunning = false
	end)
end

-- Tính lại những bản gốc cần dùng; bản không còn vật nào cần thì giải phóng
local function plan()
	local list, wanted = {}, {}
	for _, prop in props do
		if allowed(prop) then
			local name = prop.item.mesh
			if not wanted[name] then
				wanted[name] = true
				table.insert(list, { key = name, name = name })
			end
			if prop.item.outline and cfg.outlines and not wanted[name .. "outline"] then
				wanted[name .. "outline"] = true
				table.insert(list, { key = name .. "outline", name = name, part = "outline" })
			end
		end
	end
	needs = list
	for key, made in originals do
		if made and not wanted[key] and not pinned[key] then
			made:Destroy()
			originals[key] = nil
		end
	end
	ensureWorker()
end

-- Đặt tầm nhìn (view: 1 = như cũ), trang trí, viền. Đổi là thấy ngay: vật không còn được phép bị gỡ, bật lại thì dựng lại.
function Scenery.configure(options: { view: number?, small: number?, decor: boolean?, outlines: boolean? })
	cfg.k = options.view or cfg.k
	cfg.small = options.small or cfg.small
	if options.decor ~= nil then
		cfg.decor = options.decor
	end
	if options.outlines ~= nil then
		cfg.outlines = options.outlines
	end
	version += 1
	if #props > 0 then
		plan()
	end
end

-- Gọi trong task.spawn. level: tên mức đồ họa nếu muốn đặt luôn theo bảng mức (công cụ và bài kiểm tra cũ)
function Scenery.build(level: string?)
	local preset = if level then Spec.PRESETS[level] else nil
	if preset then
		cfg.k, cfg.small = Spec.viewScale(preset.viewDistance), Spec.smallScale(preset.viewDistance)
		cfg.decor, cfg.outlines = preset.decor, preset.outlines
	end
	local home = Instance.new("Folder")
	home.Name = "DBBScenery"
	home.Parent = Workspace
	folder = home
	for _, item in SceneList.build() do
		Scenery.place(item)
	end
	version += 1
	plan()
	Scenery.ready = true
end

-- Mọi vật đã đặt (công cụ xuất ảnh và bài kiểm tra dùng)
function Scenery.all(): { Prop }
	return props
end

-- Số vật đã dựng thật, đang hiện, số viền, số bản gốc: để đo từng mức đồ họa
function Scenery.stats(): { built: number, shown: number, rims: number, originals: number }
	local built, shown, rims, bases = 0, 0, 0, 0
	for _, prop in props do
		if prop.part then
			built += 1
			shown += if prop.shown then 1 else 0
			rims += if prop.rim then 1 else 0
		end
	end
	for _, made in originals do
		bases += if made then 1 else 0
	end
	return { built = built, shown = shown, rims = rims, originals = bases }
end

-- Vật có nên hiện từ chỗ mắt đứng không (biên trễ 12 stud cho vật đang hiện, để không nhấp nháy ở mép tầm nhìn)
local function wanted(prop: Prop, eye: Vector3): boolean
	local far, near = reach(prop)
	local distance = (prop.cf.Position - eye).Magnitude
	local pad = if prop.shown then 12 else 0
	return distance < far + pad and distance >= near - pad
end

-- Lọc lại danh sách vật đang xét khi mắt sang ô khác hoặc đổi cài đặt. Vật rời danh sách thì gỡ hẳn.
local function refresh(eye: Vector3)
	local ex, ez = math.floor(eye.X / CELL), math.floor(eye.Z / CELL)
	local reachCells = math.ceil((maxRange * math.max(cfg.k, 0.7) + SLACK) / CELL)
	local fresh: { Prop } = {}
	local freshSet: { [Prop]: boolean } = {}
	for _, prop in forever do
		if allowed(prop) then
			prop.d = 0
			table.insert(fresh, prop)
			freshSet[prop] = true
		end
	end
	for cx = ex - reachCells, ex + reachCells do
		for cz = ez - reachCells, ez + reachCells do
			local list = cells[cx * 4096 + cz]
			if list then
				for _, prop in list do
					if allowed(prop) then
						local p = prop.cf.Position
						local dx, dz = p.X - eye.X, p.Z - eye.Z
						local limit = (reach(prop)) + SLACK
						local sq = dx * dx + dz * dz
						if sq < limit * limit then
							prop.d = sq
							table.insert(fresh, prop)
							freshSet[prop] = true
						end
					end
				end
			end
		end
	end
	table.sort(fresh, function(a: Prop, b: Prop)
		return a.d < b.d
	end)
	for _, prop in active do
		if not freshSet[prop] then
			free(prop)
		end
	end
	if seen ~= version then
		for _, prop in fresh do
			if prop.part and not wanted(prop, eye) then
				free(prop) -- đổi cài đặt thì gỡ ngay, không chờ vòng xét
			end
		end
	end
	active = fresh
	cursor = 0
	lastCx, lastCz, seen = ex, ez, version
end

function Scenery.activeCount(): number
	return #active
end

function Scenery.step(eye: Vector3)
	if math.floor(eye.X / CELL) ~= lastCx or math.floor(eye.Z / CELL) ~= lastCz or seen ~= version then
		refresh(eye)
	end
	local started = os.clock()
	local total = #active
	for _ = 1, math.min(PER_FRAME, total) do
		cursor = cursor % total + 1
		local prop = active[cursor]
		local want = wanted(prop, eye)
		if want and not prop.part and os.clock() - started < BUDGET then
			build(prop)
		end
		if prop.part and not want then
			free(prop) -- ra khỏi tầm thì giải phóng, vào lại thì dựng lại
		elseif prop.part then
			show(prop, true)
			if prop.item.outline then
				if not cfg.outlines then
					if prop.rim then
						prop.rim:Destroy()
						prop.rim = nil
					end
				elseif not prop.rim and prop.shown then
					makeRim(prop)
				end
			end
		end
	end
end

return Scenery
