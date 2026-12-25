--!strict
--!native
--!optimize 2
-- Common: hạ tầng chung cho hiệu ứng phía client.
--  * Common.preload(quality) : dựng mesh trước (có yield). Gọi 1 lần lúc vào game.
--  * Stage                   : lấy MeshPart từ kho, đặt vị trí + xương mỗi khung, trả lại kho khi xong.
--  * Common.run(fn, cleanup) : mọi hiệu ứng dùng chung đúng 1 kết nối render, tự ngắt khi rảnh; lỗi giữa chừng thì gọi cleanup.
--  * Common.kick(...)        : camera giật nhẹ một cái (tắt khi reduced = true).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Choreo = require(script.Parent.Choreo)
local Shared = ReplicatedStorage:WaitForChild("DBB")
local MeshLoader = require(Shared.MeshLoader)
local SizeLadder = require(Shared.SizeLadder)
local MeshData = Shared:WaitForChild("MeshData")
local META = require(MeshData:WaitForChild("VfxMeta") :: any) :: { [string]: { size: { number }, center: { number }, tris: number, rest: { number }? } }

local Common = {}
Common.META = META

-- Neon = màu phẳng không ăn bóng. Nếu Studio cho thấy bị cháy sáng thì đổi thành SmoothPlastic:
-- pháp tuyến của mọi mesh đều hướng lên nên vẫn ra tô phẳng.
Common.MATERIAL = Enum.Material.Neon :: Enum.Material
-- Vật rắn thật: chất liệu thật, ăn bóng của cảnh
local SOLID: { [string]: Enum.Material } = { VfxCrystal = Enum.Material.Ice, VfxIceCluster = Enum.Material.Ice, VfxShell = Enum.Material.SmoothPlastic }
Common.NEON_DIM = 0.6 -- đã thử trong Studio: Neon để nguyên thì cam cháy thành vàng, hạ nền để giữ đúng 3 tông
Common.TEXTURE = {
	spark = "rbxasset://textures/particles/sparkles_main.dds",
	smoke = "rbxasset://textures/particles/smoke_main.dds",
}
-- Mesh có xương được phóng to/nhỏ ĐỀU bằng Size. Roblox phóng cả tư thế nghỉ của xương theo Size (như Model:ScaleTo).
-- Chạy Common.testSkin() trong Studio để kiểm tra; nếu hai mẫu thử không giống nhau thì đổi thành false.
Common.BIND_FOLLOWS_SIZE = true
Common.pace = 1 -- chỉ khung xem trong Studio đổi (quay chậm, đóng băng để chụp hình duyệt)
local STEP_NAME = "DBB_VfxStep"
local PARK = 45 -- mảnh đang giấu nằm cách camera chừng này stud về phía sau
local REST = 3 -- cả Stage không vẽ gì chừng này giây thì trả mảnh về kho
local HIDDEN_CAP = 180 -- số MeshPart nhàn rỗi giữ lại cho mỗi loại mesh

----------------------------------------------------------------- chỗ chứa
local folder: Folder? = nil
local function getFolder(): Folder
	local current = folder
	if current and current.Parent then
		return current
	end
	local made = Instance.new("Folder")
	made.Name = "DBB_Vfx"
	made.Parent = Workspace
	folder = made
	return made
end
Common.getFolder = getFolder

----------------------------------------------------------------- kho mesh
local prototypes: { [string]: MeshPart } = {}
-- Cỡ tự nhiên của mesh (theo VfxMeta). Mảnh mới lấy từ bản mẫu luôn mang cỡ này, nên cỡ 1 thì KHÔNG phải ghi Size.
local naturals: { [string]: Vector3 } = {}
local function naturalSize(name: string): Vector3
	local known = naturals[name]
	if not known then
		local size = META[name].size
		known = Vector3.new(size[1], size[2], size[3])
		naturals[name] = known
	end
	return known
end
local building: { [string]: boolean } = {}
local pool: { [string]: { MeshPart } } = {}

