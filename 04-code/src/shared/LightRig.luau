--!strict
-- LightRig: mọi con số ánh sáng, sương, hậu kỳ của game nằm ở đây. Số thuần, chạy được bằng lune.
-- Server (YardBuilder) dựng các vật trong Lighting theo sắc "Sanh"; client (World/LightRig) pha sắc theo chỗ đứng.
-- Mặt trời: 9 giờ 18 sáng, cao khoảng 41 độ, từ phía Đông Nam (+X, +Z): vào rừng là đi ngược nắng nên thấy tia nắng xuyên thân tre.
local LightRig = {}

export type Look = {
	ambient: { number }, -- chỗ bị che khuất trời
	outdoor: { number },
	brightness: number, -- nắng
	diffuse: number, -- ánh trời hắt
	exposure: number,
	density: number, -- Atmosphere
	offset: number,
	haze: number,
	glare: number,
	air: { number },
	decay: { number },
	tint: { number }, -- ColorCorrection
	saturation: number,
	contrast: number,
	bloom: number,
	rays: number, -- tia nắng quanh mặt trời
	far: number, -- mờ hậu cảnh (DepthOfField)
}

LightRig.Clock = 9.3
LightRig.Latitude = 55
LightRig.ShadowSoftness = 0.35
LightRig.Specular = 0.6
LightRig.Bloom = { size = 28, threshold = 1.5 }
LightRig.Focus = { distance = 60, radius = 110 } -- người và quái trong 110 stud luôn nét

LightRig.Looks = {
	-- Sảnh, vịnh, đồng: sáng, ấm, trong
	Sanh = {
		ambient = { 88, 88, 104 }, outdoor = { 126, 126, 142 }, brightness = 2.9, diffuse = 0.75, exposure = 0.05,
		density = 0.31, offset = 0.18, haze = 1.3, glare = 0.25, air = { 214, 222, 226 }, decay = { 138, 158, 182 },
		tint = { 255, 249, 238 }, saturation = 0.06, contrast = 0.12, bloom = 0.3, rays = 0.06, far = 0.08,
	},
	-- Bìa Rừng: nắng vàng xuyên thân tre, sương mỏng ấm
	BiaRung = {
		ambient = { 92, 98, 90 }, outdoor = { 122, 128, 116 }, brightness = 3.8, diffuse = 0.7, exposure = 0.2,
		density = 0.35, offset = 0.05, haze = 2, glare = 0.5, air = { 214, 220, 196 }, decay = { 122, 140, 112 },
		tint = { 255, 250, 238 }, saturation = 0.02, contrast = 0.16, bloom = 0.42, rays = 0.14, far = 0.12,
	},
	-- Suối Đom Đóm: mát, ẩm, xanh lam
	SuoiDomDom = {
		ambient = { 74, 94, 98 }, outdoor = { 104, 126, 126 }, brightness = 3, diffuse = 0.7, exposure = 0.18,
		density = 0.38, offset = 0.02, haze = 2.2, glare = 0.3, air = { 168, 204, 198 }, decay = { 72, 112, 112 },
		tint = { 240, 253, 250 }, saturation = 0.04, contrast = 0.15, bloom = 0.42, rays = 0.09, far = 0.14,
	},
	-- Rừng Sâu: tối, huyền ảo; vẫn đủ sáng để thấy quái
	RungSau = {
		ambient = { 92, 108, 118 }, outdoor = { 112, 130, 138 }, brightness = 2.6, diffuse = 0.7, exposure = 0.25,
		density = 0.42, offset = 0, haze = 2.6, glare = 0.15, air = { 124, 156, 158 }, decay = { 58, 72, 96 },
		tint = { 234, 244, 255 }, saturation = -0.04, contrast = 0.17, bloom = 0.5, rays = 0.06, far = 0.16,
	},
	-- Sân Mộc Tinh khi còn bị ác mộng gặm: u ám, xanh xám; màu tím chỉ đến từ gai và mắt boss, không nhuộm lên đất
	SanMocTinh = {
		ambient = { 90, 98, 100 }, outdoor = { 112, 122, 122 }, brightness = 2.4, diffuse = 0.7, exposure = 0.25,
		density = 0.44, offset = 0, haze = 2.8, glare = 0.1, air = { 136, 150, 150 }, decay = { 66, 74, 86 },
		tint = { 243, 247, 248 }, saturation = -0.08, contrast = 0.18, bloom = 0.45, rays = 0.04, far = 0.1,
	},
	-- Vùng rừng vừa được thanh tẩy: nắng vàng tràn xuống
	ThanhTay = {
		ambient = { 96, 92, 76 }, outdoor = { 130, 126, 104 }, brightness = 3.6, diffuse = 0.8, exposure = 0.2,
		density = 0.36, offset = 0.1, haze = 1.8, glare = 0.6, air = { 240, 224, 172 }, decay = { 160, 150, 100 },
		tint = { 255, 246, 218 }, saturation = 0.12, contrast = 0.12, bloom = 0.5, rays = 0.16, far = 0.08,
	},
	-- Động Ngọc
	Dong = {
		ambient = { 132, 150, 196 }, outdoor = { 132, 150, 196 }, brightness = 1.7, diffuse = 0.4, exposure = 0,
		density = 0.3, offset = 0, haze = 0.6, glare = 0, air = { 120, 206, 206 }, decay = { 70, 92, 150 },
		tint = { 236, 250, 255 }, saturation = 0.2, contrast = 0.12, bloom = 0.4, rays = 0, far = 0.05,
	},
} :: { [string]: Look }

