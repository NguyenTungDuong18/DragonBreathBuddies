--!strict
-- WorldLayout: bản đồ thế giới bằng số thuần (stud). Đông = +X, Bắc = -Z, mặt biển ở y = -4.
-- Server dựng khối theo đây, client đặt cảnh theo đây, bài kiểm tra tests/world.luau soi chồng lấn cũng ở đây.
-- File thuần toán: không dùng API Roblox nên lune chạy được.
local WorldLayout = {}

export type Point = { x: number, y: number, z: number }
export type Zone = { id: string, price: number, minX: number, maxX: number, minZ: number, maxZ: number }
export type Column = { x: number, z: number, radius: number, height: number, stretch: number?, angle: number?, leanX: number?, leanZ: number? }
export type Hole = { angle: number, y: number, halfWidth: number, halfHeight: number }
export type Islet = {
	name: string,
	kind: string?, -- bỏ trống = núi đá vôi, "Dome" = bãi thấp, "Massif" = một ô của núi Động Ngọc
	x: number,
	z: number,
	reach: number, -- nửa cạnh ô vuông chứa đảo
	top: number,
	seed: number,
	columns: { Column },
	hole: Hole?,
	sand: boolean?,
}
export type Nest = { index: number, x: number, y: number, z: number, yaw: number, radius: number, outer: boolean }
export type CrystalSpot = { x: number, z: number, zone: number, islet: string?, y: number? }
export type Place = { key: string, vi: string, en: string, x: number, y: number, z: number, yaw: number }

WorldLayout.Radius = 520 -- bay ra quá thì bị gió đẩy về
WorldLayout.Ceiling = 250
WorldLayout.SeaLevel = -4

-- ===== Quảng trường Trống Đồng =====
WorldLayout.Plaza = {
	DrumRadius = 60, -- mặt trống
	Radius = 82, -- sân đá quanh mặt trống
	EdgeRadius = 90, -- mép ngoài của bậc thang xuống nước
	Spawn = { x = 0, y = 0.35, z = 20 }, -- nhìn về Bắc
	DuelRadius = 19, -- vòng giữa để dành cho Đấu Hơi Thở (mốc 6)
	-- Tam quan đứng trên bệ cao, ô giữa rộng 26 cao 26: rồng Trưởng thành bay lọt
	Gate = { x = 0, z = -78, base = 4, openWidth = 26, openHeight = 26, halfWidth = 31 },
	Shrine = { x = -50, y = 0, z = -50, radius = 15 }, -- Chùa Một Cột giữa hồ sen
	Handbook = { x = 50, y = 0, z = -50, radius = 13 }, -- bia đá trên lưng rùa
	Banyan = { x = 62, y = 0, z = 30 },
	Braziers = { { x = -19, z = -63 }, { x = 19, z = -63 }, { x = -66, z = 14 }, { x = 38, z = 64 }, { x = -38, z = 64 }, { x = 66, z = -14 } },
	Ponds = { { x = -66, z = 38, radius = 9 }, { x = 70, z = 4, radius = 7 }, { x = -72, z = -8, radius = 7 } },
}

-- ===== 16 tổ rồng: hai cánh cung Đông và Tây, chừa trống hướng Bắc (cổng) và Nam (vòm đá) =====
local INNER, OUTER, WALK = 122, 172, 147
WorldLayout.NestWalk = {
	radius = WALK,
	width = 8,
	y = 0.6,
	fromDeg = 48,
	toDeg = 142, -- tính từ hướng Bắc
	bridgeDeg = 88.6,
	bridgeFrom = 80,
}
WorldLayout.NestRadius = 18
WorldLayout.Nests = {} :: { Nest }
for i = 1, 16 do
	local side = if i % 2 == 1 then -1 else 1 -- lẻ bên Tây, chẵn bên Đông
	local slot = math.floor((i - 1) / 2)
	local outer = slot % 2 == 1
	local a = math.rad(50 + slot * 90 / 7) * side
	local r = if outer then OUTER else INNER
	local x, z = math.sin(a) * r, -math.cos(a) * r
	-- Cửa tổ quay về lối đi: tổ trong quay ra ngoài, tổ ngoài quay vào trong. yaw = 0 thì cửa ở phía +Z của tổ.
	local dx, dz = if outer then -x else x, if outer then -z else z
	WorldLayout.Nests[i] = {
		index = i,
		x = x,
		y = if outer then 3.4 else 0.6,
		z = z,
		yaw = math.atan2(dx, dz),
		radius = WorldLayout.NestRadius,
		outer = outer,
	}