local function build(name: string)
	if prototypes[name] then
		return
	end
	while building[name] do
		task.wait()
	end
	if prototypes[name] then
		return
	end
	building[name] = true
	local ok, result = pcall(function(): MeshPart
		local data = (require :: any)(MeshData:WaitForChild(name))
		return MeshLoader.create(data)
	end)
	building[name] = nil
	if not ok then
		warn("[Vfx] không dựng được mesh " .. name .. ": " .. tostring(result))
		return
	end
	local part = result :: MeshPart
	part.Name = name
	part.Size = naturalSize(name)
	part.Material = SOLID[name] or Common.MATERIAL
	part.CastShadow = false
	part.Massless = true
	part.Locked = true
	prototypes[name] = part
end

-- Dựng trước toàn bộ mesh cho mức chất lượng. Yield; gọi lại nhiều lần không tốn gì thêm.
function Common.preload(quality: string?)
	local player = game:GetService("Players").LocalPlayer
	local level = quality or (player and player:GetAttribute("VfxQuality") :: any) or "Medium"
	for _, name in Choreo.meshes(tostring(level)) do
		if not prototypes[name] then
			build(name)
			task.wait() -- rải việc ra nhiều khung hình
		end
	end
end

-- Dựng ngầm một danh sách mesh; hiệu ứng cứ chạy, mảnh nào xong thì hiện sau. Không yield.
function Common.need(names: { string })
	local missing: { string } = {}
	for _, name in names do
		if not prototypes[name] then
			table.insert(missing, name)
		end
	end
	if #missing > 0 then
		task.spawn(function()
			for _, name in missing do
				build(name)
				task.wait()
			end
		end)
	end
end

local function acquire(name: string): MeshPart?
	local list = pool[name]
	if list then
		local ready = table.remove(list)
		if ready then
			return ready
		end
	end
	local prototype = prototypes[name]
	if not prototype then
		return nil
	end
	return prototype:Clone()
end

-- Bone của từng MeshPart (Clone giữ nguyên cây Bone); nhớ lại để không phải tìm mỗi khung
local boneCache: { [MeshPart]: { Bone } } = setmetatable({}, { __mode = "k" }) :: any
local function bonesOf(part: MeshPart, count: number): { Bone }
	local known = boneCache[part]
	if known then
		return known
	end
	local list: { Bone } = {}
	local root = part:FindFirstChild("root")
	for i = 1, count do
		local bone = root and root:FindFirstChild("b" .. i)
		assert(bone and bone:IsA("Bone"), part.Name .. " thiếu xương b" .. i)
		list[i] = bone
	end
	boneCache[part] = list
	return list
end

local function release(name: string, part: MeshPart)
	part.Parent = nil
	local natural = naturalSize(name)
	if part.Size ~= natural then -- trả về cỡ tự nhiên để lần dùng sau khỏi phải ghi Size
		part.Size = natural
	end
	local list = pool[name]
	if not list then
		list = {}
		pool[name] = list
	end
	if #list < HIDDEN_CAP then
		table.insert(list, part)
	else
		part:Destroy()
	end
end

----------------------------------------------------------------- Stage: ráp các mảnh theo biên đạo
type Piece = {
	part: MeshPart, mesh: string, stamp: number, shown: boolean, bones: { Bone }?,
	sx: number, sy: number, sz: number, transparency: number, r: number, g: number, b: number,
}
export type Stage = {
	put: Choreo.Put,
	skin: Choreo.Skin,
	rigid: Choreo.Rigid,
	begin: (origin: Vector3, scale: number?) -> (),
	finish: () -> (),
	destroy: () -> (),
}

local moveParts: { BasePart } = {}
local moveFrames: { CFrame } = {}
local BONES = Choreo.bones
-- Đẩy mọi CFrame đã gom xuống engine trong một lần gọi
local function flush()
	if #moveParts > 0 then
		Workspace:BulkMoveTo(moveParts, moveFrames, Enum.BulkMoveMode.FireCFrameChanged)
		table.clear(moveParts)
		table.clear(moveFrames)
	end
end
Common.flush = flush -- hiệu ứng chạy ngoài Common.run (hào quang) phải tự gọi sau stage.finish()

