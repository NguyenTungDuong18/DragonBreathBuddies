--!strict
-- YardBuilder: Quảng trường Trống Đồng. Server dựng khối đứng được và va chạm;
-- mái cong, phù điêu Đông Sơn, đèn lồng, sen là mesh do client đặt lên (src/client/World/SceneList.luau).
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local Workspace = game:GetService("Workspace")

local LightRig = require(ReplicatedStorage.DBB.LightRig)
local WorldLayout = require(ReplicatedStorage.DBB.WorldLayout)
local YardLayout = require(ReplicatedStorage.DBB.YardLayout)
local PartKit = require(ServerScriptService.DBB.World.PartKit)

local YardBuilder = {}

local C = PartKit.COLOR
local part, disc, post, ball, decor, solid, glow = PartKit.part, PartKit.disc, PartKit.post, PartKit.ball, PartKit.decor, PartKit.solid, PartKit.glow
local Plaza = WorldLayout.Plaza
local SEA = WorldLayout.SeaLevel
local APRON = -0.5 -- mặt sân gạch, thấp hơn mặt trống nửa stud

-- Sàn chỉ là đĩa va chạm; gạch, vành đá, hoa văn mặt trống là hai mesh YardPlaza, YardDrum nằm sát ngay trên (YardDress)
local function floor(yard: Instance)
	for i = 1, 4 do -- bậc tròn quanh sân để bơi xong leo lên được
		disc(yard, "Bac" .. i, Plaza.Radius + i * 2, APRON - i * 0.9, 9, if i % 2 == 0 then C.StoneMid else C.StoneDark)
	end
	disc(yard, "SanDa", Plaza.Radius, APRON, 12, C.Stone)
	-- Mặt trống: năm tầng, thấp hơn mesh 0,07 (bảng TIER trong art/yard/build_yard.py)
	for i, tier in { { Plaza.DrumRadius + 1.4, 0 }, { 53.2, 3 }, { 43.2, 5 }, { 34.2, 7 }, { 19.6, 9 } } do
		disc(yard, "Vanh" .. i, tier[1], Plaza.DrumTop0 + tier[2] * Plaza.DrumStep, if i == 1 then 10 else 0.6, if i % 2 == 0 then C.Bronze else C.BronzeDark)
	end
end

-- Bốn đôi cột đình: server giữ va chạm và câu đối; cột rồng, đấu củng, xà chạm là mesh YardPortal cùng chỗ
local function portals(yard: Instance)
	local p = YardLayout.Portal
	local model = Instance.new("Model")
	model.Name = "CotDinh"
	for i, deg in p.anglesDeg do
		local a = math.rad(deg)
		local at = CFrame.new(math.sin(a) * p.radius, APRON, math.cos(a) * p.radius) * CFrame.Angles(0, a + math.pi, 0) -- +Z về giữa trống
		for _, side in { -1, 1 } do
			local foot = at * CFrame.new(side * p.halfSpan, 0, 0)
			solid(part(model, "ChanTang", Vector3.new(5.4, 1.4, 5.4), foot * CFrame.new(0, 0.7, 0), C.Stone))
			solid(post(model, "Cot", p.columnRadius, p.beamY, foot, C.Lacquer))
			-- vế phải treo bên phải người đứng giữa trống nhìn ra: phía -X của đôi cột
			local scroll = decor(part(model, "CauDoi", Vector3.new(2.8, 11, 0.3), at * CFrame.new(side * p.scrollX, p.beamY - 6.4, 0), C.LacquerDark))
			for _, y in { -5.7, 5.7 } do
				decor(part(model, "TrucCauDoi", Vector3.new(3.4, 0.45, 0.6), scroll.CFrame * CFrame.new(0, y, 0), C.Gilt))
			end
			local words = string.gsub(p.couplets[i][if side < 0 then 1 else 2], " ", "\n")
			for _, face in { Enum.NormalId.Front, Enum.NormalId.Back } do
				PartKit.text(scroll, face, words, C.Gilt, C.BronzeInk)
			end
		end
		solid(part(model, "Xa", Vector3.new(p.beamHalf * 2, 5, 3), at * CFrame.new(0, p.beamY + 2.5, 0), C.Lacquer))
	end
	PartKit.pack(model)
	model.Parent = yard
