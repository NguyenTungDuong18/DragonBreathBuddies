--!strict
--!native
--!optimize 2
-- Soft: chất liệu mềm của mọi hiệu ứng: hạt (lửa, khói, sương, điện, gió), dải sáng Beam, hoa văn trải đất, đèn.
--   local soft = Soft.open(reduced)
--   soft.emit("FireBody", pos, dir, n, speed, spread, scale)   bắn n hạt (lẻ được, cộng dồn ngẫu nhiên)
--   soft.beam(slot, a, b, style)   dải quay mặt về camera, vẽ lại mỗi khung        soft.flat(slot, tex, tâm, bán kính, góc, màu, độ trong)
--   soft.light(pos, power, color, range)       soft.finish() cuối mỗi khung       soft.close() trả về kho, hạt đang bay tự tan
-- Mọi thứ bám vào MỘT Part không bao giờ gỡ khỏi cảnh, tắt bằng Enabled: gắn hay gỡ Part mang Beam là Roblox dựng lại cả cụm mesh có xương.
-- Mỗi lần emit trong cùng một khung dùng một vòi (Attachment) riêng: engine chỉ đọc chỗ đứng của vòi một lần mỗi khung.
local ContentProvider = game:GetService("ContentProvider")
local Workspace = game:GetService("Workspace")

local Soft = {}

local hex = Color3.fromHex
local floor, max = math.floor, math.max

----------------------------------------------------------------- ảnh: mã của mình, thiếu thì ảnh có sẵn trong máy người chơi
local BUILTIN = "rbxasset://textures/particles/"
local TEX: { [string]: { spare: string, grid: number? } } = {
	Smoke = { spare = "smoke_main.dds", grid = 4 }, Fire = { spare = "explosion01_core_main.dds", grid = 4 }, Flame = { spare = "fire_main.dds", grid = 4 },
	Mist = { spare = "smoke_main.dds", grid = 2 }, Gust = { spare = "forcefield_vortex_main.dds", grid = 2 }, Arc = { spare = "sparkles_main.dds", grid = 4 },
	Shard = { spare = "sparkles_main.dds", grid = 4 }, Leaf = { spare = "smoke_main.dds", grid = 4 }, Flash = { spare = "explosion01_implosion_main.dds", grid = 2 },
	Bolt = { spare = "explosion01_implosion_main.dds" }, Stream = { spare = "explosion01_implosion_main.dds" }, Ring = { spare = "explosion01_shockwave_main.dds" },
	Swirl = { spare = "forcefield_vortex_main.dds" }, Drum = { spare = "explosion01_shockwave_main.dds" }, Scorch = { spare = "explosion01_smoke_main.dds" },
	Frost = { spare = "smoke_main.dds" }, Rubble = { spare = "explosion01_smoke_main.dds", grid = 4 }, Glow = { spare = "explosion01_implosion_main.dds" }, Star = { spare = "sparkles_main.dds" },
}
local ids: { [string]: string } = {}
do
	local holder = script.Parent.Parent:FindFirstChild("ImageIds")
	local ok, loaded = pcall(function()
		return (require :: any)(holder)
	end)
	if holder and ok then
		ids = loaded
	end
end
local late: { [string]: boolean } = {} -- ảnh chưa về tới máy: Beam sẽ hiện mảng trắng đặc, nên tạm dùng ảnh có sẵn
local function image(tex: string): (string, number?)
	local id = ids["Vfx" .. tex]
	if id and id ~= "" and not late[tex] then
		return if tonumber(id) then "rbxassetid://" .. id else id, TEX[tex].grid
	end
	return BUILTIN .. TEX[tex].spare, nil
end

