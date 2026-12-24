--!strict
-- Recolor: đổi màu đỉnh theo vai trò (thân, bụng, bờm, sừng, mắt...). Hàm thuần, không đụng tới Roblox.
-- Mesh chỉ có các màu phẳng của bảng gốc, cộng thêm phần tối dần ở kẽ (bóng góc) và chuyển màu trong mắt.
-- Mỗi vai trò vì thế là một ĐOẠN THẲNG màu [a, b]. Màu lạ được gán vào đoạn gần nhất và giữ lại độ lệch sáng tối.
local Palettes = require(script.Parent.Palettes)

type V = { number }
type Segment = { a: V, b: V, ab: V, len2: number, ta: V, tb: V, keep: boolean, bias: number }
local Recolor = {}

local function srgb(x: number): number
	return if x <= 0.04045 then x / 12.92 else ((x + 0.055) / 1.055) ^ 2.4
end
local function gamma(x: number): number
	x = math.clamp(x, 0, 1)
	return if x <= 0.0031308 then x * 12.92 else 1.055 * x ^ (1 / 2.4) - 0.055
end
-- OKLab: khoảng cách trong không gian này gần với mắt người thấy
local function toLab(r: number, g: number, b: number): V
	r, g, b = srgb(r), srgb(g), srgb(b)
	local l = (0.4122214708 * r + 0.5363325363 * g + 0.0514459929 * b) ^ (1 / 3)
	local m = (0.2119034982 * r + 0.6806995451 * g + 0.1073969566 * b) ^ (1 / 3)
	local s = (0.0883024619 * r + 0.2817188376 * g + 0.6299787005 * b) ^ (1 / 3)
	return {
		0.2104542553 * l + 0.793617785 * m - 0.0040720468 * s,
		1.9779984951 * l - 2.428592205 * m + 0.4505937099 * s,
		0.0259040371 * l + 0.7827717662 * m - 0.808675766 * s,
	}
end
local function toRgb(v: V): (number, number, number)
	local l = (v[1] + 0.3963377774 * v[2] + 0.2158037573 * v[3]) ^ 3
	local m = (v[1] - 0.1055613458 * v[2] - 0.0638541728 * v[3]) ^ 3
	local s = (v[1] - 0.0894841775 * v[2] - 1.291485548 * v[3]) ^ 3
	return gamma(4.0767416621 * l - 3.3077115913 * m + 0.2309699292 * s),
		gamma(-1.2684380046 * l + 2.6097574011 * m - 0.3413193965 * s),
		gamma(-0.0041960863 * l - 0.7034186147 * m + 1.707614701 * s)
end
local function hex(text: string): V
	return {
		tonumber(string.sub(text, 1, 2), 16) :: number / 255,
		tonumber(string.sub(text, 3, 4), 16) :: number / 255,
		tonumber(string.sub(text, 5, 6), 16) :: number / 255,
	}
