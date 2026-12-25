--!strict
-- Recipes: công thức phối tiếng. Mỗi tiếng là 1-5 lớp bản thu thật (Library) chồng nhau: cú chạm (kêu ngay), thân, trầm, đuôi, không gian.
-- Bảng admin "Âm A/B": A = công thức này, B = tiếng cũ (gói cũ, SoundPool.sourceOf). Dương chốt A nhóm nào thì gỡ tiếng cũ nhóm đó.
-- Độ to mọi bản thu đã cân bằng số đo RMS trong Library, nên volume ở đây là tỉ lệ giữa các lớp (1 = lớp chính).
local Library = require(script.Parent.Library)

local Recipes = {}

export type Source = { id: string, speed: number, volume: number, from: number, to: number, real: boolean, slow: boolean, vary: number?, eq: { number }?, drive: number?, fade: number? }
export type Layer = { at: number, sources: { Source } }
export type Choice = "A" | "B"

type Options = { at: number?, volume: number?, pitch: number?, vary: number?, eq: { number }?, drive: number?, skip: number?, cut: number?, fade: number? }

local LOUD = 0.25 -- RMS chung sau khi cân
local MAX_GAIN = 8 -- bản thu quá khẽ (rừng sớm mai) cũng chỉ kéo lên chừng này

-- Một lớp: "Khóa1 Khóa2 Khóa3" là các bản thu thay phiên nhau (không lặp lại bản vừa phát) và cách xử lý.
--   at: trễ (giây); pitch: tốc độ phát, dưới 1 là trầm và to xác hơn; vary: lệch cao độ ngẫu nhiên; eq: { trầm, trung, cao } dB; drive: méo 0..1;
--   skip: bỏ thêm ngần ấy giây đầu (bản thu to lên chậm); cut: chỉ dùng ngần ấy giây (của file) tính từ chỗ bắt đầu; fade: nhỏ dần ở cuối (giây)
local function layer(keys: string, options: Options?): Layer
	local o: Options = options or {}
	local sources: { Source } = {}
	for key in string.gmatch(keys, "%S+") do
		local take = Library[key]
		if not take then
			error("Recipes: Library không có " .. key)
		end
		local from = take.from + (o.skip or 0)
		local to = if o.cut then math.min(take.to, from + o.cut) else take.to
		-- Đỉnh sóng không vượt 0,9 để không vỡ tiếng
		local gain = math.min(LOUD / take.loud, 0.9 / take.peak, MAX_GAIN)
		table.insert(sources, {
			id = "rbxassetid://" .. take.id, from = from, to = to, real = true, slow = false,
			speed = o.pitch or 1, volume = (o.volume or 1) * gain, vary = o.vary or 0.04, eq = o.eq, drive = o.drive, fade = o.fade or 0.12,
		})
	end
	return { at = o.at or 0, sources = sources }
end

local book: { [string]: { group: string, layers: { Layer } } } = {}
Recipes.book = book
Recipes.names = {} :: { string } -- theo thứ tự viết dưới đây: cũng là thứ tự nạp trước
Recipes.GROUPS = { "Wind", "Roar", "Egg", "Hit", "Moment", "Breath", "Skill", "Hợp Hơi", "Mob", "Boss", "Ui", "Bước chân", "Rừng, nền" } -- thứ tự trong bảng admin
Recipes.SAMPLE = { -- tiếng nghe thử khi đổi phương án
	Wind = "FlightWindHi", Roar = "AdultRoar", Egg = "EggBurst", Hit = "HitFireHeavy", Moment = "EvolveReveal", Breath = "BreathLoopFire", Skill = "FireBallBlast",
	["Hợp Hơi"] = "FusionPair_ThunderSpout", Mob = "TreTramDotStrike", Boss = "BossSlam", Ui = "UiBuy", ["Bước chân"] = "MountLand", ["Rừng, nền"] = "AreaSuoiDomDom",
} :: { [string]: string }
local choice: { [string]: Choice } = {}
-- Nhân thêm cho cả nhóm để tiếng mới to ngang tiếng cũ (đo bằng art/audio/do_tron.luau). Nén của Roblox vào chậm 0,1 giây nên đỉnh cả tiếng phải giữ quanh 1,2
local BOOST: { [string]: number } = { Roar = 1.35, Egg = 1.5, Moment = 1.5, Breath = 1.15, Skill = 1.15, ["Hợp Hơi"] = 1.35, Mob = 1.35, Boss = 1.3, Ui = 1.4, ["Bước chân"] = 1.6 }

local group = ""
local function add(name: string, ...: Layer)
	for _, item in { ... } do
		for _, source in item.sources do
			source.volume *= BOOST[group] or 1
		end
	end
	book[name] = { group = group, layers = { ... } }
	table.insert(Recipes.names, name)
end

---------------------------------------------------------------- Trúng đòn: chạm, chất hệ, trầm, vụn
group = "Hit"
add("HitFireLight", layer("Flame1 Flame2 Flame3", { pitch = 0.9, eq = { -2, 3, 0 }, cut = 0.4, fade = 0.15, vary = 0.07 }), layer("BodyHit1 BodyHit2 BodyHit4", { pitch = 1.1, volume = 0.42 }))
add("HitIceLight", layer("IceShatter1 IceShatter4 IceShatter3", { pitch = 1.12, volume = 0.85, eq = { 0, 1, -6 }, cut = 0.3, vary = 0.07 }), layer("BodyHit1 BodyHit2 BodyHit4", { pitch = 1.1, volume = 0.42 }))
add("HitStormLight", layer("Zap2 Zap3 Zap4 Zap5", { pitch = 0.72, volume = 0.75, eq = { 0, 4, -9 }, cut = 0.35, vary = 0.07 }), layer("BodyHit1 BodyHit2 BodyHit4", { volume = 0.42 }))
add("HitWindLight", layer("BambooSwish3 BambooSwish4 BambooSwish6", { pitch = 0.85, vary = 0.08 }), layer("BodyHit1 BodyHit3 BodyHit4", { pitch = 1.05, volume = 0.42, cut = 0.35 }))
add("HitFireHeavy",
	layer("SharpPunch1 SharpPunch2 SharpPunch3", { pitch = 0.85, eq = { 0, 3, -2 } }),
	layer("FireBall2 FireBall3 FireBall4", { pitch = 0.9, eq = { -4, 5, 2 }, cut = 1.1, fade = 0.4 }),
	layer("MetalWhomp1 MetalWhomp2 MetalWhomp3", { pitch = 0.75, volume = 0.4 }),
	layer("FlameLick1 FlameLick2", { at = 0.1, pitch = 0.85, volume = 0.45, fade = 0.3 }))
add("HitIceHeavy",
	layer("SharpPunch1 SharpPunch2 SharpPunch3", { pitch = 0.9, eq = { 0, 3, -4 } }),
	layer("IceShatter2 IceShatter3 IceShatter6", { pitch = 0.82, volume = 0.75, eq = { 0, 0, -5 }, cut = 1 }),
	layer("MetalWhomp1 MetalWhomp2 MetalWhomp3", { pitch = 0.85, volume = 0.4 }),
	layer("IceBits1 IceBits2", { at = 0.12, pitch = 0.8, volume = 0.3, eq = { 0, 0, -9 }, cut = 0.9, fade = 0.4 }))
add("HitStormHeavy",
	layer("SharpPunch1 SharpPunch2 SharpPunch3", { pitch = 0.9, eq = { 0, 3, -4 } }),
	layer("StaticZap1 StaticZap2", { pitch = 0.8, volume = 0.9, eq = { 0, 0, -4 }, cut = 1, fade = 0.4 }),
	layer("Flash1 Flash2 Flash3", { pitch = 0.55, volume = 0.35, eq = { 0, 4, -11 }, cut = 0.4 }),
	layer("MetalWhomp1 MetalWhomp2 MetalWhomp3", { pitch = 0.7, volume = 0.45 }))