-- Bộ nhẹ: tắt phần hậu kỳ tốn máy. Đổ bóng do cài đặt "shadows" quản riêng.
LightRig.Post = {
	High = { rays = true, focus = true, bloom = true },
	Medium = { rays = true, focus = false, bloom = true },
	Light = { rays = false, focus = false, bloom = false },
	Potato = { rays = false, focus = false, bloom = false },
} :: { [string]: { rays: boolean, focus: boolean, bloom: boolean } }

local function lerp(a: any, b: any, t: number): any
	if type(a) == "number" then
		return a + (b - a) * t
	end
	return { lerp(a[1], b[1], t), lerp(a[2], b[2], t), lerp(a[3], b[3], t) }
end

function LightRig.mix(a: Look, b: Look, t: number): Look
	local out: any = {}
	for key, value in a :: any do
		out[key] = lerp(value, (b :: any)[key], t)
	end
	return out
end

local FADE = 70 -- từ mép trảng ngoài cùng ra 70 stud thì hết sắc của khu

-- Sắc nên có ở một điểm. clearings ({ area, x, z, r }), arena lấy từ BambooLayout; cave 0-1; bless 0-1 (đã thanh tẩy)
function LightRig.at(x: number, z: number, clearings: { any }, arena: { x: number, z: number, radius: number }, cave: number, bless: number): Look
	local weight: { [string]: number } = {}
	for _, c in clearings do
		local d = math.sqrt((x - c.x) ^ 2 + (z - c.z) ^ 2) - c.r
		local w = math.clamp(1 - (d - 12) / FADE, 0, 1)
		weight[c.area] = math.max(weight[c.area] or 0, w * w)
	end
	local inArena = math.clamp(1 - (math.sqrt((x - arena.x) ^ 2 + (z - arena.z) ^ 2) - arena.radius - 6) / 30, 0, 1)
	for area in weight do
		weight[area] *= 1 - inArena
	end
	weight.SanMocTinh = inArena
	local total = 0
	for _, w in weight do
		total += w
	end
	local out = LightRig.Looks.Sanh
	local seen = 0
	for _, area in { "BiaRung", "SuoiDomDom", "RungSau", "SanMocTinh" } do -- trung bình có trọng số các khu
		local w = weight[area] or 0
		if w > 0 then
			seen += w
			out = LightRig.mix(out, LightRig.Looks[area], w / seen)
		end
	end
	local forest = math.min(total, 1)
	if forest > 0 and bless > 0 then
		out = LightRig.mix(out, LightRig.Looks.ThanhTay, bless)
	end
	out = LightRig.mix(LightRig.Looks.Sanh, out, forest)
	return LightRig.mix(out, LightRig.Looks.Dong, cave)
end

return LightRig
