--!strict
-- Library: các bản THU THẬT lấy từ Creator Store, chỉ của ProSoundEffects hoặc tài khoản Roblox (Roblox cấp phép, miễn phí). Dương đồng ý 25/12/2026.
-- Khóa -> { mã, tên trên Creator Store, giây dài, người đăng, bắt đầu nghe thấy, hết phần dùng được }.
-- Hai số cuối đo bằng AudioPlayer:GetWaveformAsync trong Studio: bỏ khoảng lặng đầu file để tiếng kêu ngay. Chưa đo thì để trống (dùng cả file).
-- Thêm tiếng: tra bằng search_asset, KHÔNG lấy của người chơi khác. Canh: tests/audio.luau.
export type Take = { id: string, title: string, seconds: number, by: "ProSoundEffects" | "Roblox", from: number?, to: number? }

local function take(id: string, title: string, seconds: number, from: number?, to: number?, by: "Roblox"?): Take
	return { id = id, title = title, seconds = seconds, by = by or "ProSoundEffects", from = from, to = to }
end

local Library: { [string]: Take } = {
	-- Thú lớn
	LionLunge2 = take("9125629224", "Lion Roar Short Attack Lunge Jumping Fighting 2", 3.7),
	LionLunge5 = take("9125629454", "Lion Roar Short Attack Lunge Jumping Fighting 5", 3.6),
	LionBlast2 = take("9116302323", "Lion Roar Short Blast Attack Angry Sharp 2", 1.5),
	LionBlast4 = take("9116302511", "Lion Roar Short Blast Attack Angry Sharp 4", 1.8),
	LionSnarl1 = take("9116303194", "Lion Roar Snarl Growl Inhale Exhale 1", 2.6),
	LionSnarl3 = take("9116303533", "Lion Roar Snarl Growl Inhale Exhale 3", 3.3),
	LionSnarl8 = take("9116303929", "Lion Roar Snarl Growl Inhale Exhale 8", 3.1),
	LionRumble1 = take("9116300504", "Lion Roar Growl Exhale Low Rumble Breath 1", 5.8),
	LionBeast6 = take("9116292585", "Lion Roar Beast Snarl Inhale Exhale Breath 6", 4.5),
	LionGargle2 = take("9116299987", "Lion Roar Gargle Low Inhale Beast 2", 6.0),
	LionTired2 = take("9116306703", "Lion Roar Tired 2", 4.0),
	LionTired12 = take("9116304872", "Lion Roar Tired 12", 1.7),
	LionTired26 = take("9116305961", "Lion Roar Tired 26", 1.3),
	-- Sấm trộn tiếng sư tử
	ThunderLion3 = take("9120031442", "Thunder With Lion Roar Searing Blast Growl 3", 4.1, nil, nil, "Roblox"),
	ThunderLion6 = take("9120029810", "Thunder With Lion Roar Searing Blast 6", 6.4),
}

return Library