end

-- ===== Rồng Mẹ ngủ cuộn tròn =====
WorldLayout.Mother = { x = 186, z = -218, radius = 66, top = 62, yaw = -0.7 }

-- ===== Đảo đá =====
-- Cột là các trụ đá hòa vào nhau (tọa độ tương đối); hole là vòm bay xuyên qua.
WorldLayout.Islets = {
	{ name = "HonDua", x = -196, z = -168, reach = 64, top = 134, seed = 3.1, columns = {
		{ x = 0, z = 0, radius = 26, height = 122, leanX = 0.05 },
		{ x = 27, z = 15, radius = 20, height = 74 },
		{ x = -22, z = 22, radius = 22, height = 46 },
		{ x = 8, z = -28, radius = 17, height = 88 },
	} },
	{ name = "VomDong", x = 306, z = -92, reach = 68, top = 92, seed = 8.7, columns = {
		{ x = 0, z = 0, radius = 26, height = 80, stretch = 1.75, angle = -0.55 },
		{ x = 34, z = 34, radius = 17, height = 50 },
	}, hole = { angle = -0.55, y = 8, halfWidth = 22, halfHeight = 40 } },
	{ name = "HonCanh", x = 272, z = 30, reach = 52, top = 96, seed = 5.4, columns = {
		{ x = 0, z = 0, radius = 21, height = 84, leanX = 0.08 },
		{ x = -12, z = 24, radius = 18, height = 52 },
	} },
	{ name = "VomNam", x = -10, z = 262, reach = 76, top = 104, seed = 14.3, columns = {
		{ x = 0, z = 0, radius = 29, height = 92, stretch = 1.8, angle = 0.1 },
		{ x = -46, z = 14, radius = 18, height = 40 },
	}, hole = { angle = 0.1, y = 10, halfWidth = 25, halfHeight = 46 } },
	{ name = "HonKiem", x = -222, z = 176, reach = 58, top = 150, seed = 17.7, columns = {
		{ x = 0, z = 0, radius = 24, height = 136, leanZ = -0.04 },
		{ x = 21, z = -18, radius = 19, height = 78 },
		{ x = -23, z = 14, radius = 18, height = 50 },
	} },
	{ name = "HonRua", x = -322, z = -34, reach = 68, top = 70, seed = 21.2, columns = {
		{ x = 0, z = 6, radius = 38, height = 42 },
		{ x = 30, z = -26, radius = 18, height = 58 },
		{ x = -30, z = 30, radius = 13, height = 26 },
	} },
	{ name = "HonCong", x = -322, z = -238, reach = 56, top = 108, seed = 25.5, columns = {
		{ x = 0, z = 0, radius = 24, height = 96, leanX = -0.06 },
		{ x = 19, z = 18, radius = 19, height = 48 },
		{ x = -20, z = 12, radius = 15, height = 66 },
	} },
	{ name = "HonMay", x = 304, z = -326, reach = 64, top = 150, seed = 31.4, columns = {
		{ x = 0, z = 0, radius = 28, height = 138 },
		{ x = -30, z = 10, radius = 21, height = 88 },
		{ x = 27, z = -14, radius = 21, height = 62 },
	} },
	-- Hòn Trống Mái: hai khối nghiêng vào nhau
	{ name = "TrongMai", x = 118, z = 372, reach = 48, top = 62, seed = 41.2, columns = {
		{ x = -17, z = 0, radius = 14, height = 52, leanX = 0.16 },
		{ x = 18, z = 2, radius = 12, height = 40, leanX = -0.2 },
	} },
	{ name = "HonBut", x = -150, z = 372, reach = 52, top = 106, seed = 44.8, columns = {
		{ x = 0, z = 0, radius = 21, height = 96 },
		{ x = 18, z = -14, radius = 16, height = 42 },
	} },
	{ name = "HonDao", x = 404, z = 116, reach = 56, top = 120, seed = 52.6, columns = {
		{ x = 0, z = 0, radius = 24, height = 108, leanZ = 0.06 },
		{ x = -20, z = -20, radius = 17, height = 58 },
		{ x = 16, z = 22, radius = 18, height = 36 },
	} },
	{ name = "HonNgu", x = -272, z = -376, reach = 52, top = 88, seed = 61.3, columns = {
		{ x = 0, z = 0, radius = 23, height = 74 },
		{ x = -17, z = -16, radius = 17, height = 50 },
	} },
	-- Bãi cát và gò cỏ thấp: chỗ đáp cho rồng
	{ name = "BaiCat", kind = "Dome", x = -122, z = 226, reach = 32, top = 8, seed = 70.1, sand = true, columns = {
		{ x = 0, z = 0, radius = 26, height = 8 },
	} },
	{ name = "BaiDua", kind = "Dome", x = 172, z = 292, reach = 32, top = 8, seed = 73.4, sand = true, columns = {
		{ x = 0, z = 0, radius = 25, height = 7 },
	} },
	{ name = "BaiSao", kind = "Dome", x = -390, z = 96, reach = 36, top = 10, seed = 77.7, sand = true, columns = {
		{ x = 0, z = 0, radius = 29, height = 8.5 },
	} },
	{ name = "GoMe", kind = "Dome", x = 186, z = -218, reach = 36, top = 12, seed = 81.9, columns = {
		{ x = 0, z = 0, radius = 30, height = 10 },
	} },
} :: { Islet }

