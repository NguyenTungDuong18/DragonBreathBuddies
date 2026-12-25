--!strict
--!optimize 2
-- Common: hạ tầng chung cho hiệu ứng phía client.
--  * Common.need(names)      : dựng ngầm mesh của vật rắn (tinh thể băng, mảnh vỏ trứng). Common.preload: dựng hết lúc vào game (có yield).
--  * Common.newStage()       : đặt các mảnh rắn mỗi khung, mảnh nào khung này không nhắc tới thì giấu, xong trả về kho.
--  * Common.run(fn, cleanup) : mọi hiệu ứng dùng chung đúng 1 kết nối render, tự ngắt khi rảnh; lỗi giữa chừng thì gọi cleanup.
--  * Common.kick(...)        : camera giật nhẹ một cái (tắt khi reduced = true).
-- Lửa, khói, sương, sáng: xem Soft.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("DBB")
local MeshLoader = require(Shared.MeshLoader)
local SizeLadder = require(Shared.SizeLadder)
local MeshData = Shared:WaitForChild("MeshData")
local META = require(MeshData:WaitForChild("VfxMeta") :: any) :: { [string]: { size: { number }, center: { number }, tris: number } }

local Common = {}
Common.META = META
Common.pace = 1 -- chỉ khung xem trong Studio đổi (quay chậm, đóng băng để chụp hình duyệt)

local MATERIAL: { [string]: Enum.Material } = { VfxCrystal = Enum.Material.Ice, VfxIceCluster = Enum.Material.Ice, VfxShell = Enum.Material.SmoothPlastic }
local STEP_NAME = "DBB_VfxStep"
local PARK = 45 -- mảnh đang giấu nằm cách camera chừng này stud về phía sau
local IDLE_CAP = 60 -- số MeshPart nhàn rỗi giữ lại cho mỗi loại mesh

----------------------------------------------------------------- chỗ chứa
local folder: Folder? = nil
function Common.getFolder(): Folder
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

----------------------------------------------------------------- kho mesh
local prototypes: { [string]: MeshPart } = {}
local building: { [string]: boolean } = {}
local pool: { [string]: { MeshPart } } = {}

local function build(name: string)
	while building[name] do
		task.wait()
	end
	if prototypes[name] then
		return
	end
	building[name] = true
	local ok, result = pcall(function(): MeshPart
		return MeshLoader.create((require :: any)(MeshData:WaitForChild(name)))
	end)
	building[name] = nil
	if not ok then
		warn("[Vfx] không dựng được mesh " .. name .. ": " .. tostring(result))
		return
	end
	local part = result :: MeshPart
	part.Name = name
	part.Material = MATERIAL[name]
	part.Anchored = true
	part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = false, false, false, false
	part.Locked = true
	prototypes[name] = part
end

function Common.preload(_quality: string?)
	for name in MATERIAL do
		build(name)
		task.wait() -- rải việc ra nhiều khung hình
	end
end

-- Dựng ngầm; hiệu ứng cứ chạy, mảnh nào xong thì hiện sau. Không yield.
function Common.need(names: { string })
	for _, name in names do
		if not prototypes[name] then
			task.spawn(build, name)
		end
	end
end

local function release(name: string, part: MeshPart)
	part.Parent = nil
	local list = pool[name]
	if not list then
		list = {}
		pool[name] = list
	end
	if #list < IDLE_CAP then
		table.insert(list, part)
	else
		part:Destroy()
	end
end

----------------------------------------------------------------- Stage
type Piece = { part: MeshPart, mesh: string, stamp: number, size: Vector3, transparency: number, color: Color3? }
export type Stage = {
	begin: () -> (),
	-- frame: tâm và hướng của mesh; scale: so với cỡ gốc, giữ nguyên suốt đời mảnh
	solid: (slot: string, mesh: string, frame: CFrame, scale: Vector3, transparency: number, color: Color3) -> (),
	finish: () -> (),
	destroy: () -> (),
}

-- Chỗ giấu mảnh: sau lưng camera. Ẩn hiện bằng Transparency hay Parent từng khung thì Roblox phải dựng lại cụm vẽ.
function Common.hidden(): CFrame
	local camera = Workspace.CurrentCamera
	return if camera then CFrame.new(camera.CFrame.Position - camera.CFrame.LookVector * PARK) else CFrame.new(0, -PARK, 0)
end

function Common.newStage(): Stage
	local pieces: { [string]: Piece } = {}
	local stamp = 0
	local moveParts: { BasePart } = {}
	local moveFrames: { CFrame } = {}
	local stage = {}
	function stage.begin()
		stamp += 1
	end
	function stage.solid(slot: string, mesh: string, frame: CFrame, scale: Vector3, transparency: number, color: Color3)
		if transparency >= 0.99 then
			return
		end
		local piece: Piece? = pieces[slot]
		if not piece then
			local list = pool[mesh]
			local part = (if list then table.remove(list) else nil) or (prototypes[mesh] and prototypes[mesh]:Clone())
			if not part then
				return -- đang dựng ngầm
			end
			local made: Piece = { part = part, mesh = mesh, stamp = 0, size = part.Size, transparency = -1, color = nil }
			pieces[slot] = made
			piece = made
		end
		local now = piece :: Piece
		now.stamp = stamp
		local meta = META[mesh]
		-- Mỗi cỡ mới bắt Roblox dựng thêm một bản mesh: chỉ dùng các nấc cố định của SizeLadder
		local sx, sy, sz = SizeLadder.snap(scale.X), SizeLadder.snap(scale.Y), SizeLadder.snap(scale.Z)
		local size = Vector3.new(meta.size[1] * sx, meta.size[2] * sy, meta.size[3] * sz)
		local part = now.part
		if now.size ~= size then
			now.size = size
			part.Size = size
		end
		if math.abs(now.transparency - transparency) > 0.01 then
			now.transparency = transparency
			part.Transparency = transparency
		end
		if now.color ~= color then
			now.color = color
			part.Color = color
		end
		local at = frame * CFrame.new(meta.center[1] * sx, meta.center[2] * sy, meta.center[3] * sz) -- gốc MeshPart là tâm hộp bao
		if part.Parent == nil then
			part.CFrame = at
			part.Parent = Common.getFolder()
		end
		table.insert(moveParts, part)
		table.insert(moveFrames, at)
	end
	function stage.finish()
		local away = Common.hidden()
		for _, piece in pieces do
			if piece.stamp ~= stamp then
				table.insert(moveParts, piece.part)
				table.insert(moveFrames, away)
			end
		end
		if #moveParts > 0 then
			Workspace:BulkMoveTo(moveParts, moveFrames, Enum.BulkMoveMode.FireCFrameChanged)
			table.clear(moveParts)
			table.clear(moveFrames)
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

function Common.anchorPart(name: string, size: Vector3): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.Anchored = true
	part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = false, false, false, false
	part.Transparency = 1
	return part
end

return Common