end

-- Tam quan: bệ cao, ba ô cửa, hai tầng mái. Hình là mesh YardTamQuan, YardDragonPillar, WorldGateTop (SceneList), ở đây chỉ va chạm, thềm và biển tên.
-- Phần trên bệ phóng Gate.scale lần quanh tâm mặt bệ.
local function gate(yard: Instance): Model
	local g = Plaza.Gate
	local k = g.scale
	local model = Instance.new("Model")
	model.Name = "TamQuan"
	local at = CFrame.new(g.x, 0, g.z)
	-- x, y, z, cỡ tính theo mesh gốc, y từ mặt bệ
	local function wall(name: string, x: number, y: number, z: number, sx: number, sy: number, sz: number)
		solid(part(model, name, Vector3.new(sx, sy, sz) * k, at * CFrame.new(x * k, g.base + y * k, z * k), C.Stone))
	end
	wall("Be", 0, -4.5, 0, 74, 9, 17)
	for _, side in { -1, 1 } do
		for _, z in { -4.4, 4.4 } do
			wall("CotCai", side * 14.7, 14, z, 3.6, 28, 3.6)
			wall("CotQuan", side * 28, 8, z, 2.6, 16, 2.6)
		end
		wall("Tuong", side * 18.4, 7.5, 0, 3.8, 15, 9.4)
		wall("MaiBen", side * 23.5, 18.4, 0, 19, 7, 14)
		wall("TruBieu", side * 34.4, 14, 0, 4.2, 28, 4.2)
	end
	wall("XaChinh", 0, 28.5, 0, 38, 5, 14)
	wall("ThanTren", 0, 35.6, 0, 24, 10, 8)
	wall("MaiTren", 0, 42.8, 0, 28, 5, 14)
	-- Thềm rồng phía sân (Nam) và bậc xuống bến (Bắc)
	local edge = 8.5 * k
	for i = 1, 5 do
		part(model, "ThemNam", Vector3.new(30, 5, 1.7), at * CFrame.new(0, g.base - i * 0.9 - 2.5, edge + (i - 0.5) * 1.7), if i % 2 == 0 then C.Stone else C.StoneMid)
	end
	for i = 1, 6 do
		part(model, "ThemBac", Vector3.new(30, 6, 1.7), at * CFrame.new(0, g.base - i * 0.95 - 3, -edge - (i - 0.5) * 1.7), if i % 2 == 0 then C.Stone else C.StoneMid)
	end
	part(model, "Ben", Vector3.new(36, 1, 14), at * CFrame.new(0, -2.2, -edge - 16.9), C.Wood)
	for _, x in { -17, 17 } do
		for _, z in { -11, -23 } do
			post(model, "CocBen", 0.8, 9, at * CFrame.new(x, -8, z - edge), C.Wood)
		end
	end
	PartKit.pack(model)
	-- Biển tên hai mặt
	for _, side in { -1, 1 } do
		local board = part(model, "BienTen", Vector3.new(17, 3.4, 0.6) * k, at * CFrame.new(0, g.base + 27.4 * k, side * 5.9 * k) * CFrame.Angles(0, if side > 0 then math.pi else 0, 0), C.JadeDark)
		PartKit.text(board, Enum.NormalId.Front, if side > 0 then "SÂN TRỐNG ĐỒNG" else "ĐẤT RỒNG TIÊN", C.Gilt, C.BronzeInk)
	end
	model.Parent = yard
	return model
end