add("HitWindHeavy",
	layer("SharpPunch1 SharpPunch2 SharpPunch3", { pitch = 0.95, eq = { 0, 3, -3 } }),
	layer("AiryPass1 AiryPass2 AiryPass4", { pitch = 0.75, volume = 0.75 }),
	layer("MetalWhomp1 MetalWhomp2 MetalWhomp3", { pitch = 0.9, volume = 0.45 }),
	layer("BoomPass1 BoomPass2 BoomPass3", { at = 0.04, volume = 0.45, cut = 1.3, fade = 0.5 }))
add("PlayerHurt",
	layer("PunchThud1 PunchThud2 PunchThud3", { pitch = 0.95 }),
	layer("BodyFall2 BodyFall3 BodyFall4", { pitch = 1.1, volume = 0.95, cut = 0.35 }),
	layer("SubBoom1 SubBoom2", { pitch = 1.3, volume = 0.35, cut = 0.6, fade = 0.3 }))
add("Heartbeat", layer("Whomp1 Whomp2", { pitch = 0.95 }), layer("Whomp4", { at = 0.17, pitch = 0.85, volume = 0.75 }))
add("PlayerDown",
	layer("BodyFall2", { pitch = 0.85 }),
	layer("SubBoom1", { pitch = 0.8, volume = 0.7, fade = 0.5 }),
	layer("LionTired4", { at = 0.12, pitch = 0.7, volume = 0.5, eq = { 2, 0, -8 }, fade = 0.6 }),
	layer("Foliage3", { at = 0.05, pitch = 0.8, volume = 0.25, eq = { 0, 0, -8 } }))
add("PlayerUp",
	layer("Suck1 Suck3", { pitch = 0.9, volume = 0.7 }),
	layer("Chimes4", { at = 0.1, pitch = 0.9, volume = 0.45, eq = { 0, 0, -5 }, cut = 1.8, fade = 0.8 }),
	layer("CubRoar1", { at = 0.35, pitch = 1.1, volume = 0.45, skip = 0.3 }))

---------------------------------------------------------------- Tiếng rồng: thú lớn hạ cao độ theo tuổi, trộn nhiều loài cho khỏi nhận ra con nào
group = "Roar"
add("AdultRoar",
	layer("LionLunge1 LionLunge2 TigerRoar4", { pitch = 0.62, eq = { 0, 4, -5 }, drive = 0.1, skip = 0.1, cut = 2.2, fade = 0.7 }),
	layer("CrabMonster2 BeastMix3", { at = 0.05, pitch = 0.5, volume = 0.65, eq = { 0, 2, -10 }, skip = 0.25, cut = 1.8, fade = 0.8 }),
	layer("ElephantRoar4 ElephantRoar5", { at = 0.1, pitch = 0.55, volume = 0.4, eq = { 2, -3, -14 }, cut = 2, fade = 0.9 }),
	layer("ThunderLow1 ThunderLow2", { at = 0.08, pitch = 0.7, volume = 0.45, eq = { 2, -4, -16 }, cut = 2.7, fade = 1.2 }))
add("AdultGrowl",
	layer("LionSnarl1 LionSnarl2 LionSnarl3", { pitch = 0.58, eq = { 1, 3, -7 }, skip = 0.12, cut = 1.5, fade = 0.5 }),
	layer("LionTired1 LionTired2 LionTired4", { at = 0.06, pitch = 0.5, volume = 0.65, eq = { 4, -3, -14 }, cut = 1.2, fade = 0.5 }),
	layer("ThunderLow4 ThunderLow6", { pitch = 0.6, volume = 0.35, eq = { 2, -4, -16 }, cut = 1.3, fade = 0.6 }))
add("AdultBreathe",
	layer("LionTired1 LionTired2 LionTired3", { pitch = 0.55, volume = 0.9, eq = { 3, -2, -10 }, cut = 1.4, fade = 0.5 }),
	layer("BullBreath1 BullBreath2", { at = 0.05, pitch = 0.45, volume = 0.4, eq = { 0, 0, -8 }, fade = 0.3 }))
add("YouthCall",
	layer("LionBlast2 LionBlast4 LionLunge3", { pitch = 0.88, eq = { -2, 3, -4 }, cut = 1.7, fade = 0.4 }),
	layer("CubRoar1 CubRoar4", { at = 0.03, pitch = 0.75, volume = 0.7, skip = 0.3, cut = 1.1, fade = 0.3 }),
	layer("LionSnarl1 LionSnarl2", { at = 0.08, pitch = 0.75, volume = 0.4, eq = { 3, 0, -9 }, cut = 1.3, fade = 0.5 }))
add("BabyChirp",
	layer("CubRoar2 CubRoar3 CubRoar4 CubRoar6", { pitch = 1.32, volume = 0.9, vary = 0.07, skip = 0.35, cut = 0.8 }),
	layer("Whinny3 Whinny4 Whinny5", { at = 0.03, pitch = 0.72, volume = 0.18, eq = { 0, 0, -9 }, vary = 0.07 }))
add("BabyPeek", layer("CubGrowl1 CubGrowl2 CubGrowl3", { pitch = 1.42, vary = 0.06, cut = 0.8, fade = 0.2 }), layer("Whinny5 Whinny6", { at = 0.1, pitch = 0.7, volume = 0.15, eq = { 0, 0, -9 } }))
add("BabyShake",
	layer("FoliageCrunch1 FoliageCrunch3", { pitch = 1.1, volume = 0.45, eq = { 0, 0, -6 }, cut = 0.6 }),
	layer("CubGrowl2 CubGrowl4", { at = 0.08, pitch = 1.5, volume = 0.9, cut = 0.8, fade = 0.2 }),
	layer("Shell1 Shell2", { pitch = 1.2, volume = 0.35, eq = { 0, 0, -6 }, cut = 0.7 }))

---------------------------------------------------------------- Gió bay: tầng thấp ù êm, tầng cao lộng; dải cao cắt hẳn để không rít
group = "Wind"
add("FlightWindLo", layer("CloudSwirl2", { pitch = 0.82, eq = { 0, 0, -12 } }), layer("Plasma2", { pitch = 0.62, volume = 0.5, eq = { 0, -2, -16 } }))
add("FlightWindHi",
	layer("Plasma1", { pitch = 0.82, volume = 0.9, eq = { -2, 0, -10 } }),
	layer("WaterWake1", { pitch = 0.62, volume = 0.45, eq = { -4, 0, -14 } }),
	layer("CloudSwirl1", { pitch = 0.95, volume = 0.6, eq = { 2, -3, -18 }, cut = 31 }))
add("FlightSwoosh",
	layer("AiryPass1 AiryPass2 AiryPass4", { pitch = 0.72, eq = { 2, 0, -6 }, vary = 0.08, fade = 0.3 }),
	layer("BoomPass1 BoomPass2 BoomPass3", { volume = 0.5, cut = 1.6, fade = 0.6 }),
	layer("ClothFlap2 ClothFlap3 ClothFlap4", { at = 0.12, pitch = 0.6, volume = 0.4 }))

---------------------------------------------------------------- Trứng: rơm, vỏ dày, vụn
group = "Egg"
add("EggShake",
	layer("FoliageCrunch1 FoliageCrunch2 FoliageCrunch3", { pitch = 0.8, volume = 0.5, eq = { 0, 0, -7 }, cut = 0.5, fade = 0.2 }),
	layer("Shell1 Shell2 Shell3", { pitch = 0.9, volume = 0.8, eq = { 2, 0, -5 }, cut = 0.8, fade = 0.25 }),
	layer("Whomp1 Whomp2 Whomp3", { pitch = 1.1, volume = 0.6 }))
add("EggCrack1",
	layer("EggCrunch1 EggCrunch2", { pitch = 0.78, volume = 0.8, eq = { 2, 3, -6 } }),
	layer("Shale3", { volume = 0.6, cut = 0.35 }),
	layer("Whomp2", { volume = 0.5 }))
