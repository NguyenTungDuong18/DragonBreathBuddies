--!strict
-- PartKit: tạo nhanh khối, đĩa, bóng, trụ cho các file dựng cảnh.
local PartKit = {}
local FONT = Font.fromEnum(Enum.Font.Nunito) -- Nunito có đủ dấu tiếng Việt
FONT.Weight = Enum.FontWeight.ExtraBold

-- Bảng màu chung của thế giới và vật liệu đi kèm: đồng cũ, đá rêu, gỗ ẩm, sơn son bạc màu
local METAL, SLATE, WOOD, PLANKS = Enum.Material.Metal, Enum.Material.Slate, Enum.Material.Wood, Enum.Material.WoodPlanks
local PALETTE: { [string]: { any } } = {
	Bronze = { Color3.fromRGB(168, 130, 78), METAL },
	BronzeLight = { Color3.fromRGB(196, 160, 104), METAL },
	BronzeDark = { Color3.fromRGB(112, 82, 54), METAL },
	BronzeInk = { Color3.fromRGB(58, 48, 40), METAL },
	Stone = { Color3.fromRGB(168, 164, 152), SLATE },
	StoneMid = { Color3.fromRGB(142, 138, 128), SLATE },
	StoneDark = { Color3.fromRGB(104, 104, 98), SLATE },
	Brick = { Color3.fromRGB(150, 94, 70), Enum.Material.Brick }, -- gạch Bát Tràng
	BrickDark = { Color3.fromRGB(118, 70, 54), Enum.Material.Brick },
	Lacquer = { Color3.fromRGB(146, 42, 34), WOOD }, -- sơn son
	LacquerDark = { Color3.fromRGB(98, 28, 28), WOOD },
	Gilt = { Color3.fromRGB(206, 160, 78), METAL }, -- thếp vàng
	Cream = { Color3.fromRGB(206, 190, 158), Enum.Material.Plaster },
	Wood = { Color3.fromRGB(116, 80, 54), PLANKS },
	WoodDark = { Color3.fromRGB(76, 54, 40), WOOD },
	WoodLight = { Color3.fromRGB(146, 110, 74), PLANKS },
	Jade = { Color3.fromRGB(78, 134, 116), SLATE },
	JadeDark = { Color3.fromRGB(38, 88, 80), SLATE },
	Pond = { Color3.fromRGB(44, 84, 82), Enum.Material.Glass },
	Grass = { Color3.fromRGB(96, 116, 64), Enum.Material.Grass },
	GrassDark = { Color3.fromRGB(72, 94, 54), Enum.Material.Grass },
	Straw = { Color3.fromRGB(176, 148, 88), WOOD },
	Glow = { Color3.fromRGB(255, 190, 104), Enum.Material.SmoothPlastic },
}
PartKit.COLOR = {} :: { [string]: Color3 }
local materialOf: { [string]: Enum.Material } = {} -- khối tô màu nào thì mang vật liệu của màu đó
for name, v in PALETTE do
	PartKit.COLOR[name] = v[1]
	materialOf[v[1]:ToHex()] = v[2]
end

function PartKit.part(parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3, className: string?): BasePart
	local p = Instance.new((className or "Part") :: any) :: BasePart
	p.Name = name
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = materialOf[color:ToHex()] or Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Anchored = true
	p.Parent = parent
	return p
end

-- Đĩa tròn nằm ngang, topY là cao độ mặt trên
function PartKit.disc(parent: Instance, name: string, radius: number, topY: number, height: number, color: Color3, center: Vector3?): BasePart
	local c = center or Vector3.zero
	local cf = CFrame.new(c.X, topY - height / 2, c.Z) * CFrame.Angles(0, 0, math.pi / 2)
	local p = PartKit.part(parent, name, Vector3.new(height, radius * 2, radius * 2), cf, color) :: Part
	p.Shape = Enum.PartType.Cylinder
	p.CastShadow = false -- đĩa nằm sát đất, đổ bóng chỉ tốn lệnh vẽ
	return p
end

-- Trụ tròn đứng, foot là tâm chân cột trong hệ tọa độ bất kỳ
function PartKit.post(parent: Instance, name: string, radius: number, height: number, foot: CFrame, color: Color3): BasePart
	local cf = foot * CFrame.new(0, height / 2, 0) * CFrame.Angles(0, 0, math.pi / 2)
	local p = PartKit.part(parent, name, Vector3.new(height, radius * 2, radius * 2), cf, color) :: Part
	p.Shape = Enum.PartType.Cylinder
	return p
end

function PartKit.ball(parent: Instance, name: string, diameter: number, at: Vector3, color: Color3): BasePart
	local p = PartKit.part(parent, name, Vector3.one * diameter, CFrame.new(at), color) :: Part
	p.Shape = Enum.PartType.Ball
	return p
end