-- Chỗ giấu mảnh: sau lưng camera, đặt lại mỗi khung, giữ nguyên độ trong.
-- KHÔNG đặt Transparency = 1: mỗi lần một mảnh ẩn hoặc hiện, Roblox dựng lại cả cụm mesh có xương (3-7 ms một lần).
-- Cũng không dời quá xa (đã đo 500 stud): sang vùng khác thì cụm vẫn bị dựng lại.
function Common.hidden(): CFrame
	local camera = Workspace.CurrentCamera
	return if camera then CFrame.new(camera.CFrame.Position - camera.CFrame.LookVector * PARK) else CFrame.new(0, -PARK, 0)
end

-- key: tên loại hiệu ứng lặp đi lặp lại (phun, trúng đòn...). Stage nhớ những khe lần trước đã dùng và lấy ra hết ngay khung đầu,
-- nhờ vậy cụm mesh chỉ bị dựng lại một lần thay vì mỗi khung thêm một mảnh.
type Seed = { mesh: string, sx: number, sy: number, sz: number, transparency: number }
local habits: { [string]: { [string]: Seed } } = {}

function Common.newStage(key: string?): Stage
	local pieces: { [string]: Piece } = {}
	local stamp = 0
	local lastLive = os.clock()
	local habit: { [string]: Seed }? = nil
	if key then
		habit = habits[key] or {}
		habits[key] = habit :: any
	end
	local ox, oy, oz, scale = 0, 0, 0, 1
	local eye, gaze = Vector3.zero, -Vector3.zAxis

	local function pieceFor(slot: string, mesh: string): Piece?
		local piece: Piece? = pieces[slot]
		if piece and piece.mesh ~= mesh then -- khe này đổi sang hình khác
			release(piece.mesh, piece.part)
			pieces[slot] = nil :: any
			piece = nil
		end
		if not piece then
			local part = acquire(mesh)
			if not part then
				return nil
			end
			part.Transparency = 1
			part.Parent = getFolder()
			local made: Piece = {
				part = part, mesh = mesh, stamp = 0, shown = false, bones = nil,
				sx = 1, sy = 1, sz = 1, transparency = 1, r = -1, g = -1, b = -1,
			}
			pieces[slot] = made
			piece = made
		end
		return piece
	end
	local function dress(piece: Piece, sx: number, sy: number, sz: number, transparency: number, r: number, g: number, b: number)
		piece.stamp = stamp
		local part = piece.part
		-- Mỗi cỡ mới bắt Roblox dựng thêm một bản mesh: chỉ dùng các nấc cố định của SizeLadder
		sx, sy, sz = SizeLadder.snap(sx), SizeLadder.snap(sy), SizeLadder.snap(sz)
		-- Mesh có xương đổi Size là dựng lại cả cụm: gom mọi mảnh vào cùng một khung, 4 khung một lần (chỉ độ mập trễ, dáng do xương vẫn mượt)
		if piece.shown and META[piece.mesh].rest and stamp % 4 ~= 0 then
			sx, sy, sz = piece.sx, piece.sy, piece.sz
		end
		if piece.sx ~= sx or piece.sy ~= sy or piece.sz ~= sz then
			piece.sx, piece.sy, piece.sz = sx, sy, sz
			local size = META[piece.mesh].size
			part.Size = Vector3.new(size[1] * sx, size[2] * sy, size[3] * sz)
		end
		if not piece.shown or math.abs(piece.transparency - transparency) > 0.01 then
			piece.shown = true
			piece.transparency = transparency
			part.Transparency = transparency
		end
		if math.abs(piece.r - r) + math.abs(piece.g - g) + math.abs(piece.b - b) > 0.02 then
			piece.r, piece.g, piece.b = r, g, b
			local dim = if SOLID[piece.mesh] then 1 else Common.NEON_DIM
			part.Color = Color3.new(r * dim, g * dim, b * dim)
		end
	end

	local function learn(slot: string, piece: Piece, sx: number, sy: number, sz: number, transparency: number)
		if habit and not piece.shown and not habit[slot] then
			habit[slot] = { mesh = piece.mesh, sx = sx, sy = sy, sz = sz, transparency = transparency }
		end
	end

	local stage = {}
	function stage.begin(origin: Vector3, newScale: number?)
		stamp += 1
		if stamp == 1 and habit then
			for slot, seed in habit do
				local piece = pieceFor(slot, seed.mesh)
				if piece then
					dress(piece, seed.sx, seed.sy, seed.sz, seed.transparency, 1, 1, 1)
					piece.stamp = 0 -- chưa ai dùng thì finish giấu đi
				end
			end
		end
		ox, oy, oz = origin.X, origin.Y, origin.Z
		scale = newScale or 1
		local camera = Workspace.CurrentCamera
		if camera then
			eye, gaze = camera.CFrame.Position, camera.CFrame.LookVector
		else
			eye = origin + Vector3.new(0, 10, 40)
		end
	end

	function stage.put(
		slot: string, mesh: string, mode: number,
		x: number, y: number, z: number,
		a: number, b: number, c: number,
		sx: number, sy: number, sz: number,
		transparency: number, r: number, g: number, b2: number
	)
		if transparency >= 0.99 then
			return
		end
		local piece = pieceFor(slot, mesh)
		if not piece then
			return
		end
		sx, sy, sz = sx * scale, sy * scale, sz * scale
		learn(slot, piece, sx, sy, sz, transparency)
		dress(piece, sx, sy, sz, transparency, r, g, b2)
		local position = Vector3.new(ox + x * scale, oy + y * scale, oz + z * scale)
		local frame: CFrame
		if mode == 0 then
			frame = CFrame.new(position) * CFrame.Angles(a, 0, b) * CFrame.Angles(0, c, 0)
		elseif mode == 1 then
			local toEye = eye - position
			toEye = if toEye.Magnitude > 0.01 then toEye.Unit else Vector3.zAxis
			frame = CFrame.lookAlong(position - toEye * (a * scale), toEye) * CFrame.Angles(0, 0, b)
		else
			local direction = Vector3.new(a, b, c)
			if direction.Magnitude < 1e-3 then
				direction = -Vector3.zAxis
			end
			local up = if math.abs(direction.Unit.Y) > 0.995 then Vector3.xAxis else Vector3.yAxis
			frame = CFrame.lookAlong(position, direction, up)
		end
		-- tâm MeshPart = tâm hộp bao, nên bù độ lệch (đã nhân tỉ lệ)
		local center = META[mesh].center
		table.insert(moveParts, piece.part)
		table.insert(moveFrames, frame * CFrame.new(center[1] * sx, center[2] * sy, center[3] * sz))
	end

	-- Mảnh cứng đặt theo khung đầy đủ: 12 số đầu của Choreo.bones = vị trí + ma trận xoay
	function stage.rigid(slot: string, mesh: string, sx: number, sy: number, sz: number, transparency: number, r: number, g: number, b: number)
		if transparency >= 0.99 then
			return
		end
		local piece = pieceFor(slot, mesh)
		if not piece then
			return
		end
		sx, sy, sz = sx * scale, sy * scale, sz * scale
		learn(slot, piece, sx, sy, sz, transparency)
		dress(piece, sx, sy, sz, transparency, r, g, b)
		local center = META[mesh].center
		local cx, cy, cz = center[1] * sx, center[2] * sy, center[3] * sz
		local r00, r01, r02 = BONES[4], BONES[5], BONES[6]
		local r10, r11, r12 = BONES[7], BONES[8], BONES[9]
		local r20, r21, r22 = BONES[10], BONES[11], BONES[12]
		table.insert(moveParts, piece.part)
		table.insert(moveFrames, CFrame.new(
			ox + BONES[1] * scale + r00 * cx + r01 * cy + r02 * cz,
			oy + BONES[2] * scale + r10 * cx + r11 * cy + r12 * cz,
			oz + BONES[3] * scale + r20 * cx + r21 * cy + r22 * cz,
			r00, r01, r02, r10, r11, r12, r20, r21, r22
		))
	end

	-- Mảnh có xương: MeshPart chỉ dời chỗ (không xoay), hình dáng do Bone.Transform quyết định.
	function stage.skin(
		slot: string, mesh: string,
		x: number, y: number, z: number, size: number,
		transparency: number, r: number, g: number, b: number, count: number
	)
		local piece = pieceFor(slot, mesh)
		local rest = META[mesh].rest
		if not piece or not rest then
			return
		end
		size = math.max(0.03, size) * scale
		learn(slot, piece, size, size, size, transparency)
		dress(piece, size, size, size, transparency, r, g, b)
		local px, py, pz = ox + x * scale, oy + y * scale, oz + z * scale
		table.insert(moveParts, piece.part)
		table.insert(moveFrames, CFrame.new(px, py, pz))
		-- nằm hẳn sau lưng camera thì khỏi tính xương
		if (px - eye.X) * gaze.X + (py - eye.Y) * gaze.Y + (pz - eye.Z) * gaze.Z < -70 then
			return
		end
		local bones = piece.bones
		if not bones then
			bones = bonesOf(piece.part, count)
			piece.bones = bones
		end
		local grow = if Common.BIND_FOLLOWS_SIZE then 0 else size - 1
		local o = 0
		for i, bone in bones :: { Bone } do
			local r00, r01, r02 = BONES[o + 4], BONES[o + 5], BONES[o + 6]
			local r10, r11, r12 = BONES[o + 7], BONES[o + 8], BONES[o + 9]
			local r20, r21, r22 = BONES[o + 10], BONES[o + 11], BONES[o + 12]
			local k = i * 3
			local rx, ry, rz = rest[k - 2], rest[k - 1], rest[k]
			local lx, ly, lz = (BONES[o + 1] - x) * scale - rx, (BONES[o + 2] - y) * scale - ry, (BONES[o + 3] - z) * scale - rz
			if grow ~= 0 then
				lx -= grow * (r00 * rx + r01 * ry + r02 * rz)
				ly -= grow * (r10 * rx + r11 * ry + r12 * rz)
				lz -= grow * (r20 * rx + r21 * ry + r22 * rz)
			end
			bone.Transform = CFrame.new(lx, ly, lz, r00, r01, r02, r10, r11, r12, r20, r21, r22)
			o += 12
		end
	end

	-- Giấu những mảnh không được nhắc tới trong khung này
	function stage.finish()
		local away = Common.hidden()
		local live = false
		for _, piece in pieces do
			if piece.stamp ~= stamp then
				table.insert(moveParts, piece.part)
				table.insert(moveFrames, away)
			else
				live = true
			end
		end
		local now = os.clock()
		if live then
			lastLive = now
		elseif now - lastLive > REST then
			stage.destroy() -- cả hiệu ứng nghỉ lâu (hào quang tắt, vệt bay khi đứng yên): trả hết về kho
		end
	end

	function stage.destroy()
		for _, piece in pieces do
			release(piece.mesh, piece.part)
		end
		table.clear(pieces)
	end
	return stage :: Stage