add("EggCrack2",
	layer("EggCrunch4 EggCrunch3", { pitch = 0.7, volume = 0.8, eq = { 2, 3, -7 } }),
	layer("Shale2", { pitch = 0.85, volume = 0.8 }),
	layer("BodyHit2", { pitch = 0.9, volume = 0.6 }),
	layer("Shell1", { at = 0.12, volume = 0.4, eq = { 0, 0, -5 } }))
add("EggCrack3",
	layer("EggCrunch2", { pitch = 0.62, volume = 0.8, eq = { 2, 3, -8 } }),
	layer("Shale5", { pitch = 0.75 }),
	layer("MetalWhomp1", { pitch = 0.9, volume = 0.6 }),
	layer("Shell4", { at = 0.15, pitch = 0.95, volume = 0.45, eq = { 0, 0, -6 }, cut = 1, fade = 0.4 }))
add("EggHold", layer("EnergyRumble", { pitch = 1.15, volume = 0.9, eq = { 0, 0, -8 } }), layer("MagicFlight", { pitch = 0.5, volume = 0.3, eq = { 0, 2, -14 } }))
add("EggBurst",
	layer("Shale1", { pitch = 0.72 }),
	layer("PowerBoom3", { pitch = 1.05, volume = 0.65, fade = 0.3 }),
	layer("SubBoom2", { volume = 0.65, fade = 0.4 }),
	layer("EggCrunch6", { at = 0.05, pitch = 0.8, volume = 0.45, eq = { 0, 2, -8 }, cut = 2.2, fade = 0.9 }),
	layer("Chimes3", { at = 0.15, pitch = 0.85, volume = 0.25, eq = { 0, 0, -8 }, cut = 2, fade = 0.9 }))
add("HatchReveal_Common",
	layer("Whomp4", { pitch = 0.9, volume = 0.8 }),
	layer("Chimes4", { volume = 0.5, eq = { 0, 0, -6 }, cut = 2, fade = 1 }),
	layer("Suck3", { pitch = 0.8, volume = 0.4 }))
add("HatchReveal_Rare",
	layer("MetalWhomp3", { pitch = 0.85, volume = 0.8 }),
	layer("Chimes4", { pitch = 0.9, volume = 0.5, eq = { 0, 0, -6 }, cut = 2.4, fade = 1 }),
	layer("Shimmer3", { at = 0.08, pitch = 0.75, volume = 0.3, eq = { 0, 3, -10 }, cut = 2, fade = 1 }),
	layer("AiryPass2", { pitch = 0.7, volume = 0.5 }))
add("HatchReveal_Epic",
	layer("SubBoom1", { volume = 0.9, fade = 0.5 }),
	layer("GongWhoosh2", { pitch = 0.85, volume = 0.6, fade = 0.6 }),
	layer("Shimmer1", { at = 0.1, pitch = 0.65, volume = 0.3, eq = { 0, 3, -11 }, fade = 1 }),
	layer("Chimes3", { at = 0.2, pitch = 0.85, volume = 0.35, eq = { 0, 0, -7 }, cut = 3.4, fade = 1.2 }))
add("HatchReveal_Legendary",
	layer("PowerBoom3", { pitch = 0.85, volume = 0.9, fade = 0.4 }),
	layer("Gong1", { pitch = 0.85, volume = 0.6, cut = 3.4, fade = 1.8 }),
	layer("Cymbal3", { pitch = 0.75, volume = 0.35, eq = { 0, 0, -10 }, cut = 3, fade = 1.5 }),
	layer("Shimmer4", { at = 0.15, pitch = 0.7, volume = 0.3, eq = { 0, 3, -11 }, cut = 2.8, fade = 1.2 }),
	layer("CrabMonster2", { at = 0.25, pitch = 0.6, volume = 0.3, eq = { 3, -2, -12 }, cut = 1.8, fade = 0.8 }))
add("HatchReveal_Mythic",
	layer("PowerBoom2", { pitch = 0.95, cut = 4, fade = 1.5 }),
	layer("Gong2", { pitch = 0.65, volume = 0.6, cut = 2.8, fade = 1.6 }),
	layer("Cymbal3", { pitch = 0.62, volume = 0.35, eq = { 0, 0, -11 }, cut = 2.7, fade = 1.5 }),
	layer("Shimmer2", { at = 0.2, pitch = 0.75, volume = 0.3, eq = { 0, 3, -12 }, cut = 3.2, fade = 1.4 }),
	layer("ThunderLion1", { at = 0.25, pitch = 0.65, volume = 0.45, eq = { 3, -2, -12 }, cut = 2.7, fade = 1.2 }))

---------------------------------------------------------------- Lên cấp, tiến hóa, quà
group = "Moment"
add("LevelUp",
	layer("Gong3", { pitch = 1.05, volume = 0.75, eq = { 2, 0, -7 }, fade = 0.5 }),
	layer("SubBoom2", { pitch = 1.15, volume = 0.7, fade = 0.4 }),
	layer("Chimes4", { at = 0.08, pitch = 1.05, volume = 0.45, eq = { 0, 0, -6 }, fade = 1 }),
	layer("Cymbal2", { pitch = 0.75, volume = 0.3, eq = { 0, 0, -10 }, fade = 0.4 }),
	layer("AiryPass4", { pitch = 0.75, volume = 0.45 }))
-- Hai lớp dâng: đỉnh ở giây 2,2 (Thiếu niên hiện ra) và 3,1 (Trưởng thành)
add("EvolveStart",
	layer("EnergyRumble", { volume = 0.8, eq = { 2, 0, -8 }, cut = 3.4, fade = 0.5 }),
	layer("Suction2", { at = 0.5, volume = 0.6, eq = { 0, 0, -6 }, cut = 1.9, fade = 0.2 }),
	layer("CymbalSwell2", { pitch = 1.25, volume = 0.7, eq = { 0, 0, -6 }, fade = 0.2 }),
	layer("Chimes3", { at = 0.2, pitch = 0.75, volume = 0.25, eq = { 0, 0, -8 }, cut = 2.8, fade = 1 }))
add("EvolveReveal",
	layer("PowerBoom1", { eq = { -1, 2, 0 }, pitch = 0.88, fade = 0.9 }),
	layer("SonicBoom1", { volume = 0.6, fade = 0.7 }),
	layer("Cymbal3", { pitch = 0.75, volume = 0.35, eq = { 0, 0, -10 }, cut = 3.2, fade = 1.6 }),
	layer("Shimmer2", { at = 0.15, pitch = 0.75, volume = 0.28, eq = { 0, 3, -12 }, cut = 3.2, fade = 1.4 }),
	layer("ThunderLow1", { at = 0.1, pitch = 0.75, volume = 0.5, eq = { 2, -3, -14 }, cut = 3, fade = 1.2 }))
add("XpTick", layer("TempleSmall1 TempleSmall2 TempleSmall3", { pitch = 0.85, volume = 0.8, vary = 0.01 }), layer("Triangle1", { pitch = 0.5, volume = 0.12, eq = { 0, 0, -8 }, vary = 0.01 }))
-- Cao độ leo thang tới gấp 4 lần: bản gốc hạ sẵn để vảy cuối không chói
add("Gold", layer("Coin1 Coin2 Coin4", { pitch = 0.5, volume = 0.8, eq = { 0, 2, -6 }, vary = 0.02, cut = 0.5, fade = 0.2 }), layer("TempleSoft1 TempleSoft3 TempleSoft5", { pitch = 0.7, volume = 0.45, vary = 0.02 }))
add("Heart", layer("CubGrowl2", { pitch = 1.35, volume = 0.7, cut = 0.6, fade = 0.2 }), layer("Chimes4", { pitch = 1.05, volume = 0.45, eq = { 0, 0, -6 }, cut = 1.4, fade = 0.7 }))

