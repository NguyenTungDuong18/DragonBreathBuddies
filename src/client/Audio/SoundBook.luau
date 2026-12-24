--!strict
-- SoundBook: cách phát từng tiếng: nhóm, độ to, tầm nghe (stud), số tiếng kêu cùng lúc, độ lệch cao độ ngẫu nhiên.
export type Entry = {
	group: "Sfx" | "Ui" | "Music",
	volume: number,
	near: number, -- trong tầm này nghe to đều
	far: number, -- xa hơn thì không phát
	voices: number,
	vary: number,
	loop: boolean,
	variants: number, -- 3 nghĩa là có Tên1, Tên2, Tên3, chọn ngẫu nhiên
	gap: number, -- hai lần phát cách nhau ít nhất (giây)
}

local SoundBook = {}
local entries: { [string]: Entry } = {}
SoundBook.entries = entries

local function add(name: string, volume: number, near: number, far: number, more: { [string]: any }?)
	local entry: any = { group = "Sfx", volume = volume, near = near, far = far, voices = 2, vary = 0.04, loop = false, variants = 1, gap = 0.03 }
	for key, value in more or {} do
		entry[key] = value
	end
	entries[name] = entry
end

SoundBook.ELEMENTS = { "Fire", "Ice", "Storm", "Wind" }
for _, element in SoundBook.ELEMENTS do
	add("BreathStart" .. element, 0.6, 14, 130, { voices = 4 })
	add("BreathLoop" .. element, 0.55, 14, 130, { voices = 5, loop = true, vary = 0.05 })
	add("BreathEnd" .. element, 0.45, 14, 110, { voices = 4 })
end
add("CrystalHit", 0.4, 12, 90, { voices = 3, vary = 0.09, gap = 0.08 })
add("CrystalCrack", 0.55, 14, 110, { voices = 3, vary = 0.06 })
add("CrystalBreak", 0.75, 18, 150, { voices = 3 })
add("Gold", 0.45, 12, 80, { voices = 4, vary = 0.05 })
add("Heart", 0.5, 12, 80)
add("EggWobble", 0.5, 14, 90, { vary = 0.06 })
add("EggCrack", 0.65, 16, 110, { variants = 3 })
add("EggBurst", 0.8, 18, 160)
add("BabyChirp", 0.5, 12, 80, { variants = 3, voices = 3, vary = 0.07 })
add("YouthCall", 0.6, 18, 140, { variants = 2, voices = 3, vary = 0.05 })
add("AdultRoar", 1, 40, 420, { variants = 3, voices = 3, vary = 0.03, gap = 0.4 })
add("FlightWind", 0.45, 10, 60, { voices = 1, loop = true, vary = 0 })
add("MountHop", 0.5, 12, 80, { voices = 3 })
add("AdultLand", 0.9, 30, 240, { voices = 3 })
add("FootHeavy", 0.45, 18, 120, { voices = 3, vary = 0.08, gap = 0.12 })
add("LanternBell", 0.3, 14, 100, { vary = 0.09 })
add("CaveDrip", 0.4, 10, 90, { variants = 2, voices = 3, vary = 0.14 })
add("SeaLoop", 0.3, 10, 60, { voices = 1, loop = true, vary = 0 })
add("TornadoBurst", 0.9, 30, 260, { voices = 3 })
add("TornadoLoop", 0.7, 26, 220, { voices = 3, loop = true })
-- Khúc hiệu: nhạc ngắn nhưng thuộc nhóm tiếng động, để tắt nhạc vẫn nghe
add("StingAscend", 0.85, 40, 300, { voices = 1, vary = 0 })
add("StingFusion", 0.6, 40, 220, { vary = 0 })
add("StingLevelUp", 0.6, 20, 120, { vary = 0 })
for _, rarity in { "Common", "Rare", "Epic", "Legendary", "Mythic" } do
	add("StingHatch" .. rarity, 0.7, 26, 260, { voices = 1, vary = 0 })
end
local uiVolumes: { [string]: number } = { UiClick = 0.35, UiOpen = 0.4, UiClose = 0.35, UiError = 0.4, UiBuy = 0.5 }
for name, volume in uiVolumes do
	add(name, volume, 10, 60, { group = "Ui", vary = 0.02 })
end
for _, name in { "MusicBay", "MusicFlight", "MusicPlaza", "MusicCave" } do
	add(name, 0.42, 10, 60, { group = "Music", voices = 1, vary = 0, loop = true })
end

return SoundBook