-- ===== Động Ngọc: một khối núi lớn, chia 16 ô vuông để ghi Terrain dần =====
WorldLayout.Massif = {
	minX = -180, maxX = 108, minZ = -520, maxZ = -232, top = 168,
	columns = { -- tọa độ thật
		{ x = 0, z = -381, radius = 74, height = 112, stretch = 1.58, angle = math.pi / 2 },
		{ x = -104, z = -400, radius = 56, height = 92 },
		{ x = -50, z = -268, radius = 27, height = 104, leanX = 0.04 },
		{ x = 50, z = -272, radius = 26, height = 126, leanX = -0.03 },
		{ x = -34, z = -330, radius = 33, height = 160 },
		{ x = 30, z = -352, radius = 28, height = 138 },
		{ x = 2, z = -300, radius = 30, height = 122 },
		{ x = -46, z = -442, radius = 34, height = 142 },
		{ x = 38, z = -464, radius = 30, height = 120 },
		{ x = -134, z = -432, radius = 27, height = 112 },
		{ x = 4, z = -486, radius = 27, height = 98 },
		{ x = -26, z = -482, radius = 22, height = 104 },
	} :: { Column },
}

WorldLayout.Cave = {
	-- Đường bay chính: cửa miệng rồng (Nam) -> họng -> đại sảnh -> cửa sau (Đông)
	flight = {
		{ x = 0, y = 30, z = -212 },
		{ x = 0, y = 31, z = -262 },
		{ x = 0, y = 34, z = -300 },
		{ x = 0, y = 40, z = -335 },
		{ x = 2, y = 42, z = -400 },
		{ x = 8, y = 43, z = -436 },
		{ x = 36, y = 45, z = -446 },
		{ x = 70, y = 48, z = -444 },
		{ x = 118, y = 52, z = -432 },
	} :: { Point },
	gallery = {
		{ x = 0, y = 38, z = -392 },
		{ x = -40, y = 32, z = -396 },
		{ x = -74, y = 31, z = -399 },
		{ x = -106, y = 31, z = -400 },
	} :: { Point },
	-- Khoảng rỗng: các viên nhộng (đầu, cuối, bán kính hai đầu)
	hollows = {
		{ 0, 30, -220, 0, 31, -262, 27, 27 },
		{ 0, 31, -262, 0, 34, -300, 27, 27 },
		{ 0, 34, -300, 0, 40, -336, 27, 44 },
		{ 0, 40, -336, 2, 42, -440, 46, 46 },
		{ 4, 42, -440, 44, 45, -446, 34, 26 },
		{ 44, 45, -446, 76, 48, -444, 26, 26 },
		{ 76, 48, -444, 124, 52, -431, 26, 34 },
		{ -20, 34, -394, -74, 31, -399, 25, 25 },
		{ -96, 31, -400, -116, 32, -400, 36, 36 },
	} :: { { number } },
	-- Giếng trời: x, z, bán kính, cao độ bắt đầu
	skylights = {
		{ x = 14, z = -388, radius = 12, from = 70 },
		{ x = -8, z = -424, radius = 10, from = 70 },
		{ x = -106, z = -398, radius = 12, from = 50 },
	},
	-- Cột đá chống trần hai bên đại sảnh
	pillars = {
		{ x = -35, z = -346, radius = 7 },
		{ x = 37, z = -364, radius = 8 },
		{ x = -37, z = -432, radius = 8 },
		{ x = 33, z = -410, radius = 6 },
	},
	-- Hồ ngọc bậc thang: x, y, z, bán kính
	pools = {
		{ x = -118, y = 5.2, z = -418, radius = 11 },
		{ x = -103, y = 3.4, z = -424, radius = 8 },
		{ x = -128, y = 7, z = -403, radius = 8 },
		{ x = 30, y = 4.4, z = -345, radius = 8 },
		{ x = -29, y = 4.6, z = -374, radius = 7 },
	},
}