---------------------------------------------------------------- Hơi thở: mồi, thân lặp, tắt
group = "Breath"
add("BreathStartFire",
	layer("Flame1 Flame2 Flame3", { pitch = 0.78, eq = { 0, 2, 0 } }),
	layer("FireBall2 FireBall4", { volume = 0.7, eq = { -3, 4, 1 }, cut = 1, fade = 0.4 }),
	layer("LionBlast1 LionBlast3", { pitch = 0.55, volume = 0.4, eq = { 3, 0, -10 }, cut = 0.6, fade = 0.4 }))
add("BreathLoopFire", layer("FireWhooshLoop", { pitch = 0.9, eq = { 0, 2, 0 } }), layer("MachoFire", { pitch = 0.95, volume = 0.6, eq = { -5, 5, 2 } }), layer("LavaFire", { pitch = 0.8, volume = 0.35, eq = { 0, 0, -4 } }))
add("BreathEndFire", layer("FlameLick1 FlameLick2", { pitch = 0.82, eq = { -2, 3, 0 }, skip = 0.15, fade = 0.4 }), layer("SteamAir1", { pitch = 0.7, volume = 0.2, eq = { 0, 2, -10 }, cut = 0.7, fade = 0.4 }))
add("BreathStartIce",
	layer("Suck1 Suck3", { pitch = 0.95, eq = { 0, 0, -3 } }),
	layer("IceShatter1 IceShatter3", { pitch = 1.1, volume = 0.6, eq = { 0, 0, -6 }, cut = 0.4 }),
	layer("LionBlast1 LionBlast3", { pitch = 0.6, volume = 0.35, eq = { 3, 0, -10 }, cut = 0.6, fade = 0.4 }))
add("BreathLoopIce", layer("WaterWake2", { pitch = 0.95, eq = { -2, 0, -5 } }), layer("MagicFlight", { pitch = 0.6, volume = 0.5, eq = { 0, 2, -12 } }), layer("IceFreeze2", { pitch = 0.85, volume = 0.18, eq = { 0, 0, -10 } }))
add("BreathEndIce", layer("SteamAir1", { pitch = 0.8, volume = 0.9, eq = { 0, 3, -10 }, cut = 1, fade = 0.5 }), layer("IceBits1 IceBits2", { at = 0.05, pitch = 0.95, volume = 0.5, eq = { 0, 0, -9 }, cut = 0.7, fade = 0.3 }))
add("BreathStartStorm",
	layer("StaticZap2 StaticZap1", { pitch = 0.95, eq = { 0, 0, -4 }, cut = 0.9, fade = 0.4 }),
	layer("Zap2 Zap5", { pitch = 0.65, volume = 0.4, eq = { 0, 4, -10 } }),
	layer("LionBlast1 LionBlast3", { pitch = 0.6, volume = 0.35, eq = { 3, 0, -10 }, cut = 0.6, fade = 0.4 }))
add("BreathLoopStorm", layer("MagicGlow", { pitch = 0.8, volume = 0.85, eq = { 0, 0, -9 } }), layer("ForceField", { volume = 0.75 }), layer("PowerLine", { pitch = 0.75, volume = 0.3, eq = { 0, 3, -12 } }))
add("BreathEndStorm", layer("Zap3 Zap4", { pitch = 0.62, volume = 0.9, eq = { 0, 4, -10 } }), layer("Whomp4", { volume = 0.5 }))
add("BreathStartWind",
	layer("BambooSwish3 BambooSwish4", { pitch = 0.65 }),
	layer("AiryPass1 AiryPass4", { pitch = 0.85, volume = 0.9 }),
	layer("LionBlast1 LionBlast3", { pitch = 0.6, volume = 0.35, eq = { 3, 0, -10 }, cut = 0.6, fade = 0.4 }))
add("BreathLoopWind", layer("Plasma1", { pitch = 1.05, eq = { 0, 0, -6 } }), layer("CloudSwirl3", { pitch = 1.2, volume = 0.65, eq = { 0, 0, -10 } }), layer("WaterWake1", { pitch = 0.8, volume = 0.4, eq = { -4, 0, -10 } }))
add("BreathEndWind", layer("AiryPass2 AiryPass5", { pitch = 0.8, skip = 0.12, fade = 0.4 }), layer("BoomPass2", { volume = 0.3, cut = 1, fade = 0.4 }))
add("BreathEmpty",
	layer("LionTired3 LionTired2", { pitch = 0.8, volume = 0.8, eq = { 2, 0, -8 }, cut = 0.8, fade = 0.3 }),
	layer("SteamAir1", { pitch = 0.75, volume = 0.3, eq = { 0, 3, -10 }, cut = 0.8, fade = 0.5 }),
	layer("TempleSmall1", { pitch = 0.55, volume = 0.5 }))
add("BreathReady", layer("Suck2 Suck1", { pitch = 1.15, volume = 0.7 }), layer("TempleSmall2", { at = 0.1, pitch = 0.95, volume = 0.6 }))

---------------------------------------------------------------- Chiêu: tung (Cast) và nổ (Blast)
group = "Skill"
add("FireBallCast",
	layer("Flame1 Flame2 Flame3", { pitch = 0.72, eq = { 0, 3, 0 } }),
	layer("BoomPass1 BoomPass2 BoomPass3", { pitch = 1.2, volume = 0.35, cut = 1.6, fade = 0.6 }),
	layer("LionBlast1 LionBlast2 LionBlast3", { pitch = 0.5, volume = 0.4, eq = { 3, 0, -10 }, cut = 0.6, fade = 0.4 }))
add("FireBallBlast",
	layer("DirtBoom2 DirtBoom3 DirtBoom4", { pitch = 0.85, eq = { 0, 2, -3 }, cut = 1.1, fade = 0.4 }),
	layer("FireBall2 FireBall3 FireBall4", { pitch = 0.75, eq = { -4, 5, 1 }, fade = 0.4 }),
	layer("SonicBoom1", { volume = 0.45, cut = 1.2, fade = 0.5 }),
	layer("RockTumble3", { at = 0.2, volume = 0.25, cut = 1.3, fade = 0.6 }))
add("FireCoilCast",
	layer("Flame2 Flame3 Flame1", { pitch = 0.68, eq = { 0, 3, 0 } }),
	layer("FireWhoosh2 FireWhoosh4", { volume = 0.8, eq = { -5, 5, 2 }, cut = 1.6, fade = 0.6 }),
	layer("LionSnarl1 LionSnarl2", { pitch = 0.55, volume = 0.35, eq = { 3, 0, -10 }, cut = 0.8, fade = 0.4 }))
add("FireCoilBlast",
	layer("PowerBoom3", { pitch = 1, eq = { -2, 4, 0 }, fade = 0.3 }),
	layer("FireBall4 FireBall2 FireBall3", { pitch = 0.7, eq = { -4, 5, 1 }, fade = 0.5 }),
	layer("FireWhoosh2 FireWhoosh4", { pitch = 0.8, volume = 0.6, eq = { -4, 5, 2 }, cut = 1.8, fade = 0.8 }),
	layer("SubBoom1 SubBoom2", { volume = 0.35, fade = 0.4 }))
add("WindBladeCast",
	layer("BambooSwish4 BambooSwish3 BambooSwish6", { pitch = 0.75 }),
	layer("SwordSwish1", { pitch = 0.62, volume = 0.45, eq = { 0, 0, -10 }, vary = 0.08 }),
	layer("AiryPass1 AiryPass2 AiryPass4", { pitch = 0.95, volume = 0.65 }))