-- Đồng hồ sự kiện Rồng Mẹ: mặt trống đồng treo trên Tam quan, hai mặt.
-- Attribute "Enabled" = false: hiện "sắp ra mắt". Mốc 6 bật lên và đặt "NextEventAt" (giây Unix) thì client tự đếm ngược.
local function clock(yard: Instance)
	local g = Plaza.Gate
	local model = Instance.new("Model")
	model.Name = "DongHoRongMe"
	model:SetAttribute("Enabled", false)
	model:SetAttribute("NextEventAt", 0)
	local k = g.scale
	local y = g.base + (g.openHeight + 9.8) * k
	for _, side in { -1, 1 } do
		local face = CFrame.new(g.x, y, g.z + side * 4 * k) * CFrame.Angles(0, if side > 0 then math.pi else 0, 0)
		for i, ring in { { 4.7, C.BronzeInk }, { 4.4, C.Bronze }, { 3.5, C.BronzeDark }, { 3.2, C.Cream } } :: { { any } } do
			local plate = part(model, "Mat" .. i, Vector3.new(0.4, ring[1] * 2 * k, ring[1] * 2 * k), face * CFrame.new(0, 0, -i * 0.12) * CFrame.Angles(0, math.pi / 2, 0), ring[2]) :: Part
			plate.Shape = Enum.PartType.Cylinder
		end
		local sign = decor(part(model, "Chu", Vector3.new(6 * k, 3.6 * k, 0.1), face * CFrame.new(0, 0, -0.75), C.Cream))
		sign.Transparency = 1
		PartKit.text(sign, Enum.NormalId.Front, "RỒNG MẸ\nđang say ngủ", C.LacquerDark, C.Cream)
	end
	PartKit.pack(model)
	model.Parent = yard
end

-- Hồ sen và Chùa Trứng trên đài sen; mái, cánh sen, lan can là mesh YardShrine
local function shrine(yard: Instance): CFrame
	local s = Plaza.Shrine
	local model = Instance.new("Model")
	model.Name = "ChuaTrung"
	local at = CFrame.new(s.x, APRON, s.z) * CFrame.Angles(0, math.atan2(-s.x, -s.z), 0) -- +Z hướng về giữa sân
	disc(model, "BoHo", s.radius + 1.6, APRON + 0.9, 8, C.Stone, at.Position)
	disc(model, "GoHo", s.radius + 0.4, APRON + 1.3, 7, C.StoneDark, at.Position)
	disc(model, "NuocHo", s.radius - 0.8, APRON + 1.36, 5, C.Pond, at.Position)
	local floorY = YardLayout.ShrineFloor
	solid(post(model, "TruDa", 2.4, 9.6, at, C.Stone))
	part(model, "SanChua", Vector3.new(15.8, 0.8, 15.8), at * CFrame.new(0, floorY - 0.41, 0), C.Wood)
	for _, x in { -1, 1 } do
		for _, z in { -1, 1 } do
			solid(post(model, "Cot", 0.75, 9, at * CFrame.new(x * 6.4, floorY, z * 6.4), C.Lacquer))
		end
		solid(part(model, "LanCan", Vector3.new(0.5, 2.4, 15.4), at * CFrame.new(x * 7.6, floorY + 1.2, 0), C.Lacquer))
		solid(part(model, "LanCanTruoc", Vector3.new(4.7, 2.4, 0.5), at * CFrame.new(x * 5.25, floorY + 1.2, 7.6), C.Lacquer))
	end
	solid(part(model, "VachSau", Vector3.new(13, 8.4, 0.6), at * CFrame.new(0, floorY + 4.2, -6), C.Cream))
	solid(part(model, "Mai", Vector3.new(21, 5, 21), at * CFrame.new(0, 21.6, 0), C.Brick))
	solid(part(model, "MaiTren", Vector3.new(14, 6, 14), at * CFrame.new(0, 28, 0), C.Brick))
	-- Cầu thang từ sân lên chùa: 14 bậc thấp hơn 0,8 để đi bộ lên thẳng
	local steps = 14
	for i = 1, steps do
		local t = (i - 0.5) / steps
		part(model, "Bac", Vector3.new(5.4, 0.8, 0.95), at * CFrame.new(0, floorY - 0.4 - (floorY - 0.4) * t, 8 + 11.6 * t), if i % 2 == 0 then C.Wood else C.WoodLight)
	end
	for _, x in { -2.9, 2.9 } do
		local rail = CFrame.lookAt((at * CFrame.new(x, floorY + 0.8, 8)).Position, (at * CFrame.new(x, 1, 19.6)).Position)
		solid(part(model, "ChanTayVin", Vector3.new(0.4, 3, 15.4), rail * CFrame.new(0, 0, -7.7), C.Lacquer))
	end
	-- Ba bệ trứng Đồng, Bạc, Vàng: mesh cùng chỗ (YardDress)
	for kind, v in YardLayout.EggStands do
		solid(post(model, "BeTrung" .. kind, 2.2, 2.7, at * CFrame.new(v[1], v[2], v[3]), C.StoneMid))
		if kind ~= "Gold" then
			post(model, "ChanBe" .. kind, 2.8, v[2] + 1, at * CFrame.new(v[1], -1, v[3]), C.StoneDark)
		end
	end
	PartKit.pack(model)
	model.Parent = yard
	local stand = (at * CFrame.new(0, 0, s.radius + 6.5)).Position
	stand = Vector3.new(stand.X, 0.2, stand.Z)
	return CFrame.lookAt(stand, Vector3.new(s.x, 0.2, s.z))