end

-- Kiểm tra trong Studio (Command Bar phía client khi đang Play):
--   require(game.Players.LocalPlayer.PlayerScripts.DBB.Vfx.Common).testSkin()
-- Hiện 2 cụm lửa trước camera: trái cỡ 1, phải cỡ 2. Đúng khi cụm phải là bản phóng đôi y hệt cụm trái, không méo.
function Common.testSkin()
	build("VfxPuffA")
	local camera = Workspace.CurrentCamera
	assert(camera)
	local stage = Common.newStage()
	local rest = META.VfxPuffA.rest :: { number }
	stage.begin((camera.CFrame * CFrame.new(0, 0, -22)).Position)
	for n = 1, 2 do
		for i = 1, 5 do
			local o = (i - 1) * 12
			for c = 1, 12 do
				BONES[o + c] = 0
			end
			BONES[o + 1], BONES[o + 2], BONES[o + 3] = (n - 1.5) * 9 + rest[i * 3 - 2] * n, rest[i * 3 - 1] * n, rest[i * 3] * n
			BONES[o + 4], BONES[o + 8], BONES[o + 12] = 1, 1, 1
		end
		stage.skin("t" .. n, "VfxPuffA", (n - 1.5) * 9, 0, 0, n, 0, 1, 1, 1, 5)
	end
	for i, part in moveParts do
		part.CFrame = moveFrames[i]
	end
	table.clear(moveParts)
	table.clear(moveFrames)
	task.delay(20, stage.destroy)