add("WindBladeBlast",
	layer("WoodChop1 WoodChop3 WoodChop4", { pitch = 0.8, eq = { 2, 0, -5 } }),
	layer("Slash1 Slash2", { pitch = 0.65, volume = 0.45, eq = { 0, 2, -10 } }),
	layer("AiryPass4 AiryPass1 AiryPass2", { pitch = 0.8, volume = 0.6 }),
	layer("MetalWhomp1 MetalWhomp2 MetalWhomp3", { pitch = 0.85, volume = 0.6 }))
add("WindVortexCast",
	layer("BambooSwish6 BambooSwish4", { pitch = 0.6, volume = 0.8 }),
	layer("HowlWind1 HowlWind3 HowlWind4", { volume = 0.9, cut = 2.4, fade = 0.9 }),
	layer("Suction1 Suction2 Suction3", { pitch = 1.1, volume = 0.45, eq = { 0, 0, -6 }, fade = 0.3 }))
add("WindVortexBlast",
	layer("DirtBoom3 DirtBoom2", { pitch = 0.95, volume = 0.8, eq = { 0, 0, -5 }, cut = 0.9, fade = 0.4 }),
	layer("SonicBoom2", { pitch = 0.95, volume = 0.7, fade = 0.4 }),
	layer("AiryPass1 AiryPass2 AiryPass4", { pitch = 0.6, volume = 0.8 }),
	layer("FoliageCrunch2 FoliageCrunch3", { at = 0.12, pitch = 0.75, volume = 0.25, eq = { 0, 0, -8 }, fade = 0.5 }))
add("IceLanceCast",
	layer("IceDrop2 IceDrop3 IceDrop4", { pitch = 1.1, volume = 0.8, eq = { 0, 0, -4 } }),
	layer("AiryPass2 AiryPass4 AiryPass1", { pitch = 1.1, volume = 0.7 }),
	layer("Shimmer1 Shimmer3", { at = 0.04, pitch = 0.8, volume = 0.18, eq = { 0, 3, -11 }, cut = 1, fade = 0.6 }))
add("IceLanceBlast",
	layer("IceShatter2 IceShatter3 IceShatter6", { pitch = 0.88, eq = { 0, 0, -4 } }),
	layer("BodyHit2 BodyHit3", { pitch = 0.85, volume = 0.5 }),
	layer("MetalWhomp1 MetalWhomp2 MetalWhomp3", { pitch = 0.9, volume = 0.4 }),
	layer("IceBits1 IceBits2", { at = 0.1, pitch = 0.85, volume = 0.3, eq = { 0, 0, -9 }, cut = 1.1, fade = 0.5 }))
add("IceGardenCast",
	layer("Whomp1 Whomp4", { pitch = 0.8, volume = 0.8 }),
	layer("IceCrackle1 IceCrackle2 IceCrackle3", { pitch = 0.75, volume = 0.6, eq = { 2, 0, -9 }, cut = 1.3, fade = 0.5 }),
	layer("AiryPass5 AiryPass2", { pitch = 0.65, volume = 0.6 }),
	layer("Shimmer1 Shimmer3", { at = 0.1, pitch = 0.65, volume = 0.18, eq = { 0, 3, -12 }, cut = 1.3, fade = 0.7 }))
add("IceGardenBlast",
	layer("IceShatter6 IceShatter2 IceShatter3", { pitch = 0.75, eq = { -2, 3, 0 } }),
	layer("SubBoom1 SubBoom2", { pitch = 1.1, volume = 0.5, fade = 0.4 }),
	layer("IceFreeze1", { pitch = 0.7, volume = 0.35, eq = { 0, 0, -10 }, cut = 1.3, fade = 0.6 }),
	layer("IceBits1 IceBits2", { at = 0.15, pitch = 0.75, volume = 0.3, eq = { 0, 0, -10 }, fade = 0.5 }))
add("StormChainCast",
	layer("StaticZap2 StaticZap1", { pitch = 1.05, eq = { 0, 0, -4 }, cut = 0.8, fade = 0.4 }),
	layer("Flash1 Flash2 Flash5", { pitch = 0.55, volume = 0.4, eq = { 0, 4, -11 }, cut = 0.5 }),
	layer("BoomPass1 BoomPass3", { pitch = 1.2, volume = 0.45, cut = 1.2, fade = 0.5 }))
add("StormChainBlast",
	layer("StaticZap1 StaticZap2", { pitch = 0.9, eq = { 1, 0, -5 }, cut = 0.7, fade = 0.3 }),
	layer("Zap2 Zap4 Zap5", { pitch = 0.6, volume = 0.45, eq = { 0, 4, -11 } }),
	layer("MetalWhomp1 MetalWhomp2 MetalWhomp3", { pitch = 0.75, volume = 0.7 }),
	layer("LightningCrack3 LightningCrack4", { at = 0.02, pitch = 1.1, volume = 0.45, cut = 1.1, fade = 0.5 }))
add("StormStepCast",
	layer("BambooSwish4 BambooSwish3", { pitch = 0.9, volume = 0.8 }),
	layer("Flash3 Flash1 Flash2", { pitch = 0.6, volume = 0.45, eq = { 0, 4, -11 }, cut = 0.4 }),
	layer("Suck1 Suck3", { pitch = 1.2, volume = 0.6 }))
add("StormStepBlast",
	layer("Thunder2 LightningCrack3 LightningCrack4", { eq = { 2, 0, -4 }, cut = 1.7, fade = 0.8 }),
	layer("StaticZap1", { pitch = 0.8, volume = 0.6, eq = { 0, 0, -6 }, cut = 0.7, fade = 0.3 }),
	layer("StormHiss1 StormHiss2 StormHiss3", { pitch = 0.6, volume = 0.3, eq = { 0, 3, -12 }, cut = 0.6 }),
	layer("SonicBoom1", { volume = 0.65, cut = 1.1, fade = 0.5 }))
add("NoMana", layer("TempleSmall1 TempleSmall2 TempleSmall4", { pitch = 0.55 }), layer("Whomp1 Whomp2", { pitch = 1.1, volume = 0.6 }))
add("SkillReady", layer("Suck1 Suck2 Suck3", { pitch = 1.2, volume = 0.6 }), layer("TempleSmall2 TempleSmall3", { at = 0.08, pitch = 0.9, volume = 0.7 }), layer("Triangle1", { at = 0.08, pitch = 0.5, volume = 0.12, eq = { 0, 0, -8 } }))

---------------------------------------------------------------- Mộc Tinh
group = "Boss"
add("BossRoar",
	layer("CrabMonster2 BeastMix3 TigerRoar5", { pitch = 0.45, eq = { 0, 4, -8 }, drive = 0.12, cut = 1.9, fade = 0.9 }),
	layer("WoodDeep1 WoodDeep2", { pitch = 0.62, volume = 0.5, eq = { -4, 4, -4 }, fade = 0.7 }),
	layer("ElephantRoar1 ElephantRoar5", { at = 0.08, pitch = 0.5, volume = 0.45, eq = { 1, -2, -14 }, cut = 1.9, fade = 1 }),
	layer("ThunderLow1 ThunderLow2 ThunderLow3", { at = 0.05, pitch = 0.62, volume = 0.4, eq = { 2, -4, -16 }, cut = 2.6, fade = 1.2 }),
	layer("TreeCrack1", { at = 0.1, pitch = 0.75, volume = 0.45, eq = { -3, 3, -4 }, cut = 2.8, fade = 1.2 }))
add("BossStep",
	layer("MassiveStep2 MassiveStep4 MassiveStep5", { pitch = 0.85 }),
	layer("WoodBeam2 WoodBeam4 WoodBeam5", { pitch = 0.6, volume = 0.9, eq = { -4, 5, 0 } }),
	layer("QuakeDebris2 QuakeDebris3", { at = 0.05, volume = 0.6, eq = { -3, 3, 0 }, cut = 1.1, fade = 0.5 }))
