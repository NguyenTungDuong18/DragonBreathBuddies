--!strict
-- NestDress: lụa cờ gợn gió, huy hiệu hệ và cấp của 16 chuồng, cổng tre ở sảnh, mặt đồng hồ Rồng Mẹ.
-- Đọc attribute "Element", "Level" mà NestKit đặt trên từng chuồng.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local WorldLayout = require(ReplicatedStorage.DBB.WorldLayout)
local Scenery = require(script.Parent.Scenery)
local SceneList = require(script.Parent.SceneList)
local YardLayout = require(ReplicatedStorage.DBB.YardLayout)

local NestDress = {}

type Flag = { silk: MeshPart, bones: { Bone }, position: Vector3, phase: number }
type Nest = { model: Instance, element: any, level: number, emblem: MeshPart?, flags: { Flag }, frame: CFrame }
local nests: { [number]: Nest } = {}
local props: { [number]: { Scenery.Prop } } = {} -- mesh theo cấp của từng chuồng (YardDress)
local scanIn = 0
local REACH, SEEN = 150, 420 -- cờ gợn trong REACH, xa hơn SEEN thì gỡ khỏi cảnh
-- Màu cờ từng hệ; chuồng trống thì cờ vàng đất
local BANNER: { [string]: Color3 } = {
	Fire = Color3.fromRGB(178, 54, 38),
	Ice = Color3.fromRGB(104, 168, 200),
	Storm = Color3.fromRGB(88, 64, 152),
	Wind = Color3.fromRGB(44, 134, 124),
}
local EMPTY = Color3.fromRGB(176, 122, 62)
local clockLabels: { TextLabel } = {}
local clockModel: Instance? = nil

-- Hai lá cờ lụa hai bên cổng (cột cờ nằm trong mesh YardIsle)
local function silkFor(frame: CFrame, side: number, index: number): Flag?
	local original = Scenery.original("WorldBanner")
	if not original then
		return nil
	end
	local silk = original:Clone()
	silk.Name = "LuaCo"
	silk.Color = EMPTY
	silk.CastShadow = false
	local top = frame * CFrame.new(side * 12.7, 16, 36.2)
	silk:PivotTo(top)
	local bones: { Bone } = {}
	for i = 1, 3 do
		local bone = silk:FindFirstChild("B" .. i, true)
		if bone and bone:IsA("Bone") then
			table.insert(bones, bone)
		end
	end
	return { silk = silk, bones = bones, position = top.Position, phase = index * 1.3 }
end

-- Món không thuộc cấp hiện tại có tầm nhìn 0 nên Scenery không dựng
local function setLevel(index: number, level: number)
	for _, prop in props[index] or {} do
		local item = prop.item
		prop.range = if level >= (item.lo :: number) and level <= (item.hi :: number) then item.range else 0
	end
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
				local new: Nest = { model = model, element = nil, level = 1, emblem = nil, flags = {}, frame = SceneList.nestFrame(info) }
				nests[info.index] = new
				nest = new
			end
		end
		if nest then
			if #nest.flags == 0 then
				for _, side in { -1, 1 } do
					local flag = silkFor(nest.frame, side, info.index)
					if flag then
						table.insert(nest.flags, flag)
					end
				end
			end
			local level = nest.model:GetAttribute("Level")
			if type(level) == "number" and level ~= nest.level then
				nest.level = level
				setLevel(info.index, level)
				Scenery.configure({}) -- lọc lại danh sách ngay, không chờ người chơi đi sang ô khác
			end
			local element = nest.model:GetAttribute("Element")
			for _, flag in nest.flags do -- mỗi lượt: lụa có thể dựng xong sau khi chuồng đã có chủ
				flag.silk.Color = BANNER[tostring(element)] or EMPTY
			end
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
					emblem:PivotTo(nest.frame * CFrame.new(0, 11.9, WorldLayout.NestPlan.GateZ))
					emblem.Parent = nest.model
					nest.emblem = emblem
				end
			end
		end
	end
end

-- Gọi một lần sau Scenery.build: chuồng nào cũng hiện cấp 1 trước, scan chỉnh lại theo server; dựng cổng tre đi Bìa Rừng.
function NestDress.build()
	for _, prop in Scenery.all() do
		local index = prop.item.nest
		if index then
			props[index] = props[index] or {}
			table.insert(props[index], prop)
		end
	end
	for index in props do
		setLevel(index, 1)
	end
	Scenery.configure({}) -- lọc lại danh sách ngay, không chờ người chơi đi sang ô khác
	local g = YardLayout.ForestGate
	local at = CFrame.lookAt(Vector3.new(g.x, -0.5, g.z), Vector3.new(0, -0.5, 0))
	local module = script.Parent:FindFirstChild("BamGate")
	local ok, err = pcall(function()
		(require :: any)(module).new("Plaza", at, Workspace, { target = g.target, label = { vi = "Rừng Tre", en = "Bamboo Forest" } })
	end)
	if not ok then
		warn("[DBB] Cổng tre ở sảnh: " .. tostring(err))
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
			local far = (flag.position - eye).Magnitude
			local home = if far < SEEN then nest.model else nil
			if flag.silk.Parent ~= home then
				flag.silk.Parent = home
			end
			if far < REACH then
				for k, bone in flag.bones do
					local wave = math.sin(clock * 2.4 + flag.phase - k * 0.9)
					bone.Transform = CFrame.Angles(0.16 * wave * (0.5 + k * 0.3), 0.08 * wave, 0)
				end
			end
		end
	end
end

return NestDress