end

----------------------------------------------------------------- vòng lặp chung
type Effect = { run: (dt: number) -> boolean, cleanup: (() -> ())? } -- run trả false là xong
local effects: { Effect } = {}
local bound = false

type Kick = { t: number, life: number, dir: Vector3 }
local kick: Kick? = nil
local kickedFrame: CFrame? = nil -- CFrame ta đã đặt khung trước
local cleanFrame: CFrame? = nil -- CFrame gốc trước khi giật

local function applyKick(dt: number)
	local camera = Workspace.CurrentCamera
	if camera and kickedFrame and cleanFrame and camera.CFrame == kickedFrame then
		camera.CFrame = cleanFrame :: CFrame -- không ai cập nhật camera: trả về chỗ cũ
	end
	kickedFrame = nil
	local current = kick
	if not current or not camera then
		return
	end
	current.t += dt
	local u = current.t / current.life
	if u >= 1 then
		kick = nil
		return
	end
	local push = math.sin(u * math.pi * 2.5) * (1 - u) ^ 2 -- 1 cú đẩy rồi tắt dần
	cleanFrame = camera.CFrame
	local moved = camera.CFrame + current.dir * push
	camera.CFrame = moved
	kickedFrame = camera.CFrame
end

local function step(dt: number)
	applyKick(dt)
	dt *= Common.pace
	local i = 1
	while i <= #effects do
		local effect = effects[i]
		local ok, alive = pcall(effect.run, dt)
		if ok and alive then
			i += 1
		else
			table.remove(effects, i)
			if not ok then
				warn("[Vfx] hiệu ứng lỗi, đã dọn: " .. tostring(alive))
			end
			if effect.cleanup then
				local cleaned, problem = pcall(effect.cleanup)
				if not cleaned then
					warn("[Vfx] dọn dẹp lỗi: " .. tostring(problem))
				end
			end
		end
	end
	flush()
	if #effects == 0 and not kick and not kickedFrame then
		bound = false
		RunService:UnbindFromRenderStep(STEP_NAME)
	end