end
local function list(text: string): { V }
	local out: { V } = {}
	for word in string.gmatch(text, "%x+") do
		out[#out + 1] = hex(word)
	end
	return out
end
local function mix(a: V, b: V, t: number): V
	return { a[1] + (b[1] - a[1]) * t, a[2] + (b[2] - a[2]) * t, a[3] + (b[3] - a[3]) * t }
end
local function times(a: V, b: V): V
	return { a[1] * b[1], a[2] * b[2], a[3] * b[3] }
end
local WHITE, BLACK = { 1, 1, 1 }, { 0, 0, 0 }
Recolor.toLab, Recolor.hex, Recolor.list, Recolor.toRgb = toLab, hex, list, toRgb

local function builder(): ({ Segment }, (V, V, V?, V?, number?) -> ())
	local segments: { Segment } = {}
	local function push(a: V, b: V, ta: V?, tb: V?, bias: number?)
		local la, lb = toLab(a[1], a[2], a[3]), toLab(b[1], b[2], b[3])
		local ab = { lb[1] - la[1], lb[2] - la[2], lb[3] - la[3] }
		local x, y = ta or a, tb or ta or b
		segments[#segments + 1] = {
			a = la, b = lb, ab = ab, len2 = ab[1] ^ 2 + ab[2] ^ 2 + ab[3] ^ 2,
			ta = toLab(x[1], x[2], x[3]), tb = toLab(y[1], y[2], y[3]), keep = ta == nil, bias = bias or 0,
		}
	end
	return segments, push
end

local function compile(segments: { Segment }): (Color3) -> Color3
	return function(color: Color3): Color3
		local p = toLab(color.R, color.G, color.B)
		local best: Segment, bestD, bestT = segments[1], math.huge, 0
		for _, s in segments do
			local x, y, z = p[1] - s.a[1], p[2] - s.a[2], p[3] - s.a[3]
			local t = if s.len2 > 1e-9 then math.clamp((x * s.ab[1] + y * s.ab[2] + z * s.ab[3]) / s.len2, 0, 1) else 0
			local d = (x - s.ab[1] * t) ^ 2 + (y - s.ab[2] * t) ^ 2 + (z - s.ab[3] * t) ^ 2 + s.bias
			if d < bestD then
				best, bestD, bestT = s, d, t
			end
		end
		if best.keep then
			return color
		end
		local source, target = mix(best.a, best.b, bestT), mix(best.ta, best.tb, bestT)
		-- giữ chênh lệch sáng tối của màu lạ, chỉ giữ chút sắc lệch để không bị bẩn màu
		local dl = math.clamp(p[1] - source[1], -0.12, 0.12)
		local r, g, b = toRgb({
			math.clamp(target[1] + dl, 0, 1),
			target[2] + (p[2] - source[2]) * 0.25,
			target[3] + (p[3] - source[3]) * 0.25,
		})
		return Color3.new(r, g, b)
	end
end

-- Hàm đổi màu của một loài. nil nếu là loài Thường hoặc không có trong bảng.
function Recolor.species(speciesId: string, stage: string?): ((Color3) -> Color3)?
	local new = Palettes.SPECIES[speciesId]
	if not new then
		return nil
	end
	local element = string.match(speciesId, "^(Fire)") or string.match(speciesId, "^(Ice)") or string.match(speciesId, "^(Storm)") or "Wind"
	local adult = stage == "Adult"
	local old: any = if adult then Palettes.ADULT[element] else Palettes.SOURCE[element]
	local segments, push = builder()

	-- nhóm giữ nguyên: răng, lòng trắng, lưỡi, họng, thảm thổ cẩm
	push(WHITE, WHITE)
	push(hex("8E2436"), hex("5A1428"))
	push(hex("FF8D93"), hex("E0606E"))
	if adult then
		push(hex(old.sclera), hex(old.sclera), times(hex(new.ink), { 0.75, 0.75, 0.75 }))
	end
	for _, c in list(old.cloth) do
		push(c, c, nil, nil, 1e-6)
	end
	if not adult then
		push(WHITE, hex(old.white), WHITE, hex(new.white or old.white))
	end

	-- da: màu phẳng -> cùng màu bị bóng kẽ làm tối
	local function skin(oldTri: { V }, newTri: { V }, oldDark: V, newDark: V)
		for i, c in oldTri do
			push(c, times(c, oldDark), newTri[i], times(newTri[i], newDark))
		end
	end
	local function shade(body: { V }, belly: { V }): V
		local k = { 0, 0, 0 }
		for i = 1, 3 do
			local dk = 1 - 0.8 + 0.8 * math.min(belly[3][i] * 0.35 + body[3][i] * 0.45 + 0.1, 1)
			k[i] = 1 - 0.55 + 0.55 * dk
		end
		return k
	end
	local ob, nb, oy, ny = list(old.body), list(new.body), list(old.belly), list(new.belly)
	if adult then
		-- lớn lên thì màu trầm và gắt hơn: nhìn uy nghi, không còn vẻ kẹo ngọt
		nb = { mix(nb[1], nb[2], 0.35), mix(nb[2], nb[3], 0.18), mix(nb[3], hex(new.ink), 0.25) }
	end
	local od, nd = shade(ob, oy), shade(nb, ny)
	skin(ob, nb, od, nd)
	skin(oy, ny, od, nd)
	local lineOld, lineNew = mix(hex(old.line), oy[3], 0.1), mix(hex(new.line), ny[3], 0.1)
	push(times(lineOld, od), mix(hex(old.line), oy[3], 0.25), times(lineNew, nd), mix(hex(new.line), ny[3], 0.25))
	push(hex(old.line), hex(old.line), hex(new.line))
	if old.sock then
		local sock = list(new.sock)
		skin(list(old.sock), if adult then { mix(sock[1], sock[2], 0.4), sock[2], mix(sock[3], hex(new.ink), 0.2) } else sock, od, nd)
	end

	local function tri(a: string, b: string, bias: number?)
		local x, y = list(a), list(b)
		for i, c in x do
			push(c, c, y[i], y[i], bias)
		end
	end
	for i, band in old.mane do
		tri(band, new.mane[i])
	end
	local fin = new.fin or { new.mane[1], new.mane[2], new.mane[4] }
	for i, band in old.fin do
		tri(band, fin[i], 1e-7)
	end
	local newScale = new.scale or `{string.sub(new.body, 1, 6)} {string.sub(new.body, 8, 13)} {string.sub(new.body, 15, 20)}`
	tri(old.scale, newScale, 1e-7)
	if old.adultScale then
		tri(old.adultScale, newScale, 2e-7)
	end
	tri(old.horn, new.horn, 1e-7)
	if adult then
		local function deep(k: number): V
			return mix(nb[3], hex(new.ink), k)
		end
		local function flat(source: string, target: { V })
			for i, c in list(source) do
				push(c, c, target[i], target[i], 1e-7)
			end
		end
		flat(old.plate, { deep(0), deep(0.35), deep(0.7) }) -- giáp vai, giáp lưng
		tri(old.rim, new.metal, 1e-7) -- viền giáp
		push(hex(old.glow), hex(old.glow), list(new.mane[4])[1], nil, 1e-7)
		push(hex(old.glow2), hex(old.glow2), hex(new.mark), nil, 2e-7)
		local h = list(new.horn)
		flat(old.claw3, { mix(WHITE, h[1], 0.6), mix(h[1], h[2], 0.7), mix(h[3], hex(new.ink), 0.35) })
		push(hex(old.ear), hex(old.ear), mix(nb[3], hex(new.ear), 0.35))
	end
	tri(old.tip, new.tip, 1e-7)
	tri(old.whisk, new.whisk or new.mane[3], 3e-7)
	-- vuốt: từ sáng tới tối, chỉ ngả nhẹ theo sừng
	if not adult then
		local claw, newClaw = hex(old.claw), mix(hex(old.claw), list(new.horn)[1], 0.6)
	push(claw, times(claw, { 0.8, 0.8, 0.8 }), newClaw, times(newClaw, { 0.8, 0.8, 0.8 }), 1e-7)
	-- tai: hồng tai -> má
	push(hex(old.ear), mix(hex(old.ear), hex(old.blush), 0.5), hex(new.ear), mix(hex(new.ear), hex(new.blush), 0.5))
	push(hex(old.blush), hex(old.blush), hex(new.blush))
	end
	if not adult then
	push(hex(old.mark), hex(old.mark), hex(new.mark), nil, if old.mark == "FFFFFF" then 1e-4 else 4e-7)
	push(hex(old.mark2), hex(old.mark2), hex(new.mark2), nil, 4e-7)
	end
	if old.extra then
		tri(old.extra, new.extra, 2e-7)
		local dark = list(old.extra)[3]
		push(dark, times(dark, { 0.8, 0.8, 0.8 }), list(new.extra)[3], times(list(new.extra)[3], { 0.8, 0.8, 0.8 }))
	end
	if old.collar then
		for i, band in old.collar do
			tri(band, (new.collar or old.collar :: { string })[i], 2e-7)
		end
	end
	if old.lid then
		tri(old.lid, new.lid or old.lid :: string)
	end
	-- mắt và nét mực
	local io, inn = list(old.iris), list(new.iris)
	local inkOld, inkNew = hex(old.ink), hex(new.ink)
	push(BLACK, inkOld, BLACK, inkNew)
	push(times(inkOld, { 0.62, 0.62, 0.62 }), io[1], times(inkNew, { 0.62, 0.62, 0.62 }), inn[1])
	push(io[1], io[2], inn[1], inn[2])
	push(io[2], io[3], inn[2], inn[3])
	push(io[1], io[3], inn[1], inn[3])
	push(io[3], io[4], inn[3], inn[4])
	push(io[2], io[4], inn[2], inn[4], 1e-6)
	push(mix(ob[3], inkOld, 0.7), mix(ob[3], inkOld, 0.4), mix(nb[3], inkNew, 0.7), mix(nb[3], inkNew, 0.4)) -- lỗ mũi
	return compile(segments)
end

-- Màu phụ kiện: đồng -> kim loại của loài, lụa đỏ -> lụa của loài, còn lại giữ nguyên
function Recolor.ornament(metal: string, silk: string, ink: string?): (Color3) -> Color3
	local segments, push = builder()
	local base = Palettes.ORNAMENT
	local mo, mn, so, sn = list(base.metal), list(metal), list(base.silk), list(silk)
	push(WHITE, WHITE)
	for i = 1, 3 do
		push(mo[i], mo[i], mn[i])
		push(so[i], so[i], sn[i])
	end
	push(mix(mo[3], hex(base.ink), 0.5), mix(mo[3], hex(base.ink), 0.5), mix(mn[3], hex(ink or base.ink), 0.45))
	push(hex(base.ink), hex(base.ink), hex(ink or base.ink))
	local f = compile(segments)
	-- màu không thuộc hai nhóm trên (hoa văn riêng) thì để nguyên
	local own: { V } = {}
	for _, group in { mo, so } do
		for _, c in group do
			own[#own + 1] = toLab(c[1], c[2], c[3])
		end
	end
	for _, c in { hex(base.ink), mix(mo[3], hex(base.ink), 0.5) } do
		own[#own + 1] = toLab(c[1], c[2], c[3])
	end
	return function(color: Color3): Color3
		local p = toLab(color.R, color.G, color.B)
		for _, c in own do
			if (p[1] - c[1]) ^ 2 + (p[2] - c[2]) ^ 2 + (p[3] - c[3]) ^ 2 < 0.0004 then
				return f(color)
			end
		end
		return color
	end
end

return Recolor
