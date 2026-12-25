--!strict
-- Recipes: công thức phối tiếng. Mỗi tiếng là 1-4 lớp bản thu thật (Library) chồng nhau: đầu (đanh, kêu ngay), thân, đuôi.
-- Mỗi nhóm có phương án A và B để Dương nghe rồi chọn (bảng admin, "Âm A/B"). Chọn xong thì xóa phương án kia.
-- Tiếng chưa có công thức vẫn lấy từ gói cũ (SoundPool.sourceOf).
local Library = require(script.Parent.Library)

local Recipes = {}

export type Source = { id: string, speed: number, volume: number, from: number, to: number, real: boolean, slow: boolean, vary: number?, eq: { number }?, drive: number?, fade: number? }
export type Layer = { at: number, sources: { Source } }
export type Choice = "A" | "B"

type Options = { at: number?, volume: number?, pitch: number?, vary: number?, eq: { number }?, drive: number?, cut: number?, fade: number? }

-- Một lớp: các bản thu thay phiên nhau (không lặp lại bản vừa phát) và cách xử lý.
--   at: trễ (giây); pitch: tốc độ phát, dưới 1 là trầm và to xác hơn; vary: lệch cao độ ngẫu nhiên; eq: { trầm, trung, cao } dB; drive: méo 0..1;
--   cut: chỉ dùng ngần ấy giây (của file) tính từ chỗ bắt đầu; fade: nhỏ dần ở cuối (giây)
local function layer(keys: { string }, options: Options?): Layer
	local o: Options = options or {}
	local sources: { Source } = {}
	for _, key in keys do
		local take = Library[key]
		if not take then
			error("Recipes: Library không có " .. key)
		end
		local from, to = take.from or 0, take.to or take.seconds
		if o.cut then
			to = math.min(to, from + o.cut)
		end
		table.insert(sources, {
			id = "rbxassetid://" .. take.id, from = from, to = to, real = true, slow = false,
			speed = o.pitch or 1, volume = o.volume or 1, vary = o.vary or 0.04, eq = o.eq, drive = o.drive, fade = o.fade or 0.12,
		})
	end
	return { at = o.at or 0, sources = sources }
end

local book: { [string]: { group: string, A: { Layer }, B: { Layer } } } = {}
Recipes.book = book
Recipes.GROUPS = { "Roar" } -- thứ tự hiện trong bảng admin
Recipes.SAMPLE = { Roar = "AdultRoar" } :: { [string]: string } -- tiếng nghe thử khi đổi phương án
local choice: { [string]: Choice } = {}

local function add(group: string, name: string, a: { Layer }, b: { Layer })
	book[name] = { group = group, A = a, B = b }
end

---------------------------------------------------------------- Roar: tiếng gầm ba giai đoạn
-- A: sư tử vồ, hạ thật trầm, có sấm lót. B: gầm ngắn, sắc hơn, đuôi khò khè dài
add("Roar", "AdultRoar", {
	layer({ "LionLunge2", "LionLunge5" }, { pitch = 0.62, eq = { 4, 0, -5 }, drive = 0.12, cut = 2.3, fade = 0.6 }),
	layer({ "LionBeast6", "LionGargle2" }, { at = 0.04, pitch = 0.45, volume = 0.8, eq = { 6, -3, -14 }, cut = 1.7, fade = 0.8 }),
	layer({ "ThunderLion3", "ThunderLion6" }, { at = 0.1, pitch = 0.7, volume = 0.55, eq = { 3, -4, -12 }, cut = 2.9, fade = 1 }),
}, {
	layer({ "LionBlast2", "LionBlast4" }, { pitch = 0.55, eq = { 5, 0, -4 }, drive = 0.18 }),
	layer({ "LionRumble1", "LionGargle2" }, { at = 0.12, pitch = 0.52, volume = 0.85, eq = { 6, -2, -10 }, cut = 2, fade = 0.8 }),
	layer({ "ThunderLion3" }, { at = 0.02, pitch = 0.55, volume = 0.5, eq = { 5, -6, -18 }, cut = 2.2, fade = 1 }),
})
add("Roar", "AdultGrowl", {
	layer({ "LionSnarl1", "LionSnarl3", "LionSnarl8" }, { pitch = 0.6, eq = { 5, 0, -8 }, cut = 1.5, fade = 0.5 }),
	layer({ "LionTired12", "LionTired26" }, { at = 0.08, pitch = 0.5, volume = 0.7, eq = { 5, -3, -14 }, cut = 1.2, fade = 0.5 }),
}, {
	layer({ "LionRumble1", "LionBeast6" }, { pitch = 0.62, eq = { 5, 0, -9 }, cut = 1.5, fade = 0.5 }),
})
add("Roar", "AdultBreathe", {
	layer({ "LionTired2", "LionTired12" }, { pitch = 0.6, volume = 0.8, eq = { 4, -2, -10 }, cut = 1.5, fade = 0.6 }),
}, {
	layer({ "LionGargle2" }, { pitch = 0.55, volume = 0.7, eq = { 5, -2, -12 }, cut = 1.4, fade = 0.7 }),
})
add("Roar", "YouthCall", {
	layer({ "LionBlast2", "LionBlast4" }, { pitch = 0.92, eq = { 2, 0, -3 } }),
	layer({ "LionSnarl1", "LionSnarl3" }, { at = 0.06, pitch = 0.8, volume = 0.5, eq = { 3, 0, -8 }, cut = 1.4, fade = 0.4 }),
}, {
	layer({ "LionLunge2", "LionLunge5" }, { eq = { 2, 0, -3 }, cut = 1.6, fade = 0.5 }),
})

---------------------------------------------------------------- tra cứu
function Recipes.of(name: string): { Layer }?
	local both = book[name]
	return if not both then nil elseif choice[both.group] == "B" then both.B else both.A
end

-- Tên kho Sound của một lớp (A và B không dùng chung)
function Recipes.key(name: string, index: number): string
	return `{name}/{choice[book[name].group] or "A"}{index}`
end

function Recipes.choice(group: string): Choice
	return choice[group] or "A"
end

function Recipes.choose(group: string, pick: Choice)
	choice[group] = pick
end

return Recipes