end

-- Nhà bia kiểu Văn Miếu: bia đá trên lưng rùa, là chỗ mở Sổ Tay Rồng
local function handbook(yard: Instance): CFrame
	local s = Plaza.Handbook
	local model = Instance.new("Model")
	model.Name = "NhaBia"
	local at = CFrame.new(s.x, APRON, s.z) * CFrame.Angles(0, math.atan2(-s.x, -s.z), 0)
	disc(model, "Nen2", s.radius + 1.8, APRON + 0.7, 8, C.StoneDark, at.Position)
	disc(model, "Nen1", s.radius, APRON + 1.4, 8, C.Stone, at.Position)
	part(model, "NenGach", Vector3.new(16, 0.3, 16), at * CFrame.new(0, 1.5, 0), C.Brick)
	for _, x in { -1, 1 } do
		for _, z in { -1, 1 } do
			post(model, "ChanCot", 1.2, 1, at * CFrame.new(x * 6.6, 1.4, z * 6.6), C.StoneDark)
			post(model, "Cot", 0.85, 12, at * CFrame.new(x * 6.6, 1.4, z * 6.6), C.Lacquer)
		end
		part(model, "XaDoc", Vector3.new(1.2, 1.4, 14.6), at * CFrame.new(x * 6.6, 13.2, 0), C.LacquerDark)
	end
	for _, z in { -1, 1 } do
		part(model, "XaNgang", Vector3.new(14.6, 1.4, 1.2), at * CFrame.new(0, 13.2, z * 6.6), C.LacquerDark)
	end
	solid(part(model, "Mai", Vector3.new(19, 5, 19), at * CFrame.new(0, 16.6, 0), C.Brick))
	solid(part(model, "Rua", Vector3.new(7, 3, 10), at * CFrame.new(0, 3, 0), C.StoneMid))
	local stele = part(model, "Bia", Vector3.new(5.6, 7.4, 1), at * CFrame.new(0, 8, -0.4), C.StoneMid)
	PartKit.text(stele, Enum.NormalId.Back, "SỔ TAY\nRỒNG", C.Gilt, C.BronzeInk)
	PartKit.pack(model)
	model.Parent = yard
	local stand = (at * CFrame.new(0, 0, s.radius + 5)).Position
	stand = Vector3.new(stand.X, 0.2, stand.Z)
	return CFrame.lookAt(stand, Vector3.new(s.x, 0.2, s.z))
end

