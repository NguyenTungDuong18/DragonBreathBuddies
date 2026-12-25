--!strict
-- Layout: chỗ đặt mọi thứ trên HUD lúc đánh. Hàm thuần (không đụng Instance) để lune kiểm được ở 6 cỡ màn hình.
-- Mỗi mục là { kind = "rect" | "circle", x, y, w, h } theo pixel; hình tròn thì w = h = đường kính.
-- Cảm ứng: cụm nút tròn ở ngón cái phải, máu và kinh nghiệm góc trái trên.
-- Bàn phím, tay cầm: thanh chiêu nằm ngang giữa dưới, trên nó là máu và mana, dưới nó là kinh nghiệm.

local Layout = {}

export type Item = { kind: string, x: number, y: number, w: number, h: number, touch: boolean }
export type Options = {
	w: number,
	h: number,
	input: string, -- "Touch" | "Gamepad" | "Keyboard"
	touchScale: number?, -- 0.7..1.5
	inward: boolean?, -- touchLayout "Left": cụm nút rời góc, lùi vào trong và lên trên cho tay dài, máy to
	band: number?, -- dải thanh Roblox nằm TRÊN y = 0 (ScreenGui chừa sẵn); nửa phải của dải còn trống
	bandLeft: number?, -- nút Roblox chiếm từ trái tới đây
}

Layout.MIN_BUTTON = 48
Layout.SLOTS = { "fire", "Skill1", "Skill2", "Fusion", "ride", "down" }

-- Nút nhảy của Roblox (PlayerScripts mặc định): 70 px nếu cạnh ngắn <= 500, không thì 120
function Layout.jumpZone(w: number, h: number): Item
	local size = if math.min(w, h) <= 500 then 70 else 120
	return { kind = "rect", x = w - (size * 1.5 - 10), y = h - size - 20, w = size, h = size, touch = false }
end

local function rect(x: number, y: number, w: number, h: number, touch: boolean?): Item
	return { kind = "rect", x = math.round(x), y = math.round(y), w = math.round(w), h = math.round(h), touch = touch == true }
end

local function circle(cx: number, cy: number, diameter: number): Item
	return { kind = "circle", x = cx - diameter / 2, y = cy - diameter / 2, w = diameter, h = diameter, touch = true }
end

function Layout.overlap(a: Item, b: Item, gap: number?): boolean
	local g = gap or 0
	if a.kind == "circle" and b.kind == "circle" then
		local dx, dy = (a.x + a.w / 2) - (b.x + b.w / 2), (a.y + a.h / 2) - (b.y + b.h / 2)
		return math.sqrt(dx * dx + dy * dy) < (a.w + b.w) / 2 + g
	end
	if a.kind == "circle" or b.kind == "circle" then
		local c, r = if a.kind == "circle" then a else b, if a.kind == "circle" then b else a
		local cx, cy = c.x + c.w / 2, c.y + c.h / 2
		local nx, ny = math.clamp(cx, r.x, r.x + r.w), math.clamp(cy, r.y, r.y + r.h)
		return (cx - nx) ^ 2 + (cy - ny) ^ 2 < (c.w / 2 + g) ^ 2
	end
	return a.x < b.x + b.w + g and b.x < a.x + a.w + g and a.y < b.y + b.h + g and b.y < a.y + a.h + g
end

-- Góc (độ, ngược chiều kim đồng hồ, 0 = sang phải) của ba nút quanh nút phun
local ANGLES: { [string]: number } = { Skill1 = 180, Skill2 = 136, Fusion = 92 }