for iz = 0, 3 do
	for ix = 0, 3 do
		table.insert(WorldLayout.Islets, {
			name = "NuiNgoc" .. (iz * 4 + ix + 1),
			kind = "Massif",
			x = -144 + ix * 72,
			z = -268 - iz * 72,
			reach = 36,
			top = WorldLayout.Massif.top,
			seed = 90.3,
			columns = {},
		})
	end
end

-- Lòng sông ngầm uốn nhẹ quanh trục động
function WorldLayout.riverX(z: number): number
	return 9 * math.sin((z + 250) / 42)
end

-- 0 = ngoài trời, 1 = ở sâu trong động. Client dùng để hòa ánh sáng.
function WorldLayout.insideCave(x: number, y: number, z: number): number
	local best = -1e9
	for i, h in WorldLayout.Cave.hollows do
		local ax, ay, az = h[1], h[2], h[3]
		local dx, dy, dz = h[4] - ax, h[5] - ay, h[6] - az
		local t = math.clamp(((x - ax) * dx + (y - ay) * dy + (z - az) * dz) / (dx * dx + dy * dy + dz * dz), 0, 1)
		local px, py, pz = x - ax - dx * t, y - ay - dy * t, z - az - dz * t
		-- Cửa trước và cửa sau: chỉ tính là "trong" khi đã đi qua mép đá
		local depth = if i == 1 then t * 42 - 22 elseif i == 7 then (1 - t) * 50 - 34 else 40
		best = math.max(best, math.min(h[7] + (h[8] - h[7]) * t + 6 - math.sqrt(px * px + py * py + pz * pz), depth))
	end
	return math.clamp(best / 12, 0, 1)
end

-- ===== Vùng đất: hộp trên mặt phẳng XZ. price = 0 nghĩa là mở sẵn. Cùng dạng với Config.Zones. =====
WorldLayout.Zones = {
	{ id = "DongNgoc", price = 800, minX = -178, maxX = 106, minZ = -530, maxZ = -238 },
} :: { Zone }

-- Màn sương chắn cửa động khi chưa mở
WorldLayout.MistGates = {
	{ zone = "DongNgoc", x = 0, y = 30, z = -240, width = 62, height = 66 },
	{ zone = "DongNgoc", x = 92, y = 50, z = -439, width = 60, height = 60 },
}