-- Vút 0,18 giây rồi nện (AudioController gọi sớm đúng 0,18)
add("BossSlam",
	layer("FastPass1 FastPass2", { volume = 0.9, vary = 0 }),
	layer("DirtBoom2 DirtBoom3 DirtBoom4", { at = 0.18, pitch = 0.7, volume = 0.85, eq = { 0, 3, -3 }, cut = 1.3, fade = 0.5 }),
	layer("SonicBoom1 SonicBoom2", { at = 0.18, pitch = 0.85, volume = 0.65, fade = 0.7 }),
	layer("AxeWood1 AxeWood2 AxeWood3", { at = 0.18, pitch = 0.65, volume = 0.6, eq = { -2, 3, 0 } }),
	layer("RockTumble3", { at = 0.4, volume = 0.35, fade = 0.8 }))
-- Ì ầm 0,9 giây dưới đất rồi trồi (AudioController gọi sớm đúng 0,9)
add("BossRoots",
	layer("QuakeCrack1 QuakeCrack2", { volume = 0.7, vary = 0, cut = 1.3, fade = 0.4 }),
	layer("DirtBoom2 DirtBoom3 DirtBoom4", { at = 0.9, pitch = 0.75, eq = { 2, 0, -4 }, cut = 1.2, fade = 0.5 }),
	layer("WoodCrash1 WoodCrash2 WoodCrash3", { at = 0.9, pitch = 0.75, volume = 0.75, eq = { 2, 0, -7 }, cut = 1.6, fade = 0.7 }),
	layer("SubBoom1 SubBoom2", { at = 0.9, pitch = 0.9, volume = 0.7, fade = 0.4 }),
	layer("Beanstalk1 Beanstalk2", { at = 0.05, pitch = 0.8, volume = 0.45, cut = 1.6, fade = 0.5 }))
add("BossThorns",
	layer("AxeWood4 AxeWood1 AxeWood3", { pitch = 0.9 }),
	layer("WoodCrack1 WoodCrack2", { pitch = 0.75, volume = 0.6, eq = { 0, 0, -9 } }),
	layer("BambooSwish3 BambooSwish4 BambooSwish6", { pitch = 0.6, volume = 0.6 }),
	layer("Splinter1 Splinter2 Splinter3", { at = 0.08, pitch = 0.75, volume = 0.4, eq = { 0, 0, -8 }, fade = 0.4 }))
add("BossStun",
	layer("AxeWood2", { pitch = 0.6 }),
	layer("TreeCrack2", { at = 0.05, volume = 0.7, eq = { 0, 0, -4 }, cut = 3, fade = 1.2 }),
	layer("ElephantRoar1", { at = 0.15, pitch = 0.5, volume = 0.45, eq = { 4, -2, -14 }, cut = 1.8, fade = 0.9 }),
	layer("Gong4", { pitch = 0.6, volume = 0.35, eq = { 2, 0, -9 }, fade = 0.6 }))
add("BossGong",
	layer("Gong1 Gong2", { pitch = 0.62, cut = 2.7, fade = 1.8, vary = 0.01 }),
	layer("Gong3 Gong4", { pitch = 0.6, volume = 0.45, eq = { 3, 0, -10 }, fade = 0.6, vary = 0.01 }),
	layer("Tibet1 Tibet2", { pitch = 0.9, volume = 0.4, cut = 3.4, fade = 1.6, vary = 0.01 }),
	layer("MetalWhomp2", { pitch = 0.7, volume = 0.6 }))
add("BossPurify",
	layer("PowerBoom1", { pitch = 0.8, fade = 1 }),
	layer("TreeCrack1", { volume = 0.6, cut = 3.6, fade = 1.4 }),
	layer("Gong1", { pitch = 0.75, volume = 0.45, cut = 3.2, fade = 1.8 }),
	layer("ElephantRoar5", { at = 0.2, pitch = 0.7, volume = 0.4, eq = { 2, 0, -12 }, cut = 2.6, fade = 1.3 }),
	layer("Chimes3", { at = 0.5, pitch = 0.8, volume = 0.3, eq = { 0, 0, -8 }, cut = 3, fade = 1.5 }))

---------------------------------------------------------------- Bốn quái
group = "Mob"
add("MangWindup",
	layer("CubGrowl1 CubGrowl2 CubGrowl3", { pitch = 0.9, volume = 0.8, cut = 0.8, fade = 0.3 }),
	layer("BowCreak1 BowCreak2 BowCreak3", { pitch = 0.8, volume = 0.4, eq = { 0, 2, -9 }, cut = 0.6 }),
	layer("Foliage3 Foliage4", { pitch = 0.8, volume = 0.25, eq = { 0, 0, -9 }, cut = 0.6, fade = 0.3 }))
add("MangStrike", layer("WoodChop1 WoodChop2 WoodChop4", { pitch = 0.9, eq = { 2, 0, -4 } }), layer("BambooSwish3 BambooSwish4 BambooSwish6", { volume = 0.7 }), layer("BodyHit1 BodyHit2 BodyHit3", { volume = 0.7 }))
add("MangHurt", layer("CubGrowl2 CubGrowl1 CubGrowl4", { pitch = 1.15, volume = 0.8, cut = 0.45, fade = 0.15 }), layer("TempleSoft1 TempleSoft3 TempleSoft6", { pitch = 0.8, volume = 0.7 }))
add("CuMocWindup",
	layer("Owl1 Owl2 Owl3", { pitch = 0.75, volume = 0.8, cut = 0.8, fade = 0.3 }),
	layer("WingFlap1 WingFlap3 WingFlap4", { pitch = 0.85, volume = 0.6, cut = 0.7, fade = 0.2 }),
	layer("CoffinCreak2 CoffinCreak3", { pitch = 0.8, volume = 0.35, eq = { 0, 0, -6 } }))
add("CuMocStrike", layer("WingFlap2 WingFlap3 WingFlap5", { pitch = 0.72, cut = 0.5 }), layer("WoodChop1 WoodChop3 WoodChop4", { pitch = 0.75, volume = 0.8, eq = { 2, 0, -5 } }), layer("Raven1 Raven2 Raven3", { pitch = 0.7, volume = 0.35, eq = { 0, 0, -7 } }))
add("CuMocHurt", layer("Raven1 Raven2 Raven3", { pitch = 0.78, volume = 0.75, eq = { 0, 0, -6 } }), layer("TempleSoft2 TempleSoft4 TempleSoft5", { pitch = 0.6, volume = 0.7 }))
add("TreGayWindup",
	layer("CoffinCreak1 CoffinCreak2 CoffinCreak3", { pitch = 0.85, volume = 0.8, eq = { 0, 0, -6 }, cut = 0.9, fade = 0.3 }),
	layer("BowCreak4 BowCreak5 BowCreak6", { pitch = 0.65, volume = 0.4, eq = { 0, 2, -10 }, cut = 0.7 }),
	layer("RulerSwish1 RulerSwish2", { at = 0.1, pitch = 0.8, volume = 0.6 }))
add("TreGayStrike", layer("WoodBeam1 WoodBeam2 WoodBeam3", { eq = { 0, 2, 0 } }), layer("Whip3 Whip1", { pitch = 0.7, volume = 0.45, eq = { 0, 0, -9 }, cut = 0.4 }), layer("BambooSwish3 BambooSwish4 BambooSwish6", { pitch = 0.9, volume = 0.8 }))
add("TreGayHurt", layer("TempleSmall1 TempleSmall2 TempleSmall3", { pitch = 0.6, volume = 0.8 }), layer("Stick3 Splinter4", { pitch = 0.7, volume = 0.4, eq = { 0, 2, -10 }, cut = 0.4 }))
add("TreTramDotWindup",
	layer("WoodDeep1 WoodDeep2", { pitch = 1.1, eq = { -6, 5, 0 }, cut = 1.2, fade = 0.4 }),
	layer("CrabMonster2 ElephantRoar5", { pitch = 0.7, volume = 0.45, eq = { 3, 0, -10 }, cut = 1, fade = 0.4 }),
	layer("CoffinCreak1 CoffinCreak3", { pitch = 0.6, volume = 0.35, eq = { 0, 0, -7 }, cut = 0.8 }))