-- Chỉ để nhìn: không va chạm, không chặn tia dò mặt đất
function PartKit.decor(p: BasePart): BasePart
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	return p
end

-- Khối va chạm vô hình: client dựng mesh đẹp ngay tại đó
function PartKit.solid(p: BasePart): BasePart
	p.Transparency = 1
	p.CastShadow = false
	p.CanTouch = false
	return p
end

function PartKit.glow(p: BasePart): BasePart
	p.Material = Enum.Material.Neon
	p.CastShadow = false
	return p
end

-- Gộp nhiều khối đứng yên cùng vật liệu thành MỘT khối ghép (UnionAsync), chạy nền; màu và va chạm từng khối giữ nguyên.
-- key, frame: nhóm giống hệt nhau (16 chuồng) chỉ ghép một lần rồi nhân bản theo frame. Máy không ghép được thì giữ khối rời.
local shared: { [string]: any } = {} -- { made, at }, hoặc false khi đang ghép
local warned = false
PartKit.saved = 0 -- số khối bớt được khi ghép xong hết (bài kiểm tra đọc)
function PartKit.merge(name: string, parts: { BasePart }, key: string?, frame: CFrame?)
	local first, share = parts[1], key or ""
	if #parts < 2 then
		return
	end
	PartKit.saved += #parts - 1
	task.spawn(function()
		while key and shared[share] == false do
			task.wait()
		end
		local known = if key then shared[share] else nil
		local made: any = nil
		if known and frame then
			made = known.made:Clone()
			made.CFrame = frame * known.at
		else
			if key then
				shared[share] = false
			end
			for _ = 1, 600 do -- UnionAsync đòi khối đã nằm trong Workspace; nhóm được gắn vào cảnh sau khi dựng xong
				if first:IsDescendantOf(game:GetService("Workspace")) then
					break
				end
				task.wait()
			end
			local ok, result = pcall(function()
				return (first :: any):UnionAsync(table.move(parts, 2, #parts, 1, {}), Enum.CollisionFidelity.PreciseConvexDecomposition, Enum.RenderFidelity.Automatic)
			end)
			if key then
				shared[share] = nil
			end
			if not ok then
				if not warned then
					warned = true
					print("[DBB] Không ghép được khối " .. name .. ": " .. tostring(result))
				end
				return
			end
			made = result
			made.Name = name
			made.Anchored = true
			made.UsePartColor = false
			made.Material, made.Transparency, made.CastShadow = first.Material, first.Transparency, first.CastShadow
			made.CanCollide, made.CanQuery, made.CanTouch = first.CanCollide, first.CanQuery, false
			if key and frame then
				shared[share] = { made = made:Clone(), at = frame:ToObjectSpace(made.CFrame) }
			end
		end
		if first.Parent then
			for _, tag in first:GetTags() do
				made:AddTag(tag)
			end
			made.Parent = first.Parent
			for _, p in parts do
				p:Destroy()
			end
		else
			made:Destroy() -- nhóm đã bị gỡ (đổi cấp chuồng) trong lúc ghép
		end
	end)
end

-- Ghép mọi khối trơn (không mang chữ, đèn, điểm gắn) ngay dưới `parent` theo từng nhóm cùng vật liệu, độ trong và va chạm
function PartKit.pack(parent: Instance)
	local groups: { [string]: { BasePart } } = {}
	local order: { string } = {}
	for _, p in parent:GetChildren() do
		if p.ClassName == "Part" and #p:GetChildren() == 0 then
			local b = p :: BasePart
			local key = if b.Transparency == 1 then `an {b.CanCollide} {b.CanQuery}` else `{b.Material} {b.Transparency} {b.CanCollide} {b.CanQuery} {b.CastShadow}`
			if not groups[key] then
				groups[key] = {}
				table.insert(order, key)
			end
			table.insert(groups[key], b)
		end
	end
	for _, key in order do
		PartKit.merge(groups[key][1].Name, groups[key])
	end
end

-- Chữ trên một mặt khối. Trả về TextLabel để đổi chữ sau.
function PartKit.text(on: BasePart, face: Enum.NormalId, content: string, color: Color3, stroke: Color3): TextLabel
	local gui = Instance.new("SurfaceGui")
	gui.Name = "Chu"
	gui.Face = face
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 40
	gui.LightInfluence = 0.4
	gui.MaxDistance = 220
	gui.Parent = on
	local label = Instance.new("TextLabel")
	label.Name = "Noi"
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(0.92, 0.86)
	label.Position = UDim2.fromScale(0.04, 0.07)
	label.FontFace = FONT
	label.TextScaled = true
	label.TextColor3 = color
	label.Text = content
	label.Parent = gui
	local line = Instance.new("UIStroke")
	line.Color = stroke
	line.Thickness = 3
	line.Parent = label
	return label
end

return PartKit
