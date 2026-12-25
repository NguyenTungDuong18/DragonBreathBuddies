--!strict
-- Layout: chỗ đặt mọi thứ trên HUD lúc đánh. Hàm thuần (không đụng Instance) để lune kiểm được ở 5 cỡ màn hình.
-- Mỗi mục là { kind = "rect" | "circle", x, y, w, h } theo pixel; hình tròn thì w = h = đường kính.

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
-- Nút nhảy của Roblox (PlayerScripts mặc định): 70 px nếu cạnh ngắn <= 500, không thì 120
function Layout.jumpZone(w: number, h: number): Item
	local size = if math.min(w, h) <= 500 then 70 else 120
	return { kind = "rect", x = w - (size * 1.5 - 10), y = h - size - 20, w = size, h = size, touch = false }
end

local function rect(x: number, y: number, w: number, h: number, touch: boolean?): Item
	return { kind = "rect", x = x, y = y, w = w, h = h, touch = touch == true }
end

local function circle(cx: number, cy: number, diameter: number, touch: boolean?): Item
	return { kind = "circle", x = cx - diameter / 2, y = cy - diameter / 2, w = diameter, h = diameter, touch = touch == true }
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

-- Góc (độ, ngược chiều kim đồng hồ, 0 = sang phải) của bốn nút quanh nút phun
local ANGLES: { [string]: number } = { Skill1 = 180, Skill2 = 136, Fusion = 92, Dash = 48 }

function Layout.compute(o: Options): { [string]: Item }
	local w, h = o.w, o.h
	local touch = o.input == "Touch"
	local base = math.clamp(math.min(w, h) / 500, 1, 1.4)
	local scale = base * (if touch then math.clamp(o.touchScale or 1, 0.7, 1.5) else 1)
	local function px(n: number): number
		return math.max(Layout.MIN_BUTTON, math.round(n * scale))
	end
	local out: { [string]: Item } = {}
	local L, T, R, B = 8, 4, 8, 8

	-- Trên trái: rồng chính, rồng phụ, nhiệm vụ
	out.me = rect(L, T, 212, 60)
	out.partner = rect(L, T + 64, 132, 28)
	out.quest = rect(L, T + 100, 236, 52)
	out.questSkip = rect(L, T + 156, 148, 48, true) -- chỉ có trong lúc học; băng rôn lùi xuống đây thì đè lên nó vài giây
	out.questNav = rect(L + 236 - 50, T + 101, 48, 48, true)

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
	local bossW = math.clamp(w - 2 * (gapLeft + 24), 250, 440)
	if gapRight - gapLeft >= 250 then
		bossW = math.min(bossW, gapRight - gapLeft)
		local x = math.clamp(w / 2 - bossW / 2, gapLeft, gapRight - bossW)
		out.boss = rect(x, T, bossW, 52)
	else
		bossW = math.min(360, w - gapLeft - R)
		out.boss = rect(math.clamp(w / 2 - bossW / 2, gapLeft, w - R - bossW), out.wallet.y + out.wallet.h + 4, bossW, 52)
	end
	-- Băng rôn: dưới thanh boss, lệch khỏi khối nhiệm vụ
	local bannerW = math.min(math.clamp(w - 2 * (gapLeft + 4), 240, 420), w - gapLeft - R)
	out.banner = rect(math.clamp(w / 2 - bannerW / 2, gapLeft, w - R - bannerW), math.max(out.boss.y + out.boss.h, out.wallet.y + out.wallet.h) + 8, bannerW, 56)

	-- Dưới: thanh kinh nghiệm chạy hết chiều ngang
	out.xp = rect(0, h - 6, w, 6)

	-- Dưới phải: nút phun hơi lớn, bốn chiêu xếp vòng cung phía trên bên trái
	local fire = math.round(px(88) * (if touch then 1 else 1.05))
	local skill = px(56)
	local gap = math.round(8 * scale)
	local rho = fire / 2 + skill / 2 + gap
	local jump = Layout.jumpZone(w, h)
	local dx, dy = if touch and o.inward then -math.round(w * 0.08) else 0, if touch and o.inward then -math.round(math.max(0, h - 300) * 0.1) else 0
	local fy = h - B - fire / 2 - 12
	local reach = rho * math.cos(math.rad(ANGLES.Dash)) + skill / 2
	local fx = if touch then jump.x - 12 - fire / 2 else w - R - 16 - reach
	local function cluster(cx: number, cy: number)
		out.fire = circle(cx, cy, fire, true)
		for name, angle in ANGLES do
			out[name] = circle(cx + rho * math.cos(math.rad(angle)), cy - rho * math.sin(math.rad(angle)), skill, true)
		end
		-- Cưỡi nằm bên trái nút Chiêu 1, nút Xuống xếp ngay trên nó
		local ride = out.Skill1.x + out.Skill1.w / 2 - skill - gap
		out.ride = circle(ride, out.Skill1.y + skill / 2, skill, true)
		out.down = circle(ride, out.Skill1.y + skill / 2 - skill - gap, skill, true)
	end
	cluster(fx + dx, fy + dy)
	-- Nút Lướt sát vùng nhảy của Roblox: nhích cụm sang trái cho tới khi hết đè
	if touch then
		local guard = 0
		while Layout.overlap(out.Dash, jump, 4) and guard < 40 do
			fx -= 4
			guard += 1
			cluster(fx + dx, fy + dy)
		end
	end
	-- Kéo cụm về trong màn hình nếu người chơi dời quá tay
	local minX, minY, maxX = math.huge, math.huge, 0
	for _, name in { "fire", "Skill1", "Skill2", "Fusion", "Dash", "ride", "down" } do
		local item: Item = out[name]
		minX = math.min(minX, item.x)
		minY = math.min(minY, item.y)
		maxX = math.max(maxX, item.x + item.w)
	end
	local shiftX = if minX < L then L - minX elseif maxX > w - R then w - R - maxX else 0
	local shiftY = if minY < T then T - minY else 0
	if shiftX ~= 0 or shiftY ~= 0 then
		cluster(fx + dx + shiftX, fy + dy + shiftY)
	end
	-- Băng rôn hẹp lại, rồi lùi sang trái (dưới khối nhiệm vụ) nếu chạm cụm nút: màn hình ngắn hoặc nút phóng to
	for _, name in { "fire", "Skill1", "Skill2", "Fusion", "Dash", "ride", "down" } do
		local item: Item = out[name]
		if Layout.overlap(out.banner, item, 6) then
			local right = item.x - 8
			out.banner.w = math.max(200, right - out.banner.x)
			out.banner.x = math.max(L, right - out.banner.w)
			out.banner.y = math.max(out.banner.y, if out.banner.x < gapLeft then out.quest.y + out.quest.h + 4 else 0)
		end
	end
	out.jump = jump
	return out
end

-- Các mục dùng để kiểm "không đè nhau": không tính khối mẹ chứa nút con và vùng nhảy
Layout.CHECKED = {
	"me", "partner", "quest", "menu", "wallet", "boss", "banner", "fire", "Skill1", "Skill2", "Fusion", "Dash", "ride", "down", "xp",
}

return Layout