local function garden(root: Instance)
	local yard = Instance.new("Model")
	yard.Name = "Vuon"
	local b = Plaza.Banyan
	disc(yard, "BonDa", 8, APRON + 1.2, 6, C.Stone, Vector3.new(b.x, 0, b.z))
	disc(yard, "BonDat", 7, APRON + 1.3, 5, C.Grass, Vector3.new(b.x, 0, b.z))
	solid(post(yard, "ThanDa", 3, 16, CFrame.new(b.x, APRON, b.z), C.Wood))
	for _, p in Plaza.Ponds do
		disc(yard, "BoAo", p.radius, APRON + 0.8, 4, C.Stone, Vector3.new(p.x, 0, p.z))
		disc(yard, "NuocAo", p.radius - 1, APRON + 0.86, 3, C.Pond, Vector3.new(p.x, 0, p.z))
	end
	for _, p in Plaza.Braziers do
		local foot = CFrame.new(p.x, APRON, p.z)
		post(yard, "ChanLu", 1.7, 0.8, foot, C.StoneDark)
		solid(post(yard, "Lu", 1.6, 4, foot, C.Bronze))
	end
	PartKit.pack(yard)
	yard.Parent = root
end

-- Đầu cầu Nam: bậc lên cầu đá và hai bệ trống đồng đứng
local function bridgehead(root: Instance)
	local yard = Instance.new("Model")
	yard.Name = "DauCauNam"
	local b = Plaza.Bridgehead
	part(yard, "ThemCau", Vector3.new(18, 1, 14), CFrame.new(b.x, -0.44, b.z), C.Stone)
	for _, m in Plaza.Monuments do
		disc(yard, "BeTrongDong", 27, 0, 6, C.StoneDark, Vector3.new(m.x, 0, m.z))
		disc(yard, "BeTrongVien", 25, 0.05, 6, C.Stone, Vector3.new(m.x, 0, m.z))
	end
	PartKit.pack(yard)
	yard.Parent = root
end

-- Biển chỉ đường cạnh chỗ xuất phát: mỗi thanh gỗ chỉ đúng hướng một cảnh đẹp
local function signpost(yard: Instance)
	local foot = Vector3.new(24, 0, 92) -- sát mép sân phía Nam: không che tầm nhìn xuống mặt trống
	local model = Instance.new("Model")
	model.Name = "BienChiDuong"
	disc(model, "ChanBien", 1.5, 0.7, 1, C.StoneDark, foot)
	post(model, "CotBien", 0.45, 17.5, CFrame.new(foot), C.WoodDark)
	glow(ball(model, "Den", 1.3, foot + Vector3.new(0, 18, 0), C.Glow))
	local row = 0
	for _, key in { "Cave", "Mother", "Temple", "EggShrine", "HoaLu", "Village", "Terraces", "Cham", "Cape" } do
		for _, place in WorldLayout.Places do
			if place.key == key then
				local direction = Vector3.new(place.x - foot.X, 0, place.z - foot.Z).Unit
				local at = foot + Vector3.new(0, 16.4 - row * 1.75, 0) + direction * 2.6
				local plank = part(model, "Thanh", Vector3.new(0.4, 1.5, 6.4), CFrame.lookAt(at, at + direction), if row % 2 == 0 then C.WoodLight else C.Straw)
				for _, face in { Enum.NormalId.Left, Enum.NormalId.Right } do
					PartKit.text(plank, face, if face == Enum.NormalId.Right then place.vi .. " →" else "← " .. place.vi, C.BronzeInk, C.Cream)
				end
				row += 1
			end
		end
	end
	model.Parent = yard
end

