--!strict
-- SoundBook: cách phát từng tiếng: nhóm, độ to, tầm nghe (stud), số tiếng kêu cùng lúc, độ lệch cao độ ngẫu nhiên, độ ưu tiên.
export type Entry = {
	group: "Sfx" | "Ui" | "Music" | "Dragon" | "Ambient", -- Ambient: tiếng nền, theo thanh Tiếng động nhưng tự lùi khi có đòn
	volume: number,
	near: number, -- trong tầm này nghe to đều
	far: number, -- xa hơn thì không phát
	voices: number,
	vary: number,
	loop: boolean,
	variants: number, -- 3 nghĩa là có Tên1, Tên2, Tên3, chọn ngẫu nhiên (không lặp lại bản vừa phát)
	gap: number, -- hai lần phát cách nhau ít nhất (giây)
	priority: number, -- 0 nền, 1 thường, 2 quan trọng, 3 tối quan trọng; đông tiếng thì cao giật chỗ thấp
}

local SoundBook = {}
local entries: { [string]: Entry } = {}
SoundBook.entries = entries

-- Số tiếng kêu cùng lúc tối đa (không tính nhạc). Đủ số thì tiếng ưu tiên cao giật chỗ tiếng thấp (SoundPool.steal)
-- 32 chứ không phải 24: mỗi tiếng nay là 2-5 lớp, tiếng nền và gió giữ sẵn tới 8 chỗ
SoundBook.MAX_ACTIVE = 32

local function add(name: string, volume: number, near: number, far: number, more: { [string]: any }?)
	local entry: any = { group = "Sfx", volume = volume, near = near, far = far, voices = 2, vary = 0.04, loop = false, variants = 1, gap = 0.03, priority = 1 }
	for key, value in more or {} do
		entry[key] = value
	end
	entries[name] = entry
end

SoundBook.ELEMENTS = { "Fire", "Ice", "Storm", "Wind" }
for _, element in SoundBook.ELEMENTS do
	add("BreathStart" .. element, 0.6, 14, 130, { voices = 4, variants = 2 })
	add("BreathLoop" .. element, 0.55, 14, 130, { voices = 5, loop = true, vary = 0.05 })
	add("BreathEnd" .. element, 0.45, 14, 110, { voices = 4, variants = 2 })
end

-- Quà
add("Gold", 0.45, 12, 80, { voices = 4, vary = 0.05, variants = 3 })
add("Heart", 0.5, 12, 80)

-- Trứng và rồng con
add("EggShake", 0.55, 14, 90, { vary = 0.06, variants = 3 })
add("EggCrack", 0.65, 16, 110, { variants = 3 }) -- EggCrack1..3 gọi đúng tên, không bốc ngẫu nhiên
add("EggHold", 0.4, 14, 90, { voices = 1, loop = true, vary = 0 })
add("EggBurst", 0.8, 18, 160, { priority = 2 })
add("BabyPeek", 0.5, 12, 80, { variants = 2, voices = 2, vary = 0.07 })
add("BabyShake", 0.5, 12, 80, { variants = 2, voices = 2, vary = 0.07 })
add("BabyChirp", 0.5, 12, 80, { variants = 4, voices = 3, vary = 0.07 })
add("YouthCall", 0.6, 18, 140, { variants = 3, voices = 3, vary = 0.05 })
add("AdultRoar", 1, 40, 420, { variants = 4, voices = 3, vary = 0.03, gap = 0.4, priority = 2 })
add("AdultGrowl", 0.6, 30, 220, { variants = 3, voices = 2, vary = 0.05, gap = 1.5 })
add("AdultBreathe", 0.45, 20, 120, { variants = 3, voices = 2, vary = 0.04, gap = 3 })
for _, name in { "HatchReveal_Common", "HatchReveal_Rare", "HatchReveal_Epic", "HatchReveal_Legendary", "HatchReveal_Mythic" } do
	add(name, 0.7, 26, 260, { voices = 1, vary = 0, priority = 2 })
end

-- Cưỡi rồng, bước chân theo cỡ
add("MountRunStep", 0.5, 18, 120, { voices = 3, vary = 0.07, gap = 0.1, variants = 4 })
add("MountLeap", 0.55, 16, 110, { voices = 3, variants = 2 })
add("MountFlip", 0.55, 18, 130, { voices = 2, variants = 2 })
add("MountLand", 0.85, 26, 220, { voices = 3, variants = 3, priority = 2 })
add("DismountLand", 0.5, 12, 80, { voices = 3, variants = 2 })
add("AdultLand", 0.9, 30, 240, { voices = 3, variants = 2, priority = 2 })
add("FootHeavy", 0.45, 18, 120, { voices = 3, vary = 0.08, gap = 0.12, variants = 4 })
add("FootYouth", 0.45, 14, 100, { voices = 3, vary = 0.08, gap = 0.1, variants = 3 })
add("FootBaby", 0.4, 10, 70, { voices = 3, vary = 0.08, gap = 0.1, variants = 3 })

