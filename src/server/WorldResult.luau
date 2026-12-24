--!strict
-- WorldResult: đọc kết quả dựng thế giới của đội World. Bản cũ chỉ trả danh sách vị trí ngọc nên vẫn phải hiểu được.
local WorldResult = {}

export type Spot = { position: Vector3, zone: number }
export type World = { crystals: { Spot }, nests: { CFrame }, stands: { [string]: CFrame } }

local NEST_COUNT = 16

-- Tổ tạm: 16 chỗ đứng quanh sân, dùng khi thế giới chưa có tổ
local function spareNests(): { CFrame }
	local poses: { CFrame } = {}
	for i = 1, NEST_COUNT do
		local a = (i - 0.5) / NEST_COUNT * math.pi * 2
		local at = Vector3.new(math.sin(a) * 40, 0.3, math.cos(a) * 40)
		poses[i] = CFrame.lookAt(at, at * 1.2)
	end
	return poses
end

function WorldResult.read(yard: { Vector3 }, built: any): World
	local crystals: { Spot } = {}
	for _, position in yard do
		table.insert(crystals, { position = position, zone = 1 })
	end
	local list = if type(built) == "table" then built.crystals or built else {}
	for _, item in list do
		if typeof(item) == "Vector3" then
			table.insert(crystals, { position = item, zone = 1 })
		else
			table.insert(crystals, { position = item.position, zone = item.zone or 1 })
		end
	end
	local nests = if type(built) == "table" and type(built.nests) == "table" and #built.nests > 0 then built.nests else spareNests()
	local stands: { [string]: CFrame } = {}
	if type(built) == "table" then
		stands.Egg = if typeof(built.eggStand) == "CFrame" then built.eggStand else nil :: any
		stands.Book = if typeof(built.handbook) == "CFrame" then built.handbook else nil :: any
	end
	return { crystals = crystals, nests = nests, stands = stands }
end

-- Đánh dấu bệ trứng và bục Sổ Tay bằng khối vô hình; client tự gắn lời nhắc theo ngôn ngữ của mình (StandPrompts)
function WorldResult.markStands(stands: { [string]: CFrame }, parent: Instance)
	for kind, cf in stands do
		local part = Instance.new("Part")
		part.Name = "DBBStand" .. kind
		part.Size = Vector3.one
		part.CFrame = cf + Vector3.new(0, 3, 0)
		part.Transparency = 1
		part.Anchored = true
		part.CanCollide = false
		part.CanQuery = false
		part.CanTouch = false
		part:SetAttribute("Stand", kind)
		part.Parent = parent
	end
end

-- NestKit có thể chưa tồn tại
function WorldResult.nestKit(folder: Instance): any
	local module = folder:FindFirstChild("NestKit")
	if module and module:IsA("ModuleScript") then
		local ok, kit = pcall(require :: any, module)
		if ok and type(kit) == "table" and type(kit.setOwner) == "function" then
			return kit
		end
		warn("[DBB] NestKit không dùng được: " .. tostring(kit))
	end
	return nil
end

return WorldResult
