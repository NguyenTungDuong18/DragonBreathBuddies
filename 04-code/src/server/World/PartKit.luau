--!strict
-- PartKit: tạo nhanh khối, đĩa, bóng, trụ cho các file dựng cảnh.
local PartKit = {}
local FONT = Font.fromEnum(Enum.Font.Nunito) -- Nunito có đủ dấu tiếng Việt
FONT.Weight = Enum.FontWeight.ExtraBold

-- Bảng màu chung của thế giới: ba tông, ấm, hợp mặt trống đồng và biển ngọc
PartKit.COLOR = {
	Bronze = Color3.fromRGB(232, 180, 106),
	BronzeLight = Color3.fromRGB(250, 214, 150),
	BronzeDark = Color3.fromRGB(168, 110, 68),
	BronzeInk = Color3.fromRGB(92, 56, 44),
	Stone = Color3.fromRGB(232, 220, 198),
	StoneMid = Color3.fromRGB(200, 188, 170),
	StoneDark = Color3.fromRGB(150, 140, 136),
	Brick = Color3.fromRGB(204, 118, 84), -- gạch Bát Tràng
	BrickDark = Color3.fromRGB(170, 88, 68),
	Lacquer = Color3.fromRGB(196, 52, 44), -- sơn son
	LacquerDark = Color3.fromRGB(140, 34, 40),
	Gilt = Color3.fromRGB(255, 200, 88), -- thếp vàng
	Cream = Color3.fromRGB(255, 240, 210),
	Wood = Color3.fromRGB(158, 102, 64),
	WoodDark = Color3.fromRGB(104, 66, 46),
	WoodLight = Color3.fromRGB(214, 164, 106),
	Jade = Color3.fromRGB(94, 188, 156),
	JadeDark = Color3.fromRGB(44, 128, 118),
	Pond = Color3.fromRGB(62, 168, 170),
	Grass = Color3.fromRGB(128, 196, 96),
	GrassDark = Color3.fromRGB(86, 156, 84),
	Straw = Color3.fromRGB(240, 206, 120),
	Glow = Color3.fromRGB(255, 206, 120),
}

function PartKit.part(parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3, className: string?): BasePart
	local p = Instance.new((className or "Part") :: any) :: BasePart
	p.Name = name
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = Enum.Material.SmoothPlastic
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

-- Khối bầu dục
function PartKit.blob(parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3): BasePart
	local p = PartKit.part(parent, name, size, cf, color)
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Sphere
	mesh.Parent = p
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
