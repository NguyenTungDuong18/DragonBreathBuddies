--!strict
-- NestDress: lụa cờ gợn gió và huy hiệu hệ trên 16 tổ, trứng thật trên bệ Chùa Trứng, mặt đồng hồ Rồng Mẹ.
-- Đọc attribute "Element" mà NestKit đặt trên từng tổ.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local WorldLayout = require(ReplicatedStorage.DBB.WorldLayout)
local Scenery = require(script.Parent.Scenery)
local SceneList = require(script.Parent.SceneList)

local NestDress = {}

type Flag = { cloth: BasePart, silk: MeshPart, bones: { Bone }, position: Vector3, phase: number }
type Nest = { model: Instance, element: any, emblem: MeshPart?, flags: { Flag }, frame: CFrame }
local nests: { [number]: Nest } = {}
local eggs: { any } = {}
local eggHome = Vector3.zero
local scanIn = 0
local REACH = 150
local clockLabels: { TextLabel } = {}
local clockModel: Instance? = nil

local function silkFor(cloth: BasePart, index: number): Flag?
	local original = Scenery.original("WorldBanner")
	if not original then
		return nil
	end
	local silk = original:Clone()
	silk.Name = "LuaCo"
	silk.Color = cloth.Color
	silk.CastShadow = false
	silk:PivotTo(cloth.CFrame * CFrame.new(0, 5, 0))
	silk.Parent = cloth
	cloth.LocalTransparencyModifier = 1
	local bones: { Bone } = {}
	for i = 1, 3 do
		local bone = silk:FindFirstChild("B" .. i, true)
		if bone and bone:IsA("Bone") then
			table.insert(bones, bone)
		end
	end
	return { cloth = cloth, silk = silk, bones = bones, position = cloth.CFrame.Position, phase = index * 1.3 }
end

local function scan()
	local world = Workspace:FindFirstChild("DBBWorld")
	local folder = world and world:FindFirstChild("ToRong")
	if not folder then
		return
	end
	for _, info in WorldLayout.Nests do
		local nest = nests[info.index]
		if not nest then
			local model = folder:FindFirstChild("To" .. info.index)
			if model then
				local new: Nest = { model = model, element = nil, emblem = nil, flags = {}, frame = SceneList.nestFrame(info) }
				nests[info.index] = new
				nest = new
			end
		end
		if nest then
			if #nest.flags < 2 then
				for _, child in nest.model:GetChildren() do
					if child.Name == "LuaHe" and child:IsA("BasePart") and not child:FindFirstChild("LuaCo") then
						local flag = silkFor(child, info.index)
						if flag then
							table.insert(nest.flags, flag)
						end
					end
				end
			end
			for _, flag in nest.flags do
				flag.silk.Color = flag.cloth.Color
			end
			local element = nest.model:GetAttribute("Element")
			if element ~= nest.element then
				nest.element = element
				if nest.emblem then
					nest.emblem:Destroy()
					nest.emblem = nil
				end
				local original = if type(element) == "string" then Scenery.original("WorldEmblem" .. element) else nil
				if original then
					local emblem = original:Clone()
					emblem.Name = "HuyHieu"
					emblem:PivotTo(nest.frame * CFrame.new(0, 10.9, 15.7))
					emblem.Parent = nest.model
					nest.emblem = emblem
				end
			end
		end
	end
end

-- Bốn trứng bốn hệ và quả trứng vàng: dùng EggView của đội Loài, thiếu thì bầu tròn đơn giản
local EGG_COLORS = { Fire = Color3.fromRGB(255, 122, 47), Ice = Color3.fromRGB(111, 200, 242), Storm = Color3.fromRGB(142, 107, 232), Wind = Color3.fromRGB(79, 216, 184) }
function NestDress.buildEggs(quality: string)
	local s = WorldLayout.Plaza.Shrine
	local at = CFrame.new(s.x, -0.5, s.z) * CFrame.Angles(0, math.atan2(-s.x, -s.z), 0)
	eggHome = at.Position
	local species = script.Parent.Parent:FindFirstChild("Species")
	local module = species and species:FindFirstChild("EggView")
	local ok, view = false, nil :: any
	if module then
		ok, view = pcall(require :: any, module)
	end
	local folder = Instance.new("Folder")
	folder.Name = "TrungBay"
	folder.Parent = Workspace
	for i, element in { "Fire", "Ice", "Storm", "Wind" } do
		local x = ({ -9.6, -5.4, 5.4, 9.6 })[i]
		local z = math.sqrt((s.radius + 0.6) ^ 2 - x * x)
		local pose = at * CFrame.new(x, 3.1, z)
		local made = false
		if ok and type(view) == "table" then
			made = pcall(function()
				local egg = view.new(element, nil, folder, quality)
				egg:SetPose(pose)
				egg:Update(0.03)
				table.insert(eggs, egg)
			end)
		end
		if not made then
			local ball = Instance.new("Part")
			ball.Size = Vector3.new(2.3, 3, 2.3)
			ball.Color = EGG_COLORS[element]
			ball.Material = Enum.Material.SmoothPlastic
			ball.Anchored = true
			ball.CanCollide = false
			ball.CanQuery = false
			local mesh = Instance.new("SpecialMesh")
			mesh.MeshType = Enum.MeshType.Sphere
			mesh.Parent = ball
			ball.CFrame = pose * CFrame.new(0, 1.4, 0)
			ball.Parent = folder
		end
	end
end

local function stepClock()
	local yard = Workspace:FindFirstChild("DBBYard")
	local model = clockModel or (yard and yard:FindFirstChild("DongHoRongMe"))
	if not model then
		return
	end
	if #clockLabels == 0 then
		clockModel = model
		for _, item in model:GetDescendants() do
			if item:IsA("TextLabel") then
				table.insert(clockLabels, item)
			end
		end
	end
	if model:GetAttribute("Enabled") ~= true then
		return -- sự kiện chưa có (mốc 6): giữ chữ mặc định, không hứa giờ
	end
	local at = model:GetAttribute("NextEventAt")
	local left = if type(at) == "number" then math.max(0, math.floor(at - Workspace:GetServerTimeNow())) else 0
	local text = string.format("RỒNG MẸ\n%02d:%02d", left // 60, left % 60)
	for _, label in clockLabels do
		label.Text = text
	end
end

function NestDress.step(dt: number, clock: number, eye: Vector3)
	scanIn -= dt
	if scanIn <= 0 and Scenery.ready then
		scanIn = 1
		scan()
		stepClock()
	end
	for _, nest in nests do
		for _, flag in nest.flags do
			if (flag.position - eye).Magnitude < REACH then
				for k, bone in flag.bones do
					local wave = math.sin(clock * 2.4 + flag.phase - k * 0.9)
					bone.Transform = CFrame.Angles(0.16 * wave * (0.5 + k * 0.3), 0.08 * wave, 0)
				end
			end
		end
	end
	if #eggs > 0 and (eggHome - eye).Magnitude < 110 then
		for i, egg in eggs do
			local ok = pcall(egg.Update, egg, dt)
			if not ok then
				table.remove(eggs, i)
				break
			end
		end
	end
end

return NestDress