-- Tiếng nền
add("FlightWindLo", 0.4, 10, 60, { voices = 1, loop = true, vary = 0 })
add("FlightWindHi", 0.45, 10, 60, { voices = 1, loop = true, vary = 0 })
add("LanternBell", 0.3, 14, 100, { vary = 0.09, variants = 2 })
add("CaveDrip", 0.4, 10, 90, { variants = 4, voices = 3, vary = 0.14 })
add("CaveAir", 0.35, 10, 60, { voices = 1, loop = true, vary = 0 })
add("BirdCall", 0.35, 14, 110, { variants = 4, voices = 2, vary = 0.1, gap = 1.2 })
add("FlightSwoosh", 0.4, 10, 60, { gap = 0.5 })
add("SeaLoop", 0.3, 10, 60, { voices = 1, loop = true, vary = 0 })
add("OwlCall", 0.3, 14, 110, { gap = 1.2 })
for _, area in { "BiaRung", "SuoiDomDom", "RungSau", "SanMocTinh" } do -- nền từng khu, theo attribute Area của người chơi
	add("Area" .. area, 0.32, 10, 60, { voices = 1, loop = true, vary = 0 })
end

-- Khúc hiệu: nhạc ngắn nhưng thuộc nhóm tiếng động, để tắt nhạc vẫn nghe
add("EvolveStart", 0.8, 40, 300, { voices = 1, vary = 0, priority = 3 })
add("EvolveReveal", 0.95, 40, 300, { voices = 1, vary = 0, priority = 3 })
add("LevelUp", 0.75, 20, 120, { vary = 0, priority = 3, gap = 0.3 })
add("XpTick", 0.3, 10, 50, { group = "Ui", gap = 0.05, voices = 3 })

-- Giao diện
local uiVolumes: { [string]: { number } } = { UiClick = { 0.35, 3 }, UiOpen = { 0.4, 2 }, UiClose = { 0.35, 1 }, UiError = { 0.4, 1 }, UiBuy = { 0.5, 1 } }
add("UiHover", 0.12, 10, 60, { group = "Ui", gap = 0.05, priority = 0 }) -- rê chuột lên nút
for name, info in uiVolumes do
	add(name, info[1], 10, 60, { group = "Ui", vary = 0.02, variants = info[2], priority = 2 })
end

-- ===== Chiến đấu (Mốc 6+7). Tên và số biến thể khớp AudioPackFight.luau (test canh) =====
local function fight(name: string, volume: number, near: number, far: number, variants: number, priority: number, more: { [string]: any }?)
	local extra: { [string]: any } = { variants = variants, priority = priority, voices = if variants > 1 then 3 else 2, vary = 0.025 }
	for key, value in more or {} do
		extra[key] = value
	end
	add(name, volume, near, far, extra)
end

-- Trúng đòn: 4 hệ, nhẹ (phun hơi, mỗi 0,2 giây) và nặng (chiêu, hạ quái). gap ngắn để gộp tiếng dày
for _, element in SoundBook.ELEMENTS do
	fight("Hit" .. element .. "Light", 0.62, 22, 150, 3, 1, { gap = 0, voices = 4 })
	fight("Hit" .. element .. "Heavy", 0.8, 28, 200, 3, 2, { gap = 0.02, voices = 3 })
end
SoundBook.SKILLS = { "FireBall", "FireCoil", "WindBlade", "WindVortex", "IceLance", "IceGarden", "StormChain", "StormStep" }
for _, skill in SoundBook.SKILLS do
	fight(skill .. "Cast", 0.7, 26, 210, 3, 2, { gap = 0.05 })
	fight(skill .. "Blast", 0.85, 32, 260, 3, 2, { gap = 0, voices = 4 })