-- ===== Châu ngọc ngoài sân (6 viên trên sân nằm ở YardBuilder) =====
WorldLayout.CrystalSpots = {
	-- Vùng 1: thưởng cho người chịu bay đi khám phá
	{ x = 238, z = 150, zone = 1, islet = "HonRuong", y = 23.2 },
	{ x = 222, z = 176, zone = 1, islet = "HonRuong", y = 14.2 },
	{ x = -326, z = -24, zone = 1, islet = "HonRua" },
	{ x = -218, z = -146, zone = 1, islet = "HonDua" },
	{ x = -245, z = 190, zone = 1, islet = "HonKiem" },
	{ x = -10, z = 262, zone = 1, islet = "VomNam" },
	{ x = -122, z = 226, zone = 1, islet = "BaiCat" },
	{ x = 172, z = 292, zone = 1, islet = "BaiDua" },
	{ x = -390, z = 96, zone = 1, islet = "BaiSao" },
	{ x = 186, z = -218, zone = 1, islet = "GoMe" },
	-- Vùng 2: Động Ngọc
	{ x = 27, z = -322, zone = 2, islet = "NuiNgoc" },
	{ x = -24, z = -330, zone = 2, islet = "NuiNgoc" },
	{ x = 31, z = -386, zone = 2, islet = "NuiNgoc" },
	{ x = -27, z = -358, zone = 2, islet = "NuiNgoc" },
	{ x = -23, z = -400, zone = 2, islet = "NuiNgoc" },
	{ x = 30, z = -428, zone = 2, islet = "NuiNgoc" },
	{ x = -22, z = -452, zone = 2, islet = "NuiNgoc" },
	{ x = 18, z = -466, zone = 2, islet = "NuiNgoc" },
	{ x = -88, z = -388, zone = 2, islet = "NuiNgoc" },
	{ x = -112, z = -382, zone = 2, islet = "NuiNgoc" },
	{ x = -92, z = -412, zone = 2, islet = "NuiNgoc" },
	{ x = -108, z = -402, zone = 2, islet = "NuiNgoc" },
} :: { CrystalSpot }

-- Đảo ruộng bậc thang: các tầng đĩa tròn xếp lệch (server dựng bằng khối trụ)
WorldLayout.Terraces = { x = 232, z = 164, reach = 58, levels = 8, step = 3, hut = { x = 214, y = 10.8, z = 146, yaw = 0.7 }, buffalo = { { x = 199, y = 1.9, z = 134, yaw = 0.6 }, { x = 206, y = 1.9, z = 127, yaw = -0.9 } } }

export type Disc = { x: number, z: number, radius: number, top: number, level: number }
-- Mỗi tầng ba đĩa lệch tâm chồng nhau thành bờ ruộng lượn như mây
function WorldLayout.terraceDiscs(): { Disc }
	local t = WorldLayout.Terraces
	local list: { Disc } = {}
	for level = 1, t.levels do
		local k = (level - 1) / t.levels
		local reach = t.reach * (1 - k) ^ 0.85
		for lobe = 1, 3 do
			local a = lobe * 2.1 + level * 0.55
			table.insert(list, {
				x = t.x + math.cos(a) * reach * 0.3 + k * 6,
				z = t.z + math.sin(a) * reach * 0.3,
				radius = reach * (0.62 + 0.1 * math.sin(level * 2.3 + lobe * 1.7)),
				top = WorldLayout.SeaLevel + 2.4 + (level - 1) * t.step,
				level = level,
			})
		end
	end
	return list
end

-- ===== Đường bay vòng sáng: đi qua mọi cảnh đẹp =====
WorldLayout.Rings = {
	{ x = 0, y = 20, z = -78 }, -- lọt ô giữa Tam quan
	{ x = 34, y = 32, z = -146 },
	{ x = 88, y = 46, z = -196 },
	{ x = 186, y = 84, z = -218 }, -- lượn trên lưng Rồng Mẹ
	{ x = 262, y = 40, z = -152 },
	{ x = 306, y = 20, z = -92 }, -- Vòm Đông
	{ x = 334, y = 34, z = 8 },
	{ x = 300, y = 46, z = 96 },
	{ x = 232, y = 48, z = 164 }, -- trên ruộng bậc thang
	{ x = 128, y = 30, z = 232 }, -- làng chài
	{ x = 2, y = 27, z = 326 },
	{ x = -10, y = 22, z = 262 }, -- Vòm Nam
	{ x = -26, y = 32, z = 200 },
	{ x = -122, y = 44, z = 62 },
	{ x = -40, y = 34, z = -4 }, -- về lại mặt trống
} :: { Point }