-- Cụm nút tròn cho ngón cái
local function thumb(out: { [string]: Item }, o: Options, base: number)
	local w, h = o.w, o.h
	local scale = base * math.clamp(o.touchScale or 1, 0.7, 1.5)
	local function px(n: number): number
		return math.max(Layout.MIN_BUTTON, math.round(n * scale))
	end
	local fire, skill = px(88), px(56)
	local gap = math.round(8 * scale)
	local rho = fire / 2 + skill / 2 + gap
	local dx, dy = if o.inward then -math.round(w * 0.08) else 0, if o.inward then -math.round(math.max(0, h - 300) * 0.1) else 0
	local fx, fy = out.jump.x - 12 - fire / 2 + dx, h - 20 - fire / 2 + dy
	local function cluster(cx: number, cy: number)
		out.fire = circle(cx, cy, fire)
		for name, angle in ANGLES do
			out[name] = circle(cx + rho * math.cos(math.rad(angle)), cy - rho * math.sin(math.rad(angle)), skill)
		end
		-- Cưỡi nằm bên trái nút Chiêu 1, nút Xuống xếp ngay trên nó
		local ride = cx - rho - skill - gap
		out.ride = circle(ride, cy, skill)
		out.down = circle(ride, cy - skill - gap, skill)
	end
	cluster(fx, fy)
	-- Kéo cụm về trong màn hình nếu người chơi phóng to, dời quá tay
	local minX, minY = math.huge, math.huge
	for _, name in Layout.SLOTS do
		local item: Item = out[name]
		minX, minY = math.min(minX, item.x), math.min(minY, item.y)
	end
	if minX < 8 or minY < 4 then
		cluster(fx + math.max(0, 8 - minX), fy + math.max(0, 4 - minY))
	end
	out.mountHint = rect(math.max(8, out.ride.x - 8 - 240), h - 40, math.min(240, out.ride.x - 16), 32)
end

-- Thanh ngang giữa dưới: máu, mana, bốn ô vuông (Cưỡi bên trái, Xuống bên phải), kinh nghiệm
local function hotbar(out: { [string]: Item }, o: Options)
	local w, h = o.w, o.h
	local scale = math.clamp(math.min(w / 1280, h / 720), 0.72, 1.35)
	local slot, gap = math.max(Layout.MIN_BUTTON, math.round(68 * scale)), math.round(8 * scale)
	local barW = math.min(math.max(4 * slot + 3 * gap, math.round(560 * scale)), w - 16)
	local x = (w - barW) / 2
	local xpH, hpH, manaH = math.round(math.max(20, 20 * scale)), math.round(math.max(20, 22 * scale)), 16
	out.xp = rect(x, h - 8 - xpH, barW, xpH)
	local top = out.xp.y - gap - slot
	local left = (w - 4 * slot - 3 * gap) / 2
	for i, name in { "fire", "Skill1", "Skill2", "Fusion" } do
		out[name] = rect(left + (i - 1) * (slot + gap), top, slot, slot, true)
	end
	out.ride = rect(left - slot - 2 * gap, top, slot, slot, true)
	out.down = rect(left + 4 * (slot + gap) + gap, top, slot, slot, true)
	out.mana = rect(x, top - gap - manaH, barW, manaH)
	out.hp = rect(x, out.mana.y - 3 - hpH, barW, hpH)
	out.tray = rect(x - 12, out.hp.y - 9, barW + 24, h - out.hp.y + 9) -- khay sau cả cụm
	out.mountHint = rect(w / 2 - 130, out.hp.y - (if h < 400 then 33 else 45), 260, 32)
end