end
fight("NoMana", 0.5, 10, 50, 3, 2, { group = "Ui", gap = 0.12 })
add("BreathEmpty", 0.45, 10, 50, { group = "Dragon", gap = 0.5, priority = 2 }) -- cạn hơi, phải chờ hồi
add("BreathReady", 0.35, 10, 50, { group = "Ui", gap = 0.3, priority = 2 }) -- hồi xong, phun được
fight("SkillReady", 0.5, 10, 50, 3, 2, { group = "Ui", gap = 0.1 })
fight("UiPoints", 0.45, 10, 50, 3, 2, { group = "Ui", gap = 0.05 })
fight("UiMerge", 0.5, 10, 50, 1, 3, { group = "Ui" })
fight("MobPurify", 0.6, 26, 220, 3, 2, { gap = 0.06 })
fight("BossPurify", 1, 60, 500, 1, 3, { voices = 1, gap = 2 })
fight("PlayerHurt", 0.8, 12, 100, 3, 3, { gap = 0.12, voices = 2, vary = 0.04 })
fight("Heartbeat", 0.35, 10, 40, 2, 2, { gap = 0.2, voices = 2, vary = 0.02 })
fight("PlayerDown", 0.9, 14, 140, 1, 3, { voices = 2 })
fight("PlayerUp", 0.7, 14, 140, 1, 3, { voices = 2 })
SoundBook.MOBS = { "Mang", "CuMoc", "TreGay", "TreTramDot" }
for _, mob in SoundBook.MOBS do
	fight(mob .. "Windup", 0.55, 20, 150, 3, 1, { gap = 0.08 })
	fight(mob .. "Strike", 0.8, 24, 180, 3, 2, { gap = 0.06 })
	fight(mob .. "Hurt", 0.5, 18, 120, 3, 1, { gap = 0.1 })
end
fight("BossRoar", 0.8, 80, 600, 3, 3, { voices = 2, gap = 1 })
fight("BossStep", 0.8, 50, 300, 3, 2, { gap = 0.3 })
fight("BossSlam", 0.95, 60, 400, 3, 3, { gap = 0.3 })
fight("BossRoots", 0.8, 50, 350, 3, 3, { gap = 0.3 })
fight("BossThorns", 0.8, 50, 350, 3, 2, { gap = 0.3 })
fight("BossStun", 0.85, 50, 350, 1, 3, { voices = 1 })
fight("BossGong", 1, 100, 800, 2, 3, { voices = 2, gap = 0.5, vary = 0.01 })
fight("FusionScene", 0.9, 50, 320, 1, 3, { voices = 2, vary = 0 })
SoundBook.PAIRS = { "FireTornado", "SteamSpring", "PlasmaCannon", "CrystalRain", "AuroraSnow", "ThunderSpout", "Resonance" }
for _, pair in SoundBook.PAIRS do
	fight("FusionPair_" .. pair, 0.85, 50, 320, 1, 3, { voices = 2, vary = 0 })
end

-- Nhóm "Dragon" (thanh kéo Tiếng rồng) và tiếng nền ưu tiên 0 (nhường chỗ đầu tiên khi đông)
for _, name in { "AdultRoar", "AdultGrowl", "AdultBreathe", "YouthCall", "BabyChirp", "BabyPeek", "BabyShake" } do
	entries[name].group = "Dragon"
end
for _, element in SoundBook.ELEMENTS do
	for _, kind in { "Start", "Loop", "End" } do
		entries["Breath" .. kind .. element].group = "Dragon"
	end
end
for _, name in { "CaveDrip", "MountRunStep", "FootHeavy", "FootYouth", "FootBaby" } do
	entries[name].priority = 0
end

for _, name in { "SeaLoop", "FlightWindLo", "FlightWindHi", "CaveAir", "BirdCall", "OwlCall", "LanternBell", "AreaBiaRung", "AreaSuoiDomDom", "AreaRungSau", "AreaSanMocTinh" } do
	entries[name].group, entries[name].priority = "Ambient", 0
end

-- Nhạc: mỗi bài Plaza, Bay, Flight có ba lớp phát đồng bộ; Cave, Hatch, Night chỉ một file
SoundBook.MUSIC_SETS = {
	Plaza = { "Nen", "GiaiDieu", "Trong" },
	Bay = { "Nen", "GiaiDieu", "Trong" },
	Flight = { "Nen", "GiaiDieu", "Trong" },
	Bamboo = { "Nen", "GiaiDieu", "Trong" }, -- Rừng tre; lớp Trong là bộ gõ chiến đấu, chỉ vào khi đang đánh
	Boss1 = { "" }, -- Mộc Tinh giai đoạn 1 (trên 50% máu)
	Boss2 = { "" }, -- giai đoạn 2, nhanh và dày hơn
	Cave = { "" },
	Hatch = { "" },
	Night = { "" },
} :: { [string]: { string } }
for setName, stems in SoundBook.MUSIC_SETS do
	for _, stem in stems do
		add("Music" .. setName .. stem, 0.5, 10, 60, { group = "Music", voices = 1, vary = 0, loop = setName ~= "Hatch", gap = 0 })
	end
end

return SoundBook