-- ===== Làng chài và thuyền =====
WorldLayout.RaftHouses = {
	{ x = 98, z = 222, yaw = 0.5, tint = 1 },
	{ x = 126, z = 252, yaw = -0.5, tint = 2 },
	{ x = 74, z = 250, yaw = 1.2, tint = 3 },
	{ x = 160, z = 236, yaw = 2.4, tint = 1 },
	{ x = 104, z = 280, yaw = 3.0, tint = 2 },
	{ x = 60, z = 214, yaw = 0.1, tint = 3 },
}
-- solid: thuyền neo có khối va chạm của server; còn lại client cho trôi chậm quanh chỗ
WorldLayout.Junks = {
	{ x = -78, z = -150, yaw = 0.5, solid = true },
	{ x = 96, z = -118, yaw = -0.7, solid = true },
	{ x = 226, z = -36, yaw = 2.6, solid = true },
	{ x = -76, z = 316, yaw = 1.9, solid = true },
	{ x = 350, z = -200, yaw = -1.1, solid = true },
	{ x = -296, z = 90, yaw = 0.9, solid = true },
	{ x = -250, z = -110, yaw = -2.2, solid = true },
}
WorldLayout.Sampans = {
	{ x = -30, z = -112, yaw = 0.8 }, { x = 26, z = -126, yaw = -0.4 }, { x = 88, z = 200, yaw = 2.1 },
	{ x = 136, z = 218, yaw = 0.4 }, { x = 48, z = 236, yaw = 1.4 }, { x = 146, z = 268, yaw = -0.8 },
	{ x = -20, z = 128, yaw = 0.3 }, { x = 16, z = 150, yaw = -1.1 },
}

-- Nơi có tên: biển chỉ đường, dịch chuyển, bản đồ. yaw theo CFrame.Angles(0, yaw, 0).
WorldLayout.Places = {
	{ key = "Plaza", vi = "Quảng trường Trống Đồng", en = "Bronze Drum Plaza", x = 0, y = 4, z = 20, yaw = 0 },
	{ key = "EggShrine", vi = "Chùa Trứng Một Cột", en = "One-Pillar Egg Shrine", x = -36, y = 4, z = -36, yaw = math.pi / 4 },
	{ key = "Handbook", vi = "Bia Sổ Tay Rồng", en = "Dragon Handbook Stele", x = 37, y = 4, z = -37, yaw = -math.pi / 4 },
	{ key = "NestsWest", vi = "Xóm Tổ Tây", en = "West Nests", x = -147, y = 5, z = -4, yaw = math.pi / 2 },
	{ key = "NestsEast", vi = "Xóm Tổ Đông", en = "East Nests", x = 147, y = 5, z = -4, yaw = -math.pi / 2 },
	{ key = "Mother", vi = "Rồng Mẹ say ngủ", en = "Sleeping Mother Dragon", x = 186, y = 12, z = -204, yaw = 0 },
	{ key = "Cave", vi = "Động Ngọc", en = "Jade Cave", x = 0, y = 30, z = -205, yaw = 0 },
	{ key = "Village", vi = "Làng chài nổi", en = "Floating Village", x = 98, y = 4, z = 222, yaw = 0 },
	{ key = "Terraces", vi = "Đảo Ruộng Bậc Thang", en = "Rice Terrace Isle", x = 232, y = 28, z = 164, yaw = 0 },
	{ key = "SouthArch", vi = "Vòm Nam", en = "South Arch", x = -10, y = 22, z = 220, yaw = math.pi },
	{ key = "EastArch", vi = "Vòm Đông", en = "East Arch", x = 285, y = 20, z = -125, yaw = 0 },
	{ key = "Sword", vi = "Hòn Kiếm", en = "Sword Rock", x = -180, y = 40, z = 160, yaw = 0 },
	{ key = "TrongMai", vi = "Hòn Trống Mái", en = "Rooster and Hen Rocks", x = 118, y = 30, z = 330, yaw = math.pi },
} :: { Place }

return WorldLayout
