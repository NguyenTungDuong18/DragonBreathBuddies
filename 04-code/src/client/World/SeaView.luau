--!strict
-- SeaView: mặt biển phẳng đi theo người chơi (thay nước Terrain: nước Terrain tốn 230-350 lệnh vẽ, tấm phẳng tốn 12, bản đồ rộng bao nhiêu cũng vậy).
-- Ven bờ nhạt, ngoài xa đậm: mặt nước trong, bên dưới là đáy màu đậm, bờ thoải nổi lên trên đáy.
-- Đáy cũng đỡ người rơi xuống nước; đưa lên bờ là việc của server (MotionService, ShoreDelay).
local Workspace = game:GetService("Workspace")

local Bursts = require(script.Parent.Parent.Bursts)
local ImageIds: { [string]: string } = require(script.Parent.Parent.ImageIds)
local SEA = require(game:GetService("ReplicatedStorage").DBB.WorldLayout).SeaLevel

local SeaView = {}

local SIZE = 2048 -- cỡ lớn nhất của một khối; bốn tấm phủ 2048 stud mỗi phía
local TILE = Vector2.new(512, 128) -- vệt sóng: chia hết SIZE và GRID nên không lộ đường nối, không giật khi tấm biển dời
local GRID = 512
local FOAM = Color3.fromRGB(150, 226, 232)
local parts: { { part: Part, offset: Vector3 } } = {}
local waves: { Texture } = {}
local at: Vector3? = nil
local on = true
local drift = 0
local wet = false

local function show()
	for _, item in parts do
		if item.part.Name == "MatBien" then
			item.part.Reflectance = if on then 0.22 else 0
		end
	end
	for _, item in waves do
		item.Transparency = if on then 0.72 else 1
	end
end

-- Cài đặt "Nước, thác": tắt thì mặt biển trơn, không phản chiếu
function SeaView.configure(enabled: boolean)
	on = enabled
	show()
end

local function build()
	local home = Instance.new("Folder")
	home.Name = "DBBSea"
	home.Parent = Workspace
	local id = ImageIds.VfxMist or ""
	local function sheet(name: string, height: number, top: number, x: number, z: number, color: Color3): Part
		local p = Instance.new("Part")
		p.Name = name
		p.Size = Vector3.new(SIZE, height, SIZE)
		p.Color = color
		p.Material = Enum.Material.SmoothPlastic
		p.Anchored = true
		p.CanQuery = false -- tia dò mặt đất không coi biển là chỗ đứng
		p.CanTouch = false
		p.CastShadow = false
		p.Parent = home
		table.insert(parts, { part = p, offset = Vector3.new(x, top - height / 2, z) })
		return p
	end
	for i = -0.5, 0.5 do
		for k = -0.5, 0.5 do
			local top = sheet("MatBien", 1, SEA, i * SIZE, k * SIZE, Color3.fromRGB(46, 178, 172))
			top.CanCollide = false
			top.Transparency = 0.3
			if id ~= "" then
				local wave = Instance.new("Texture")
				wave.Texture = id
				wave.Face = Enum.NormalId.Top
				wave.StudsPerTileU, wave.StudsPerTileV = TILE.X, TILE.Y
				wave.Color3 = Color3.fromRGB(196, 244, 236)
				wave.Parent = top
				table.insert(waves, wave)
			end
			sheet("DayBien", 4, SEA - 3.5, i * SIZE, k * SIZE, Color3.fromRGB(20, 104, 128))
		end
	end
	-- Tấm ngoài khơi: một khối phóng to bằng BlockMesh (khối thường tối đa 2048 stud), nằm dưới đáy nên chỉ lộ ra ngoài mép bốn tấm trên;
	-- màu bằng màu mặt nước chồng lên đáy, để bay cao tới trần không thấy mép biển
	local far = sheet("BienXa", 1, SEA - 7.6, 0, 0, Color3.fromRGB(38, 156, 159))
	far.CanCollide = false
	local wide = Instance.new("BlockMesh")
	wide.Scale = Vector3.new(6, 1, 6)
	wide.Parent = far
	show()
end

-- eye: chỗ camera; position: chỗ nhân vật của mình; riding: đang cưỡi thì FlightModel giữ trên mặt biển
function SeaView.step(dt: number, eye: Vector3, position: Vector3?, riding: boolean)
	if #parts == 0 then
		build()
	end
	local here = position or eye
	local center = Vector3.new(math.round(here.X / GRID) * GRID, 0, math.round(here.Z / GRID) * GRID)
	if center ~= at then
		at = center
		for _, item in parts do
			item.part.CFrame = CFrame.new(center + item.offset)
		end
	end
	if on then
		drift += dt * 1.6 -- stud mỗi giây
		for _, wave in waves do
			wave.OffsetStudsU, wave.OffsetStudsV = drift % TILE.X, drift * 0.4 % TILE.Y
		end
	end
	local under = position ~= nil and not riding and position.Y < SEA + 0.5
	if under and not wet and position then
		local splash = Vector3.new(position.X, SEA + 0.2, position.Z)
		Bursts.ring(splash, FOAM, 5, 0.6)
		Bursts.sparkle(splash, FOAM, 26, 16)
	end
	wet = under
end

return SeaView