-- Dựng các vật trong Lighting theo shared/LightRig; từ đó client (World/LightRig) pha sắc theo chỗ đứng
local function lighting()
	local look = LightRig.Looks.Sanh
	local function rgb(c: { number }): Color3
		return Color3.fromRGB(c[1], c[2], c[3])
	end
	Lighting.ClockTime = LightRig.Clock
	Lighting.GeographicLatitude = LightRig.Latitude
	Lighting.Brightness = look.brightness
	Lighting.Ambient = rgb(look.ambient)
	Lighting.OutdoorAmbient = rgb(look.outdoor)
	Lighting.EnvironmentDiffuseScale = look.diffuse
	Lighting.EnvironmentSpecularScale = LightRig.Specular
	Lighting.ExposureCompensation = look.exposure
	Lighting.ShadowSoftness = LightRig.ShadowSoftness
	Lighting.GlobalShadows = true

	local atmosphere = Instance.new("Atmosphere")
	atmosphere.Density = look.density
	atmosphere.Offset = look.offset
	atmosphere.Color = rgb(look.air)
	atmosphere.Decay = rgb(look.decay)
	atmosphere.Glare = look.glare
	atmosphere.Haze = look.haze
	atmosphere.Parent = Lighting

	local correction = Instance.new("ColorCorrectionEffect")
	correction.Saturation = look.saturation
	correction.Contrast = look.contrast
	correction.TintColor = rgb(look.tint)
	correction.Parent = Lighting

	local bloom = Instance.new("BloomEffect")
	bloom.Intensity = look.bloom
	bloom.Size = LightRig.Bloom.size
	bloom.Threshold = LightRig.Bloom.threshold
	bloom.Parent = Lighting

	local rays = Instance.new("SunRaysEffect")
	rays.Intensity = look.rays
	rays.Spread = 0.8
	rays.Parent = Lighting

	local focus = Instance.new("DepthOfFieldEffect")
	focus.FocusDistance = LightRig.Focus.distance
	focus.InFocusRadius = LightRig.Focus.radius
	focus.NearIntensity = 0
	focus.FarIntensity = look.far
	focus.Parent = Lighting

	local clouds = Instance.new("Clouds")
	clouds.Cover = 0.6
	clouds.Density = 0.45
	clouds.Color = Color3.fromRGB(255, 246, 232)
	clouds.Parent = Workspace.Terrain
end

export type Stands = { eggStand: CFrame, handbook: CFrame }
YardBuilder.stands = nil :: Stands?

-- Dựng toàn bộ, trả về sân và chỗ xuất hiện
function YardBuilder.build(): (Model, SpawnLocation)
	local yard = Instance.new("Model")
	yard.Name = "DBBYard"
	yard.ModelStreamingMode = Enum.ModelStreamingMode.Persistent -- client luôn thấy đủ sân

	-- Sàn và chỗ xuất hiện dựng trước tiên, trong cùng một khung hình: người chơi không bao giờ rơi
	floor(yard)
	local spawnLocation = Instance.new("SpawnLocation")
	spawnLocation.Name = "Spawn"
	disc(yard, "SanXuatPhat", 4.5, 0.66, 0.4, C.BronzeDark, Vector3.new(Plaza.Spawn.x, 0, Plaza.Spawn.z))
	spawnLocation.Size = Vector3.new(6, 0.2, 6)
	spawnLocation.CFrame = CFrame.new(Plaza.Spawn.x, Plaza.Spawn.y, Plaza.Spawn.z) -- nhìn về -Z (giữa sân, cổng, Động Ngọc)
	spawnLocation.Transparency = 1
	spawnLocation.Anchored = true
	spawnLocation.Neutral = true
	spawnLocation.Duration = 0
	spawnLocation.Parent = yard
	yard.Parent = Workspace

	part(yard, "DayBien", Vector3.new(3600, 4, 3600), CFrame.new(0, SEA - 11, 0), Color3.fromRGB(36, 84, 80))
	lighting()
	portals(yard)
	gate(yard)
	clock(yard)
	YardBuilder.stands = { eggStand = shrine(yard), handbook = handbook(yard) }
	garden(yard)
	bridgehead(yard)
	signpost(yard)
	yard:SetAttribute("DuelRadius", Plaza.DuelRadius) -- vòng sao giữa trống dành cho Đấu Hơi Thở

	return yard, spawnLocation
end

return YardBuilder