end

-- cleanup luôn được gọi đúng một lần khi hiệu ứng xong hoặc lỗi giữa chừng
function Common.run(run: (dt: number) -> boolean, cleanup: (() -> ())?)
	table.insert(effects, { run = run, cleanup = cleanup })
	if not bound then
		bound = true
		RunService:BindToRenderStep(STEP_NAME, Enum.RenderPriority.Camera.Value + 1, step)
	end
end

-- Giật camera một lần, <= 0,3 giây, yếu dần theo khoảng cách. reduced = true thì không làm gì.
function Common.kick(position: Vector3, strength: number, life: number, reduced: boolean)
	local camera = Workspace.CurrentCamera
	if reduced or not camera then
		return
	end
	local distance = (camera.CFrame.Position - position).Magnitude
	local power = strength * math.clamp(1 - (distance - 30) / 90, 0, 1)
	if power > 0.02 then
		kick = { t = 0, life = math.min(life, 0.3), dir = (camera.CFrame.UpVector * -0.8 + camera.CFrame.RightVector * 0.35) * power }
	end
end

----------------------------------------------------------------- an toàn nhấp nháy
-- Toàn client chỉ cho tối đa 2 khung va đập trong 1 giây bất kỳ (luật: không quá 3 lần chớp/giây).
local flashes: { number } = {}
function Common.allowFlash(): boolean
	local now = os.clock()
	while flashes[1] and now - flashes[1] > 1 do
		table.remove(flashes, 1)
	end
	if #flashes >= 2 then
		return false
	end
	table.insert(flashes, now)
	return true
end

----------------------------------------------------------------- hạt
function Common.anchorPart(name: string, size: Vector3): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Transparency = 1
	return part
end

function Common.sequence(keys: { { number } }): NumberSequence
	local list = {}
	for i, key in keys do
		list[i] = NumberSequenceKeypoint.new(key[1], key[2], key[3] or 0)
	end
	return NumberSequence.new(list)
end

-- Màu nhảy bậc (3 tông) thay vì chuyển mượt
function Common.steps(colors: { Color3 }): ColorSequence
	local list = {}
	local n = #colors
	for i, color in colors do
		local a, b = (i - 1) / n, i / n
		table.insert(list, ColorSequenceKeypoint.new(if i == 1 then 0 else a + 0.01, color))
		table.insert(list, ColorSequenceKeypoint.new(b, color))
	end
	return ColorSequence.new(list)
end

return Common