-- mã ảnh tự vẽ, nil nếu chưa tải lên
function Soft.own(tex: string): string?
	local id, _ = image(tex)
	return if string.sub(id, 1, #BUILTIN) == BUILTIN then nil else id
end

----------------------------------------------------------------- công thức hạt
-- glow, bright chỉnh theo ảnh Studio với bloom của game: cao hơn là cháy trắng, mất vân lửa
-- size, alpha (độ trong): các mốc { giây 0..1, giá trị, biên }. glow = LightEmission, lit = ăn ánh sáng cảnh (khói, bụi, lá)
export type Recipe = {
	tex: string, size: { { number } }, clear: { { number } }, color: { Color3 }, life: { number },
	glow: number?, lit: number?, bright: number?, drag: number?, rise: number?, spin: number?, turn: number?, squash: number?,
	along: boolean?, across: boolean?, play: string?, rate: number?, z: number?,
}
local SPARK = { { 0, 0 }, { 0.7, 0.1 }, { 1, 1 } }
local WHITE = Color3.new(1, 1, 1)

local RECIPES: { [string]: Recipe } = {
	-- LỬA: lõi trắng vàng, cụm lửa cuộn, lưỡi lửa, tàn, khói
	FireCore = { tex = "Glow", size = { { 0, 1.1 }, { 0.4, 2.6, 0.4 }, { 1, 1.2 } }, clear = { { 0, 0.25 }, { 0.4, 0.45 }, { 1, 1 } }, color = { hex("FFF6D8"), hex("FFD873"), hex("FF8A2A") }, life = { 0.2, 0.3 }, glow = 0.5, bright = 0.55, drag = 1, z = 1.5 },
	FireBody = { tex = "Fire", size = { { 0, 1.2, 0.2 }, { 0.35, 4.2, 0.8 }, { 1, 7.6, 1.1 } }, clear = { { 0, 0.4 }, { 0.1, 0 }, { 0.5, 0.08 }, { 0.78, 0.5 }, { 1, 1 } }, color = { WHITE, WHITE, hex("FFC79A") }, life = { 0.42, 0.6 }, glow = 0.3, bright = 1.7, drag = 1.2, rise = 9, spin = 180, turn = 90, play = "OneShot" },
	FireTrail = { tex = "Fire", size = { { 0, 3.2, 0.5 }, { 0.5, 3, 0.6 }, { 1, 1 } }, clear = { { 0, 0.15 }, { 0.6, 0.35 }, { 1, 1 } }, color = { WHITE, hex("FFC08A"), hex("FF7A3A") }, life = { 0.14, 0.24 }, glow = 0.27, bright = 1.7, drag = 1, rise = 4, spin = 180, turn = 120, play = "OneShot" },
	FireLick = { tex = "Flame", size = { { 0, 1.6, 0.3 }, { 0.4, 3.4, 0.6 }, { 1, 2.4, 0.4 } }, clear = { { 0, 1 }, { 0.15, 0.08 }, { 0.6, 0.25 }, { 1, 1 } }, color = { WHITE, hex("FFC79A") }, life = { 0.4, 0.7 }, glow = 0.27, bright = 1.7, drag = 2, rise = 7, spin = 12, turn = 20, play = "Loop", rate = 24 },
	FireSmoke = { tex = "Smoke", size = { { 0, 1.8 }, { 0.5, 4.6, 1 }, { 1, 7, 1 } }, clear = { { 0, 1 }, { 0.2, 0.62 }, { 0.6, 0.78 }, { 1, 1 } }, color = { hex("5A3A2C"), hex("3A3230"), hex("2B2A2B") }, life = { 0.8, 1.3 }, lit = 0.6, drag = 1.6, rise = 7, spin = 180, turn = 35, play = "OneShot", z = -1 },
	FireBoom = { tex = "Fire", size = { { 0, 2 }, { 0.25, 5.4, 1 }, { 1, 7.6, 1.2 } }, clear = { { 0, 0.1 }, { 0.45, 0.08 }, { 0.75, 0.5 }, { 1, 1 } }, color = { WHITE, hex("FFE2C4"), hex("FF9A66") }, life = { 0.55, 0.9 }, glow = 0.23, bright = 1.7, drag = 3.4, rise = 12, spin = 180, turn = 60, play = "OneShot" }, -- cầu lửa nổ
	FirePlume = { tex = "Smoke", size = { { 0, 2.4 }, { 0.4, 6, 1 }, { 1, 9.5, 1.4 } }, clear = { { 0, 1 }, { 0.25, 0.5 }, { 0.6, 0.72 }, { 1, 1 } }, color = { hex("6A4030"), hex("38302D"), hex("2A2829") }, life = { 1.2, 1.9 }, lit = 0.6, drag = 2, rise = 11, spin = 180, turn = 30, play = "OneShot", z = -2 }, -- cột khói sau vụ nổ
	FireBit = { tex = "Glow", size = { { 0, 0.34, 0.14 }, { 0.6, 0.26, 0.1 }, { 1, 0 } }, clear = SPARK, color = { hex("FFF1B8"), hex("FFA53A"), hex("E0401C") }, life = { 0.5, 1.1 }, glow = 1, bright = 1.44, drag = 1.4, rise = 5, squash = 0.9, along = true },
	Ash = { tex = "Glow", size = { { 0, 0.4, 0.2 }, { 0.7, 0.32, 0.15 }, { 1, 0 } }, clear = SPARK, color = { hex("FFD98A"), hex("FF7A2F"), hex("7A1E10") }, life = { 1.2, 1.9 }, glow = 1, bright = 1.28, drag = 1.2, rise = -4 }, -- tàn lửa rơi chậm
	-- BĂNG: sương đặc, lõi lạnh, mảnh băng nhỏ, bụi lấp lánh, sương trôi sát đất
	IceCore = { tex = "Glow", size = { { 0, 0.8 }, { 0.5, 2.2, 0.3 }, { 1, 1 } }, clear = { { 0, 0.4 }, { 0.5, 0.72 }, { 1, 1 } }, color = { hex("EAFBFF"), hex("7FD0FF"), hex("3E95E0") }, life = { 0.22, 0.32 }, glow = 0.47, bright = 0.55, drag = 1, z = 1.5 },
	IceBody = { tex = "Mist", size = { { 0, 1.4, 0.2 }, { 0.4, 4.6, 0.8 }, { 1, 7.4, 1 } }, clear = { { 0, 0.7 }, { 0.15, 0.1 }, { 0.6, 0.4 }, { 1, 1 } }, color = { hex("E6F7FF"), hex("86CDF5"), hex("3F86C4") }, life = { 0.5, 0.75 }, glow = 0.07, bright = 1.25, drag = 1.2, rise = -3, spin = 180, turn = 50 },
	IceSmoke = { tex = "Smoke", size = { { 0, 1.6 }, { 0.5, 4.8, 1 }, { 1, 7.5, 1 } }, clear = { { 0, 1 }, { 0.2, 0.5 }, { 0.6, 0.74 }, { 1, 1 } }, color = { hex("E2F2FA"), hex("A9CBDD") }, life = { 0.9, 1.5 }, glow = 0.07, bright = 0.8, lit = 0.2, drag = 2, rise = -2, spin = 180, turn = 25, play = "OneShot", z = -1 },
	IceBit = { tex = "Shard", size = { { 0, 1.3, 0.6 }, { 0.8, 1.6, 0.7 }, { 1, 0.2 } }, clear = { { 0, 0.05 }, { 0.8, 0.15 }, { 1, 1 } }, color = { WHITE }, life = { 0.45, 0.9 }, glow = 0.3, bright = 1.04, drag = 0.8, rise = -22, spin = 180, turn = 420 },
	IceGlint = { tex = "Star", size = { { 0, 0.1 }, { 0.3, 0.55, 0.3 }, { 1, 0 } }, clear = SPARK, color = { WHITE, hex("BFEFFF") }, life = { 0.3, 0.8 }, glow = 1, bright = 1.6, drag = 2, rise = -4, spin = 45 },
	-- SÉT: lõi trắng, khói điện tím, nhánh điện ngắn đổi hình liên tục, tia lửa điện
	StormCore = { tex = "Glow", size = { { 0, 0.9 }, { 0.5, 2, 0.4 }, { 1, 0.8 } }, clear = { { 0, 0.4 }, { 0.5, 0.7 }, { 1, 1 } }, color = { hex("FFFDEB"), hex("FFE88A"), hex("9C74F2") }, life = { 0.14, 0.22 }, glow = 0.5, bright = 0.55, drag = 1, z = 1.5 },
	StormBody = { tex = "Mist", size = { { 0, 1.2 }, { 0.4, 3.6, 0.7 }, { 1, 5.4, 1 } }, clear = { { 0, 0.8 }, { 0.2, 0.2 }, { 0.6, 0.5 }, { 1, 1 } }, color = { hex("B79BFF"), hex("6F4BD8"), hex("38248C") }, life = { 0.35, 0.55 }, glow = 0.23, bright = 0.88, drag = 1.2, spin = 180, turn = 90 },
	StormSmoke = { tex = "Smoke", size = { { 0, 1.4 }, { 0.5, 4, 1 }, { 1, 6, 1 } }, clear = { { 0, 1 }, { 0.2, 0.66 }, { 0.6, 0.8 }, { 1, 1 } }, color = { hex("6F62A0"), hex("35304F") }, life = { 0.7, 1.1 }, glow = 0.05, bright = 0.8, lit = 0.4, drag = 1.8, rise = 4, spin = 180, turn = 35, play = "OneShot", z = -1 },
	StormArc = { tex = "Arc", size = { { 0, 2.6, 0.8 }, { 1, 3.4, 1 } }, clear = { { 0, 0 }, { 0.6, 0.15 }, { 1, 1 } }, color = { hex("FFFFFF"), hex("FFEFA0"), hex("B08CFF") }, life = { 0.09, 0.17 }, glow = 0.45, bright = 1.44, spin = 180, play = "Random", rate = 24, z = 0.5 },
	StormBit = { tex = "Glow", size = { { 0, 0.3, 0.1 }, { 1, 0 } }, clear = SPARK, color = { WHITE, hex("FFE45C"), hex("B08CFF") }, life = { 0.25, 0.55 }, glow = 1, bright = 2.4, drag = 2, rise = -30, squash = 1.6, along = true },
	-- GIÓ: khí mờ, vệt xoáy, lá, bụi
	WindCore = { tex = "Glow", size = { { 0, 0.7 }, { 0.5, 1.8, 0.3 }, { 1, 0.9 } }, clear = { { 0, 0.6 }, { 0.5, 0.75 }, { 1, 1 } }, color = { hex("F4FFFB"), hex("B4F2DE") }, life = { 0.2, 0.3 }, glow = 0.45, bright = 0.55, drag = 1, z = 1.5 },
	WindBody = { tex = "Mist", size = { { 0, 1.4 }, { 0.4, 4.2, 0.8 }, { 1, 6.6, 1 } }, clear = { { 0, 0.85 }, { 0.15, 0.18 }, { 0.6, 0.45 }, { 1, 1 } }, color = { hex("DDFBF2"), hex("6FCDB8"), hex("2C8C80") }, life = { 0.42, 0.62 }, glow = 0.08, bright = 0.8, drag = 1, spin = 180, turn = 160 },
	WindGust = { tex = "Gust", size = { { 0, 1.6 }, { 0.4, 4.6, 0.8 }, { 1, 7, 1 } }, clear = { { 0, 0.8 }, { 0.15, 0.2 }, { 0.6, 0.45 }, { 1, 1 } }, color = { hex("FFFFFF"), hex("B9F5E0") }, life = { 0.35, 0.5 }, glow = 0.27, bright = 0.8, drag = 1, spin = 180, turn = 620, across = true },
	WindWall = { tex = "Gust", size = { { 0, 2 }, { 1, 2.3 } }, clear = { { 0, 1 }, { 0.25, 0.3 }, { 0.65, 0.4 }, { 1, 1 } }, color = { hex("A8F2DE"), hex("3FB8A0") }, life = { 0.4, 0.55 }, glow = 0.25, bright = 0.96, spin = 180, turn = 700, across = true }, -- cỡ 1 = bán kính 1 stud, một vòng của phễu gió
	WindSmoke = { tex = "Smoke", size = { { 0, 1.6 }, { 0.5, 5, 1 }, { 1, 8, 1 } }, clear = { { 0, 1 }, { 0.2, 0.62 }, { 0.6, 0.8 }, { 1, 1 } }, color = { hex("A9A892"), hex("7F8270") }, life = { 0.8, 1.3 }, lit = 0.7, drag = 1.8, rise = 3, spin = 180, turn = 60, play = "OneShot", z = -1 },
	WindBit = { tex = "Leaf", size = { { 0, 1.2, 0.4 }, { 0.8, 1.6, 0.5 }, { 1, 0.4 } }, clear = { { 0, 0 }, { 0.8, 0.1 }, { 1, 1 } }, color = { WHITE }, life = { 0.7, 1.3 }, lit = 0.6, drag = 1.6, rise = -8, spin = 180, turn = 460 },
	-- VIỀN: lớp đậm nằm sau thân, không phát sáng, tách hiệu ứng khỏi nền rừng xanh
	FireRim = { tex = "Fire", size = { { 0, 1.6, 0.3 }, { 0.35, 5.2, 0.8 }, { 1, 8, 1 } }, clear = { { 0, 0.4 }, { 0.12, 0.1 }, { 0.6, 0.3 }, { 1, 1 } }, color = { hex("FF5A1E"), hex("C42E12"), hex("6A160C") }, life = { 0.42, 0.62 }, bright = 1.5, drag = 1.2, rise = 9, spin = 180, turn = 70, play = "OneShot", z = -2 },
	IceRim = { tex = "Mist", size = { { 0, 1.6, 0.3 }, { 0.35, 5.2, 0.8 }, { 1, 8, 1 } }, clear = { { 0, 0.5 }, { 0.12, 0.2 }, { 0.6, 0.4 }, { 1, 1 } }, color = { hex("4FA4F0"), hex("2468B8"), hex("163E80") }, life = { 0.45, 0.68 }, drag = 1.2, rise = -2, spin = 180, turn = 50, z = -2 },
	StormRim = { tex = "Mist", size = { { 0, 1.4, 0.3 }, { 0.35, 4.6, 0.8 }, { 1, 6.8, 1 } }, clear = { { 0, 0.5 }, { 0.12, 0.2 }, { 0.6, 0.4 }, { 1, 1 } }, color = { hex("6A3CF0"), hex("4320A8"), hex("22105C") }, life = { 0.32, 0.5 }, drag = 1.2, spin = 180, turn = 90, z = -2 },
	WindRim = { tex = "Mist", size = { { 0, 1.6, 0.3 }, { 0.35, 5, 0.8 }, { 1, 7.6, 1 } }, clear = { { 0, 0.55 }, { 0.12, 0.3 }, { 0.6, 0.5 }, { 1, 1 } }, color = { hex("2FB8A4"), hex("147A72"), hex("0C4A4C") }, life = { 0.4, 0.6 }, drag = 1, spin = 180, turn = 160, z = -2 },
	-- CHUNG: lóe, vòng khí đứng (quay về camera), vòng khí sát đất, bụi đất, hạt thanh tẩy
	Flash = { tex = "Flash", size = { { 0, 2.4 }, { 0.3, 6.4, 1 }, { 1, 7.5, 1 } }, clear = { { 0, 0 }, { 0.35, 0.3 }, { 1, 1 } }, color = { WHITE }, life = { 0.14, 0.2 }, glow = 0.45, bright = 1.28, spin = 180, z = 1 },
	GroundRing = { tex = "Ring", size = { { 0, 0.5 }, { 0.3, 1.36 }, { 0.6, 1.85 }, { 1, 2.1 } }, clear = { { 0, 0.15 }, { 0.4, 0.4 }, { 1, 1 } }, color = { WHITE }, life = { 0.5, 0.5 }, glow = 0.9, bright = 0.8, spin = 180, across = true },
	Shock = { tex = "Ring", size = { { 0, 0.4 }, { 0.35, 1.5 }, { 1, 2.1 } }, clear = { { 0, 0.1 }, { 0.5, 0.5 }, { 1, 1 } }, color = { WHITE }, life = { 0.26, 0.3 }, glow = 1, bright = 0.8, spin = 180, z = 1 }, -- vòng khí đứng, quay về camera
	Rubble = { tex = "Rubble", size = { { 0, 0.9, 0.5 }, { 0.85, 0.9, 0.5 }, { 1, 0 } }, clear = { { 0, 0 }, { 0.85, 0 }, { 1, 1 } }, color = { WHITE }, life = { 0.8, 1.2 }, lit = 0.9, drag = 0.4, rise = -78, spin = 180, turn = 420 }, -- đất đá văng
	Roll = { tex = "Smoke", size = { { 0, 1.6 }, { 0.3, 4.2, 0.8 }, { 1, 6.4, 1 } }, clear = { { 0, 0.7 }, { 0.12, 0.35 }, { 0.6, 0.72 }, { 1, 1 } }, color = { hex("A08E70"), hex("6B6250") }, life = { 0.7, 1.1 }, lit = 0.8, drag = 3.4, rise = 2, spin = 180, turn = 70, play = "OneShot", z = -0.5 }, -- bụi cuộn sát đất theo sóng xung kích
	Dust = { tex = "Smoke", size = { { 0, 1.4 }, { 0.4, 4.4, 1 }, { 1, 7, 1.4 } }, clear = { { 0, 1 }, { 0.15, 0.5 }, { 0.6, 0.75 }, { 1, 1 } }, color = { hex("8B7A5E"), hex("5F5747") }, life = { 0.8, 1.4 }, lit = 0.8, drag = 3, rise = 1.5, spin = 180, turn = 25, play = "OneShot", z = -0.5 },
	Mote = { tex = "Glow", size = { { 0, 0.4, 0.15 }, { 0.6, 0.32, 0.12 }, { 1, 0 } }, clear = SPARK, color = { WHITE }, life = { 0.6, 1.2 }, glow = 1, bright = 1.12, drag = 1.8, rise = 4, squash = 0.5, along = true },
	Haze = { tex = "Mist", size = { { 0, 2 }, { 0.5, 4.6, 0.8 }, { 1, 6.6, 1 } }, clear = { { 0, 1 }, { 0.2, 0.55 }, { 0.6, 0.7 }, { 1, 1 } }, color = { WHITE }, life = { 0.6, 1 }, glow = 0.27, bright = 0.96, drag = 2, rise = 3, spin = 180, turn = 60 },
	Halo = { tex = "Glow", size = { { 0, 1.5 }, { 0.4, 4 }, { 1, 4.6 } }, clear = { { 0, 0.7 }, { 0.4, 0.45 }, { 1, 1 } }, color = { WHITE }, life = { 0.25, 0.35 }, glow = 0.5, bright = 0.55, z = 2 },
	Cocoon = { tex = "Glow", size = { { 0, 3 }, { 0.4, 4.4 }, { 1, 4.8 } }, clear = { { 0, 0.8 }, { 0.4, 0.4 }, { 1, 1 } }, color = { WHITE }, life = { 0.25, 0.35 }, glow = 0.45, bright = 0.55, z = 9 }, -- kén sáng phủ trước thân rồng lúc đổi hình
	Pure = { tex = "Glow", size = { { 0, 0.75, 0.2 }, { 0.3, 0.5, 0.15 }, { 1, 0 } }, clear = SPARK, color = { hex("FFFBE0"), hex("FFE08A"), hex("A9DB7A") }, life = { 0.2, 0.34 }, glow = 1, bright = 1.6, drag = 3 }, -- đốm sáng thanh tẩy, kéo đuôi
	Night = { tex = "Smoke", size = { { 0, 2 }, { 0.5, 5, 1 }, { 1, 7.5, 1.4 } }, clear = { { 0, 0.8 }, { 0.2, 0.5 }, { 0.6, 0.72 }, { 1, 1 } }, color = { hex("8A5FC0"), hex("4A3668"), hex("2C2140") }, life = { 0.7, 1.1 }, glow = 0.07, bright = 0.8, drag = 2, rise = 6, spin = 180, turn = 50, play = "OneShot" },
}
Soft.RECIPES = RECIPES
-- Hạt loé, vòng khí của từng hệ: cùng công thức, khác màu
local HUE: { [string]: { Color3 } } = {
	Fire = { hex("FFF4D0"), hex("FFAE45"), hex("E0481E") }, Ice = { hex("F4FDFF"), hex("9FDDFF"), hex("4E9FE0") },
	Storm = { hex("FFFDE8"), hex("FFE45C"), hex("8E6BE8") }, Wind = { hex("F6FFFB"), hex("A9F0D8"), hex("4FBFA4") },
	-- màu độ hiếm của trứng
	Common = { hex("FFFFFF"), hex("FFF3DC"), hex("D8C9A8") }, Rare = { hex("F0F9FF"), hex("6FBEFF"), hex("2F74D8") }, Epic = { hex("FBF4FF"), hex("C48BFF"), hex("7A3BD6") },
	Legendary = { hex("FFFBE6"), hex("FFD56B"), hex("E89A2C") }, Mythic = { hex("FFF4FA"), hex("FF9AC8"), hex("62C8F0") },
}
Soft.HUE = HUE
for element, colors in HUE do
	for _, name in { "Flash", "GroundRing", "Shock", "Mote", "Haze", "Halo", "Cocoon" } do
		local copy = table.clone(RECIPES[name])
		copy.color = colors
		RECIPES[element .. name] = copy
	end
end

local function numbers(keys: { { number } }, scale: number): NumberSequence
	local list = {}
	for i, k in keys do
		list[i] = NumberSequenceKeypoint.new(k[1], k[2] * scale, (k[3] or 0) * scale)
	end
	return NumberSequence.new(list)
end
local function colors(list: { Color3 }): ColorSequence
	if #list == 1 then
		return ColorSequence.new(list[1])
	end
	local keys = {}
	for i, c in list do
		keys[i] = ColorSequenceKeypoint.new((i - 1) / (#list - 1), c)
	end
	return ColorSequence.new(keys)
end

----------------------------------------------------------------- một Part giữ hết, kho vòi và dải
type Nozzle = { at: Attachment, emitter: ParticleEmitter, recipe: string, scale: number, dead: number, last: number, speed: number, spread: number }
type Strip = { a: Attachment, b: Attachment, beam: Beam, tex: string, used: number, w0: number, w1: number, clear: number, color: Color3? }
local host: Part? = nil
local idle: { [string]: { Nozzle } } = {}
local strips: { Strip } = {}
local lamps: { { at: Attachment, light: PointLight } } = {}

local function getHost(): Part
	local current = host
	if current and current.Parent then
		return current
	end
	local part = Instance.new("Part")
	part.Name = "HatMem"
	part.Size = Vector3.one
	part.Anchored = true
	part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = false, false, false, false
	part.Transparency = 1
	part.Parent = Workspace
	host = part
	table.clear(idle)
	table.clear(strips)
	table.clear(lamps)
	return part
end
Soft.host = getHost

local function newNozzle(name: string): Nozzle
	local r = RECIPES[name]
	local at = Instance.new("Attachment")
	local e = Instance.new("ParticleEmitter")
	e.Enabled = false
	e.Rate = 0
	local id, grid = image(r.tex)
	e.Texture = id
	if grid then
		e.FlipbookLayout = if grid == 2 then Enum.ParticleFlipbookLayout.Grid2x2 else Enum.ParticleFlipbookLayout.Grid4x4
		local play = r.play
		e.FlipbookMode = if play == "OneShot" then Enum.ParticleFlipbookMode.OneShot elseif play == "Random" then Enum.ParticleFlipbookMode.Random else Enum.ParticleFlipbookMode.Loop
		e.FlipbookStartRandom = play ~= "OneShot"
		e.FlipbookFramerate = NumberRange.new(if play then r.rate or 24 else 0) -- không khai play: mỗi hạt giữ một hình ngẫu nhiên
		e.FlipbookBlendFrames = play == "OneShot" or play == "Loop"
	end
	e.EmissionDirection = Enum.NormalId.Front
	e.Color = colors(r.color)
	e.Transparency = numbers(r.clear, 1)
	e.Lifetime = NumberRange.new(r.life[1], r.life[2])
	e.LightEmission = r.glow or 0
	e.LightInfluence = r.lit or 0
	e.Brightness = r.bright or 1
	e.Drag = r.drag or 0
	e.Acceleration = Vector3.new(0, r.rise or 0, 0)
	e.Rotation = NumberRange.new(-(r.spin or 0), r.spin or 0)
	e.RotSpeed = NumberRange.new(-(r.turn or 0), r.turn or 0)
	if r.squash then
		e.Squash = NumberSequence.new(r.squash)
	end
	e.Orientation = if r.along then Enum.ParticleOrientation.VelocityParallel elseif r.across then Enum.ParticleOrientation.VelocityPerpendicular else Enum.ParticleOrientation.FacingCamera
	e.ZOffset = r.z or 0
	e.Parent = at
	at.Parent = getHost()
	return { at = at, emitter = e, recipe = name, scale = 0, dead = 0, last = -1, speed = -1, spread = -1 }
end

local function takeNozzle(name: string, scale: number): Nozzle
	local list = idle[name]
	local now = os.clock()
	local found: Nozzle? = nil
	if list then
		for i, item in list do
			if item.dead <= now or item.scale == scale then -- cùng cỡ thì dùng tiếp được cả khi hạt cũ còn bay
				table.remove(list, i)
				found = item
				break
			end
		end
	end
	local nozzle = found or newNozzle(name)
	if nozzle.scale ~= scale then
		nozzle.scale = scale
		nozzle.emitter.Size = numbers(RECIPES[name].size, scale)
	end
	return nozzle
end

local function newStrip(): Strip
	local part = getHost()
	local a, b, beam = Instance.new("Attachment"), Instance.new("Attachment"), Instance.new("Beam")
	a.Parent, b.Parent = part, part
	beam.Attachment0, beam.Attachment1 = a, b
	beam.LightInfluence = 0
	beam.Enabled = false
	beam.Parent = part
	return { a = a, b = b, beam = beam, tex = "", used = 0, w0 = -1, w1 = -1, clear = -1, color = nil }
end

----------------------------------------------------------------- bộ vẽ của một hiệu ứng
-- style của beam: tex, w0/w1 bề rộng hai đầu, clear độ trong 0..1, color, glow, repeats (số stud mỗi vòng ảnh), slide (stud/giây ảnh chạy), bow (cong), fade0/fade1 (đầu nào tan hẳn)
export type Style = {
	tex: string, w0: number, w1: number, clear: number, color: Color3, glow: number?, bright: number?, repeats: number?, offset: number?,
	bow0: Vector3?, bow1: Vector3?, soft0: boolean?, soft1: boolean?, z: number?,
}
export type Soft = {
	emit: (recipe: string, pos: Vector3, dir: Vector3, n: number, speed: number, spread: number, scale: number?, exact: boolean?) -> (), -- exact: đúng n hạt, bất kể mức chất lượng
	beam: (slot: string, a: Vector3, b: Vector3, style: Style) -> (),
	flat: (slot: string, tex: string, center: Vector3, radius: number, turn: number, color: Color3, clear: number, glow: number?, right: Vector3?, up: Vector3?) -> (),
	light: (pos: Vector3, power: number, color: Color3, range: number?) -> (),
	finish: () -> (),
	close: () -> number, -- số giây nữa thì hạt cuối cùng tan
	fx: number, -- hệ số số lượng hạt
	big: number, -- ít hạt thì mỗi hạt to hơn để vẫn đủ hình
}
local random = Random.new()

-- Trần số hạt sống, hai sổ riêng: hơi thở và chiêu của mình (main); trúng đòn, hào quang, chiêu người khác (rest).
-- Quá mốc full thì bớt dần, tới cap thì thôi bắn thêm (hạt exact vẫn ra). Tách sổ để đánh cả đàn không làm chiêu đang tung mất hình.
type Ledger = { full: number, cap: number, dying: { [number]: number }, crowd: number, swept: number } -- dying: số hạt hết đời trong từng khoảng 0,1 giây
local SLOT = 0.1
local MAIN: Ledger = { full = 330, cap = 430, dying = {}, crowd = 0, swept = 0 }
local REST: Ledger = { full = 110, cap = 180, dying = {}, crowd = 0, swept = 0 }
local function room(book: Ledger): number
	local now = floor(os.clock() / SLOT)
	if now - book.swept > 50 then
		table.clear(book.dying)
		book.crowd, book.swept = 0, now
	end
	while book.swept < now do
		book.crowd -= book.dying[book.swept] or 0
		book.dying[book.swept] = nil
		book.swept += 1
	end
	return math.clamp((book.cap - book.crowd) / (book.cap - book.full), 0, 1)
end
local NEAR = 26 -- gần ống kính hơn chừng này stud thì hạt nhỏ lại, không lấp màn hình

local function ends(clear: number, soft0: boolean?, soft1: boolean?): NumberSequence
	if not soft0 and not soft1 then
		return NumberSequence.new(clear)
	end
	return NumberSequence.new({
		NumberSequenceKeypoint.new(0, if soft0 then 1 else clear), NumberSequenceKeypoint.new(0.22, clear),
		NumberSequenceKeypoint.new(0.7, clear), NumberSequenceKeypoint.new(1, if soft1 then 1 else clear),
	})
end

-- Tải trước mọi ảnh, thử lại thưa dần. Ảnh nào về sau thì bỏ vòi, dải đang rảnh để dựng lại với ảnh thật.
function Soft.fetch()
	for tex in TEX do
		late[tex] = Soft.own(tex) and true or nil
	end
	for try = 1, 7 do
		local back: { [string]: string } = {}
		for tex in late do
			back[ids["Vfx" .. tex]] = tex
		end
		local list = {}
		for id in back do
			local holder = Instance.new("ImageLabel") -- truyền chuỗi thì Roblox luôn báo Failure cho ảnh
			holder.Image = id
			table.insert(list, holder)
		end
		if #list == 0 then
			return
		end
		pcall(function()
			(ContentProvider :: any):PreloadAsync(list, function(id: string, status: Enum.AssetFetchStatus)
				local tex = back[id]
				if tex and status == Enum.AssetFetchStatus.Success then
					late[tex] = nil
					for name, pool in idle do
						if RECIPES[name].tex == tex then
							for _, nozzle in pool do
								nozzle.at:Destroy()
							end
							idle[name] = nil
						end
					end
					for _, s in strips do
						s.tex = ""
					end
				end
			end)
		end)
		if next(late) then
			task.wait(2 ^ try)
		end
	end
end

function Soft.open(fx: number, reduced: boolean, main: boolean?): Soft
	local book = if main then MAIN else REST
	local frame = 0
	local held: { [string]: { Nozzle } } = {}
	local bands: { [string]: Strip } = {}
	local lamp: { at: Attachment, light: PointLight }? = nil
	local lit = false
	local dead = 0
	local calm = if reduced then 0.6 else 1
	local camera = Workspace.CurrentCamera
	local lens = if camera then camera.CFrame.Position else Vector3.new(0, 1e6, 0)
	local soft = { fx = fx, big = math.clamp(fx, 0.12, 1) ^ -0.22 }

	function soft.emit(recipe: string, pos: Vector3, dir: Vector3, n: number, speed: number, spread: number, scale: number?, exact: boolean?)
		local count = if exact then floor(n + 0.5) else floor(n * fx * room(book) + random:NextNumber())
		if count <= 0 then
			return
		end
		-- cỡ theo bậc 30%: ít bậc thì kho vòi dùng lại được nhiều
		local near = if exact and RECIPES[recipe].across then 1 else -- vòng sát đất giữ đúng bán kính trúng
			 math.clamp(((pos - lens).Magnitude - 4) / (NEAR - 4), 0.15, 1)
		local size = 1.3 ^ floor(math.log((scale or 1) * near * (if exact then 1 else soft.big), 1.3) + 0.5)
		local key = recipe .. size
		local list = held[key]
		if not list then
			list = {}
			held[key] = list
		end
		local nozzle: Nozzle? = nil
		for _, item in list do
			if item.last ~= frame then
				nozzle = item
				break
			end
		end
		if not nozzle then
			nozzle = takeNozzle(recipe, size)
			table.insert(list, nozzle :: Nozzle)
		end
		local use = nozzle :: Nozzle
		local e = use.emitter
		use.last = frame
		use.at.WorldCFrame = if dir.Magnitude > 1e-3 then CFrame.lookAlong(pos, dir) else CFrame.new(pos)
		if use.speed ~= speed then
			use.speed = speed
			e.Speed = NumberRange.new(speed * 0.72, speed)
		end
		if use.spread ~= spread then
			use.spread = spread
			e.SpreadAngle = Vector2.new(spread, spread)
		end
		e:Emit(count)
		use.dead = os.clock() + RECIPES[recipe].life[2]
		local last = floor(use.dead / SLOT) + 1
		book.dying[last] = (book.dying[last] or 0) + count
		book.crowd += count
		dead = max(dead, use.dead)
	end

	local function band(slot: string, style: Style): Strip
		local s = bands[slot]
		if not s then
			s = table.remove(strips) or newStrip()
			bands[slot] = s
		end
		local beam = s.beam
		if s.tex ~= style.tex then
			s.tex = style.tex
			beam.Texture = image(style.tex)
		end
		if s.color ~= style.color then
			s.color = style.color
			beam.Color = ColorSequence.new(style.color)
		end
		if s.w0 ~= style.w0 or s.w1 ~= style.w1 then
			s.w0, s.w1 = style.w0, style.w1
			beam.Width0, beam.Width1 = style.w0, style.w1
		end
		local clear = floor((1 - (1 - style.clear) * calm) * 50 + 0.5) / 50
		if s.clear ~= clear then
			s.clear = clear
			beam.Transparency = ends(clear, style.soft0, style.soft1)
		end
		beam.LightEmission = style.glow or 1
		beam.Brightness = style.bright or 1
		beam.ZOffset = style.z or 0
		if s.used == 0 then
			beam.Enabled = true
		end
		s.used = frame
		return s
	end

	function soft.beam(slot: string, a: Vector3, b: Vector3, style: Style)
		local d = b - a
		if style.clear >= 0.98 or d.Magnitude < 0.05 then
			return
		end
		local s = band(slot, style)
		local beam = s.beam
		local t0, t1 = style.bow0 or d / 3, style.bow1 or d / 3 -- tiếp tuyến hai đầu
		s.a.WorldCFrame = CFrame.fromMatrix(a, t0.Unit, (if math.abs(t0.Unit.Y) > 0.99 then Vector3.xAxis else t0.Unit:Cross(Vector3.yAxis).Unit))
		s.b.WorldCFrame = CFrame.fromMatrix(b, t1.Unit, (if math.abs(t1.Unit.Y) > 0.99 then Vector3.xAxis else t1.Unit:Cross(Vector3.yAxis).Unit))
		beam.CurveSize0, beam.CurveSize1 = t0.Magnitude, t1.Magnitude
		beam.FaceCamera = true
		beam.Segments = if style.bow0 then 14 elseif style.soft0 or style.soft1 then 10 else 1 -- độ trong chỉ đổi tại mép từng đốt
		beam.TextureMode = Enum.TextureMode.Stretch
		beam.TextureLength = max(0.2, d.Magnitude / (style.repeats or d.Magnitude))
		beam.TextureSpeed = 0
		beam:SetTextureOffset((style.offset or 0) % 1)
	end

	-- ảnh vuông nằm trong mặt phẳng (right, up), mặc định trải trên đất
	function soft.flat(slot: string, tex: string, center: Vector3, radius: number, turn: number, color: Color3, clear: number, glow: number?, right: Vector3?, up: Vector3?)
		if clear >= 0.98 or radius < 0.05 then
			return
		end
		local s = band(slot, { tex = tex, w0 = radius * 2, w1 = radius * 2, clear = clear, color = color, glow = glow or 0.85 })
		local x, y = right or Vector3.xAxis, up or -Vector3.zAxis
		local along = x * math.cos(turn) + y * math.sin(turn)
		local side = y * math.cos(turn) - x * math.sin(turn)
		s.a.WorldCFrame = CFrame.fromMatrix(center - along * radius, along, side)
		s.b.WorldCFrame = CFrame.fromMatrix(center + along * radius, along, side)
		local beam = s.beam
		beam.CurveSize0, beam.CurveSize1 = 0, 0
		beam.FaceCamera = false
		beam.Segments = 1
		beam.TextureMode = Enum.TextureMode.Stretch
		beam.TextureLength = 1
		beam.TextureSpeed = 0
		beam:SetTextureOffset(0)
	end

	function soft.light(pos: Vector3, power: number, color: Color3, range: number?)
		local l = lamp
		if not l then
			if power <= 0.02 then
				return
			end
			l = table.remove(lamps)
			if not l then
				local at, light = Instance.new("Attachment"), Instance.new("PointLight")
				light.Shadows = false
				light.Enabled = false
				light.Parent = at
				at.Parent = getHost()
				l = { at = at, light = light }
			end
			lamp = l
		end
		local on = l :: { at: Attachment, light: PointLight }
		on.at.WorldPosition = pos
		on.light.Color = color
		on.light.Range = range or 20
		on.light.Brightness = power * 0.45 * calm
		on.light.Enabled = power > 0.02
		lit = true
	end

	function soft.finish()
		for _, s in bands do
			if s.used ~= frame and s.used ~= 0 then
				s.beam.Enabled = false
				s.used = 0
			end
		end
		if lamp and not lit then
			(lamp :: any).light.Enabled = false
		end
		lit = false
		frame += 1
		if camera then
			lens = camera.CFrame.Position
		end
	end
	frame = 1

	function soft.close(): number
		for _, list in held do
			for _, nozzle in list do
				local pool = idle[nozzle.recipe]
				if not pool then
					pool = {}
					idle[nozzle.recipe] = pool
				end
				nozzle.last = -1
				table.insert(pool, nozzle)
			end
		end
		table.clear(held)
		for _, s in bands do
			s.beam.Enabled = false
			s.used, s.clear = 0, -1
			table.insert(strips, s)
		end
		table.clear(bands)
		if lamp then
			(lamp :: any).light.Enabled = false
			table.insert(lamps, lamp :: any)
			lamp = nil
		end
		return max(0, dead - os.clock())
	end
	return soft :: Soft
end

-- Vẽ mỗi ảnh dải một chấm li ti trước ống kính: ảnh vào bộ nhớ hình trước, lúc dùng thật không hiện ô trắng
function Soft.hold(soft: Soft)
	local camera = Workspace.CurrentCamera
	if camera then
		for i, tex in { "Ring", "Swirl", "Drum", "Scorch", "Frost", "Stream", "Bolt" } do
			soft.flat("hold" .. i, tex, camera.CFrame * Vector3.new(i * 0.2 - 0.8, 0, -8), 0.06, 0, WHITE, 0.9, 0, camera.CFrame.RightVector, camera.CFrame.UpVector)
		end
	end
end
function Soft.prime()
	local soft = Soft.open(1, false)
	for _ = 1, 90 do
		Soft.hold(soft)
		soft.finish()
		task.wait()
	end
	soft.close()
end

-- Dựng sẵn vòi cho một nhóm công thức để lần tung đầu không khựng
function Soft.warm(names: { string })
	for _, name in names do
		local pool = idle[name]
		if not pool then
			pool = {}
			idle[name] = pool
		end
		if #pool == 0 then
			table.insert(pool, newNozzle(name))
		end
	end
end

return Soft
