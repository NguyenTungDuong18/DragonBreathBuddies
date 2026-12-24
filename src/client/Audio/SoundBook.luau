--!strict
-- SoundBook: cách phát từng tiếng: nhóm, độ to, tầm nghe (stud), số tiếng kêu cùng lúc, độ lệch cao độ ngẫu nhiên, độ ưu tiên.
export type Entry = {
	group: "Sfx" | "Ui" | "Music",
	volume: number,
	near: number, -- trong tầm này nghe to đều
	far: number, -- xa hơn thì không phát
	voices: number,
	vary: number,
	loop: boolean,
	variants: number, -- 3 nghĩa là có Tên1, Tên2, Tên3, chọn ngẫu nhiên (không lặp lại bản vừa phát)
	gap: number, -- hai lần phát cách nhau ít nhất (giây)
	priority: number, -- 2: khoảnh khắc lớn (gầm, khúc hiệu), luôn được kêu dù đang đông tiếng
}

local SoundBook = {}
local entries: { [string]: Entry } = {}
SoundBook.entries = entries

-- Số tiếng ngắn kêu cùng lúc tối đa (tiếng ưu tiên 2 và giao diện không bị chặn)
SoundBook.MAX_ACTIVE = 20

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

-- Ngọc, quà
add("CrystalHit", 0.4, 12, 90, { voices = 3, vary = 0.09, gap = 0.08, variants = 4 })
add("CrystalCrack", 0.55, 14, 110, { voices = 3, vary = 0.06, variants = 3 })
add("CrystalBreak", 0.75, 18, 150, { voices = 3, variants = 3 })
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
add("SeaLoop", 0.3, 10, 60, { voices = 1, loop = true, vary = 0 })
add("TornadoBurst", 0.9, 30, 260, { voices = 3, priority = 2 })
add("TornadoLoop", 0.7, 26, 220, { voices = 3, loop = true })

-- Khúc hiệu: nhạc ngắn nhưng thuộc nhóm tiếng động, để tắt nhạc vẫn nghe
add("StingAscend", 0.85, 40, 300, { voices = 1, vary = 0, priority = 2 })
add("StingFusion", 0.6, 40, 220, { vary = 0, priority = 2 })
add("StingLevelUp", 0.6, 20, 120, { vary = 0, priority = 2 })

-- Giao diện
local uiVolumes: { [string]: { number } } = { UiClick = { 0.35, 3 }, UiOpen = { 0.4, 2 }, UiClose = { 0.35, 1 }, UiError = { 0.4, 1 }, UiBuy = { 0.5, 1 } }
for name, info in uiVolumes do
	add(name, info[1], 10, 60, { group = "Ui", vary = 0.02, variants = info[2], priority = 2 })
end

-- Nhạc: mỗi bài Plaza, Bay, Flight có ba lớp phát đồng bộ; Cave, Hatch, Night chỉ một file
SoundBook.MUSIC_SETS = {
	Plaza = { "Nen", "GiaiDieu", "Trong" },
	Bay = { "Nen", "GiaiDieu", "Trong" },
	Flight = { "Nen", "GiaiDieu", "Trong" },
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