add("TreTramDotStrike",
	layer("AxeWood1 AxeWood2 AxeWood3", { pitch = 0.8 }),
	layer("WoodCrash1 WoodCrash2 WoodCrash3", { pitch = 0.85, volume = 0.6, eq = { 0, 0, -7 }, cut = 1.3, fade = 0.6 }),
	layer("SubBoom1 SubBoom2", { pitch = 1.1, volume = 0.65, cut = 0.9, fade = 0.4 }),
	layer("DirtBoom1 DirtBoom3", { pitch = 0.8, volume = 0.5, eq = { 0, 0, -6 }, cut = 0.8, fade = 0.3 }))
add("TreTramDotHurt", layer("WoodBeam1 WoodBeam3 WoodBeam2", { pitch = 0.75, volume = 0.8 }), layer("WoodCrack1 WoodCrack2", { pitch = 0.7, volume = 0.35, eq = { 0, 0, -10 }, cut = 0.5 }), layer("CrabMonster2", { pitch = 0.85, volume = 0.35, eq = { 2, 0, -8 }, cut = 0.7, fade = 0.3 }))
add("MobPurify",
	layer("Whomp4 MetalWhomp1 MetalWhomp3", { pitch = 0.95, volume = 0.7 }),
	layer("AiryPass1 AiryPass2 AiryPass4", { pitch = 0.9, volume = 0.6 }),
	layer("Chimes3 Chimes4", { at = 0.08, pitch = 0.95, volume = 0.4, eq = { 0, 0, -7 }, cut = 1.8, fade = 0.9 }),
	layer("Foliage3 Foliage4", { at = 0.05, pitch = 0.85, volume = 0.25, eq = { 0, 0, -9 }, fade = 0.4 }))

---------------------------------------------------------------- Hợp Hơi: cảnh gom 1,6 giây rồi cặp hệ nổ
group = "Hợp Hơi"
add("FusionScene",
	layer("Suction1", { volume = 0.8, vary = 0, eq = { 2, 0, -5 }, cut = 1.75, fade = 0.15 }), -- đỉnh ở giây 1,64
	layer("CymbalSwell1", { at = 0.4, volume = 0.65, vary = 0, eq = { 0, 0, -6 }, fade = 0.12 }), -- đỉnh ở giây 1,6
	layer("LionLunge2", { pitch = 0.6, volume = 0.5, eq = { 3, 0, -9 }, cut = 1.1, fade = 0.5 }),
	layer("ElephantRoar5", { at = 0.45, pitch = 0.75, volume = 0.4, eq = { 3, 0, -12 }, cut = 1.1, fade = 0.5 }),
	layer("EnergyRumble", { volume = 0.6, eq = { 3, 0, -8 }, cut = 1.7, fade = 0.3 }))
add("FusionPair_FireTornado",
	layer("DirtBoom4", { pitch = 0.75, eq = { 3, 0, -4 }, fade = 0.5 }),
	layer("SonicBoom2", { pitch = 0.8, volume = 0.8, fade = 0.5 }),
	layer("HowlWind4", { pitch = 0.8, volume = 0.75, cut = 2.6, fade = 1 }),
	layer("FireWhoosh3", { pitch = 0.9, volume = 0.8, cut = 3, fade = 1 }),
	layer("LavaFire", { volume = 0.4, cut = 3, fade = 1.2 }))
add("FusionPair_SteamSpring",
	layer("BigSplash2", { pitch = 0.7, eq = { 3, 0, -5 } }),
	layer("SonicBoom1", { pitch = 0.85, volume = 0.75, fade = 0.6 }),
	layer("WaterBoom3", { pitch = 0.85, volume = 0.7, eq = { 2, 0, -9 }, fade = 0.9 }),
	layer("WaterBoom1", { volume = 0.5, cut = 3.6, fade = 1.4 }),
	layer("SteamAir2", { at = 0.1, pitch = 0.65, volume = 0.25, eq = { 0, 4, -12 }, fade = 0.8 }))
add("FusionPair_PlasmaCannon",
	layer("PowerBoom1", { pitch = 0.9, fade = 0.8 }),
	layer("StaticZap2", { pitch = 0.65, volume = 0.65, fade = 0.6 }),
	layer("SonicBoom1", { pitch = 0.9, volume = 0.75, fade = 0.6 }),
	layer("SciBlast1", { at = 0.05, pitch = 0.6, volume = 0.4, eq = { 2, 0, -8 }, fade = 0.6 }),
	layer("MachoFire", { volume = 0.4, cut = 2.8, fade = 1.2 }))
add("FusionPair_CrystalRain",
	layer("IceShatter6", { pitch = 0.62 }),
	layer("SubBoom1", { volume = 0.85, fade = 0.4 }),
	layer("IceCrackle3", { at = 0.25, pitch = 0.9, volume = 0.45, eq = { 2, 0, -9 }, cut = 3, fade = 1 }),
	layer("Shimmer2", { at = 0.1, pitch = 0.8, volume = 0.22, eq = { 0, 3, -12 }, cut = 3, fade = 1.2 }),
	layer("IceBits2", { at = 0.6, pitch = 0.8, volume = 0.28, eq = { 0, 0, -10 }, fade = 0.6 }))
add("FusionPair_AuroraSnow",
	layer("SubBoom2", { pitch = 0.85, volume = 0.9, fade = 0.5 }),
	layer("HowlWind3", { pitch = 0.85, volume = 0.8, cut = 3.2, fade = 1.2 }),
	layer("Tibet1", { volume = 0.45, cut = 3.4, fade = 1.6 }),
	layer("Shimmer4", { at = 0.1, pitch = 0.75, volume = 0.25, eq = { 0, 3, -12 }, cut = 3, fade = 1.2 }),
	layer("Chimes3", { at = 0.3, pitch = 0.85, volume = 0.25, eq = { 0, 0, -8 }, cut = 3, fade = 1.2 }))
add("FusionPair_ThunderSpout",
	layer("Thunder2", { pitch = 0.88, eq = { 3, 0, -4 }, cut = 3.6, fade = 1.4 }),
	layer("SonicBoom2", { pitch = 0.85, volume = 0.6, fade = 0.5 }),
	layer("HowlWind1", { pitch = 0.85, volume = 0.6, cut = 3, fade = 1.2 }),
	layer("StormHiss1", { pitch = 0.55, volume = 0.3, eq = { 0, 3, -12 }, fade = 0.4 }),
	layer("WaterBoom4", { at = 0.1, pitch = 0.8, volume = 0.45, eq = { 2, 0, -9 }, fade = 0.8 }))
add("FusionPair_Resonance",
	layer("PowerBoom2", { cut = 4, fade = 1.6 }),
	layer("Gong2", { pitch = 0.7, volume = 0.6, cut = 3, fade = 1.6 }),
	layer("LionLunge2", { at = 0.1, pitch = 0.58, volume = 0.55, eq = { 4, 0, -8 }, fade = 0.7 }),
	layer("Cymbal3", { pitch = 0.65, volume = 0.3, eq = { 0, 0, -11 }, cut = 2.8, fade = 1.4 }))