function Layout.compute(o: Options): { [string]: Item }
	local w, h = o.w, o.h
	local touch = o.input == "Touch"
	local base = math.clamp(math.min(w, h) / 500, 1, 1.4)
	local out: { [string]: Item } = {}
	local L, T, R = 8, 4, 8
	out.jump = Layout.jumpZone(w, h)
	if touch then
		thumb(out, o, base)
	else
		hotbar(out, o)
	end

	-- Trên trái: rồng chính, rồng phụ, nhiệm vụ. Cảm ứng thì ba thanh đo nằm cạnh chân dung, không thì là tên và độ hiếm
	local face = if touch or h < 500 then 60 elseif h < 900 then 76 else 100
	out.me = rect(L, T, face, face)
	if touch then
		out.hp, out.mana, out.xp = rect(L + 66, T, 170, 22), rect(L + 66, T + 24, 170, 14), rect(L + 66, T + 40, 170, 20)
	end
	local short = not touch and h < 400 -- cửa sổ thấp có thanh chiêu: rồng phụ lên nằm dưới tên, nhường chỗ
	out.name = rect(L + face + 8, T, 168, if short then 30 else face)
	out.partner = if short then rect(L + face + 8, T + 32, 150, 28) else rect(L, T + face + 5, 150, 28)
	local y = T + face + (if short then 4 else 39)
	out.quest = rect(L, y, 236, 52)
	out.questSkip = rect(L, y + 56, 148, 48, true) -- chỉ có trong lúc học; băng rôn lùi xuống đây thì đè lên nó vài giây
	out.questNav = rect(L + 236 - 50, y + 2, 48, 48, true)

	-- Trên phải: sáu nút menu một hàng, dưới là ví tiền
	local mb = math.clamp(math.round(48 * base), Layout.MIN_BUTTON, 52)
	local menuW = 6 * mb + 5 * 6
	-- Sáu nút nằm ngang hàng với thanh Roblox để trả chỗ cho cảnh chơi; dải hẹp quá thì xuống dưới
	local band = o.band or 0
	local inBand = band >= 52 and w - R - menuW > (o.bandLeft or 0) + 8
	local my = if inBand then math.round(-band + math.max(5, (band - mb) / 2)) else T
	local below = math.max(T, my + mb + 6)
	out.menu = rect(w - R - menuW, my, menuW, mb, true)
	out.admin = rect(out.menu.x - mb - 6, my, mb, mb, true)
	for i, name in { "Egg", "Dragons", "Map", "Book", "Nest", "Settings" } do
		out["menu" .. name] = rect(w - R - menuW + (i - 1) * (mb + 6), my, mb, mb, true)
	end
	out.wallet = rect(w - R - 204, below, 204, 34)

	-- Thanh boss: hàng trên nếu chỗ giữa đủ rộng, không thì ngay dưới hai khối góc
	local gapLeft, gapRight = L + 236 + 12, (if my + mb <= 0 then out.wallet.x else math.min(out.menu.x, out.wallet.x)) - 12
	local bossW = math.clamp(w - 2 * (gapLeft + 24), 250, if touch then 440 else 620)
	if gapRight - gapLeft >= 250 then
		bossW = math.min(bossW, gapRight - gapLeft)
		out.boss = rect(math.clamp(w / 2 - bossW / 2, gapLeft, gapRight - bossW), T, bossW, 52)
	else
		bossW = math.min(360, w - gapLeft - R)
		out.boss = rect(math.clamp(w / 2 - bossW / 2, gapLeft, w - R - bossW), out.wallet.y + out.wallet.h + 4, bossW, 52)
	end
	-- Băng rôn: dưới thanh boss, lệch khỏi khối nhiệm vụ
	local bannerW = math.min(math.clamp(w - 2 * (gapLeft + 4), 240, 460), w - gapLeft - R)
	out.banner = rect(math.clamp(w / 2 - bannerW / 2, gapLeft, w - R - bannerW), math.max(out.boss.y + out.boss.h, out.wallet.y + out.wallet.h) + (if short then 2 else 8), bannerW, 56)
	-- Màn chữ lên cấp, tiến hóa: phần ba trên, giữa màn hình, chỉ là chữ nên không chặn bấm
	local momentY = math.max(out.banner.y, h * 0.14)
	out.moment = rect(0, momentY, w, math.clamp(h * 0.3, 120, 210))

	-- Băng rôn hẹp lại, rồi lùi sang trái (dưới khối nhiệm vụ) nếu chạm cụm nút: màn hình ngắn hoặc nút phóng to
	if touch then
		for _, name in Layout.SLOTS do
			local item: Item = out[name]
			if Layout.overlap(out.banner, item, 6) then
				local right = math.floor(item.x - 8)
				out.banner.w = math.max(200, right - out.banner.x)
				out.banner.x = math.max(L, right - out.banner.w)
				out.banner.y = math.max(out.banner.y, if out.banner.x < gapLeft then out.quest.y + out.quest.h + 4 else 0)
			end
		end
	end
	return out
end

-- Các mục dùng để kiểm "không đè nhau": không tính khối mẹ chứa nút con và vùng nhảy. mountHint nhường chỗ khi có băng rôn (CombatHud)
Layout.CHECKED = {
	"me", "hp", "mana", "xp", "partner", "quest", "menu", "wallet", "boss", "banner", "fire", "Skill1", "Skill2", "Fusion", "ride", "down", "mountHint",
}

return Layout