---------------------------------------------------------------- Bước chân, cưỡi, đáp
group = "Bước chân"
add("MountRunStep", layer("DinoStep1 DinoStep3 DinoStep4 DinoStep5", { pitch = 1.1, vary = 0.08 }), layer("DirtHit1 RockCrack4", { pitch = 0.8, volume = 0.5, eq = { 0, 0, -8 }, cut = 0.25 }))
add("FootHeavy", layer("MassiveStep1 MassiveStep3 MassiveStep5", { pitch = 1.1, cut = 0.7, fade = 0.3, vary = 0.08 }), layer("FoliageCrunch1 FoliageCrunch3", { pitch = 0.6, volume = 0.5, eq = { 0, 0, -9 }, cut = 0.3 }))
add("FootYouth", layer("DinoStep1 DinoStep3 DinoStep4", { pitch = 1.3, vary = 0.08 }), layer("FoliageCrunch1 FoliageCrunch3", { pitch = 0.75, volume = 0.5, eq = { 0, 0, -9 }, cut = 0.25 }))
add("FootBaby", layer("BodyHit1 BodyHit4 BodyHit6", { pitch = 1.4, volume = 0.7, vary = 0.08 }), layer("FoliageCrunch1 FoliageCrunch3", { pitch = 1, volume = 0.2, eq = { 0, 0, -9 }, cut = 0.2 }))
add("MountLeap", layer("WingFlap1 WingFlap2 WingFlap4", { pitch = 0.8, cut = 0.6 }), layer("BodyHit3 BodyHit6", { pitch = 0.9, volume = 0.6 }), layer("ClothFlap3 ClothFlap4", { at = 0.05, pitch = 0.7, volume = 0.4 }))
add("MountFlip", layer("BambooSwish4 BambooSwish3", { pitch = 0.6, volume = 0.8 }), layer("AiryPass1 AiryPass2 AiryPass4", { pitch = 0.85 }), layer("ClothFlap2 ClothFlap3", { at = 0.15, pitch = 0.7, volume = 0.4 }))
add("MountLand",
	layer("MassiveStep2 MassiveStep4 MassiveStep5", { fade = 0.3 }),
	layer("BodyFall1 BodyFall2 BodyFall3", { pitch = 0.75, volume = 0.9, eq = { 0, 2, -5 }, cut = 0.8 }),
	layer("DirtBoom1 DirtBoom3", { pitch = 0.8, volume = 0.7, eq = { 0, 0, -7 }, cut = 0.8, fade = 0.4 }))
add("DismountLand", layer("BodyFall4 BodyHit3", { pitch = 1.05 }), layer("FoliageCrunch1 FoliageCrunch3", { pitch = 0.85, volume = 0.5, eq = { 0, 0, -8 }, cut = 0.35 }))
add("AdultLand",
	layer("MassiveStep4 MassiveStep2", { pitch = 0.82, fade = 0.4 }),
	layer("DirtBoom4 DirtBoom2", { pitch = 0.7, volume = 0.9, eq = { 0, 0, -7 }, fade = 0.5 }),
	layer("WingFlap5 WingFlap3", { pitch = 0.6, volume = 0.6 }),
	layer("RockTumble3", { at = 0.15, volume = 0.3, cut = 1.4, fade = 0.7 }))

---------------------------------------------------------------- Giao diện: gỗ, giấy, đồng tiền
group = "Ui"
add("UiClick", layer("TempleSoft1 TempleSoft3 TempleSoft5", { pitch = 1.1, vary = 0.02 }), layer("PaperMove2", { pitch = 1.3, volume = 0.25, eq = { 0, 0, -6 }, cut = 0.12, fade = 0.05 }))
add("UiHover", layer("TempleSoft2 TempleSoft4", { pitch = 1.5, vary = 0.02 }))
add("UiOpen", layer("TempleSoft6", { pitch = 0.9, volume = 0.8, vary = 0.02 }), layer("Scroll1", { volume = 0.5, eq = { 0, 0, -6 } }))
add("UiClose", layer("TempleSoft6", { pitch = 0.72, volume = 0.8, vary = 0.02 }), layer("Scroll2", { pitch = 1.2, volume = 0.4, eq = { 0, 0, -7 }, cut = 0.5, fade = 0.2 }))
add("UiError", layer("TempleSmall1", { pitch = 0.5, vary = 0.02 }), layer("TempleSmall1", { at = 0.11, pitch = 0.45, vary = 0.02 }), layer("Whomp2", { volume = 0.5 }))
add("UiBuy", layer("TempleSoft1", { pitch = 0.9, volume = 0.7 }), layer("Coin1 Coin2", { pitch = 0.6, volume = 0.6, eq = { 0, 2, -7 }, fade = 0.3 }), layer("CoinJingle1", { at = 0.1, pitch = 0.7, volume = 0.4, eq = { 0, 2, -7 } }))
add("UiPoints", layer("TempleSmall2 TempleSmall3 TempleSmall4", { pitch = 1.05 }), layer("Scroll1", { pitch = 1.3, volume = 0.25, eq = { 0, 0, -7 }, cut = 0.25 }))
add("UiMerge",
	layer("MetalWhomp3", { pitch = 1.1, volume = 0.8 }),
	layer("GongWhoosh1", { pitch = 1.1, volume = 0.6, eq = { 0, 0, -5 }, fade = 0.6 }),
	layer("Chimes4", { at = 0.1, volume = 0.4, eq = { 0, 0, -7 }, cut = 1.8, fade = 0.9 }))

---------------------------------------------------------------- Tiếng nền từng khu
group = "Rừng, nền"
add("LanternBell", layer("Chimes4", { pitch = 0.85, volume = 0.8, eq = { 0, 0, -6 }, cut = 2.6, fade = 1.2, vary = 0.09 }))
add("CaveDrip", layer("Drip2 Drip3 Drip4 Drip1", { volume = 0.6, eq = { 0, 0, -4 }, vary = 0.14, cut = 1.6, fade = 0.4 }))
add("BirdCall", layer("BirdA1 BirdA2 BirdA3 BirdA4 Parakeet1 Parakeet2 Macaw3", { volume = 0.35, eq = { 0, 0, -5 }, vary = 0.1, cut = 1.8, fade = 0.4 }))
add("OwlCall", layer("Owl1 Owl2 Owl3", { volume = 0.4, vary = 0.06, cut = 2.6, fade = 0.9 }))
add("SeaLoop", layer("WaterLap1", { eq = { 0, 3, 0 } }), layer("SternWash1", { pitch = 0.7, volume = 0.45, eq = { -3, 0, -8 } }))
add("CaveAir", layer("Eerie2", { volume = 0.8 }), layer("CloudSwirl3", { pitch = 0.5, volume = 0.4, eq = { 0, 0, -14 } }))
add("AreaBiaRung", layer("CalmBirds", { volume = 1.6, eq = { -6, 2, 0 } }), layer("SpiralWind", { pitch = 0.5, volume = 0.2, eq = { 0, 0, -12 } }))
add("AreaSuoiDomDom", layer("RainStream2", { volume = 0.9 }), layer("CricketFrog", { pitch = 0.85, volume = 0.14, eq = { 0, 0, -8 } }), layer("JungleDawn2", { volume = 0.5, eq = { -10, 2, 0 } }))
add("AreaRungSau", layer("JungleDawn1", { volume = 0.9, eq = { -6, 3, 0 } }), layer("FrogInsect", { pitch = 0.75, volume = 0.12, eq = { 0, 0, -9 } }), layer("SpiralWind", { pitch = 0.42, volume = 0.45, eq = { 2, 0, -14 } }))
add("AreaSanMocTinh", layer("Eerie1", { pitch = 0.85, volume = 0.8 }), layer("SpiralWind", { pitch = 0.45, volume = 0.45, eq = { 0, 0, -12 } }), layer("HollowRumble1", { volume = 0.5 }))

---------------------------------------------------------------- tra cứu
-- nil: tiếng này dùng bản cũ (chưa có công thức hoặc nhóm đang chọn B)
function Recipes.of(name: string): { Layer }?
	local entry = book[name]
	return if entry and choice[entry.group] ~= "B" then entry.layers else nil
end

-- Tên kho Sound của một lớp
function Recipes.key(name: string, index: number): string
	return `{name}/{index}`
end

function Recipes.choice(which: string): Choice
	return choice[which] or "A"
end

function Recipes.choose(which: string, pick: Choice)
	choice[which] = pick
end

return Recipes
