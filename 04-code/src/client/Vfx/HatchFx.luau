--!strict
--!optimize 2
-- HatchFx: trứng nở. crack 3 lần (sáng dần), burst (0,6 giây ánh độ hiếm rồi vỏ bung), pillar cho Huyền thoại trở lên.
--   cf = chân trứng (đáy trứng chạm bệ), trứng cao khoảng 4 stud. Vỏ bung ở giây HatchFx.BURST_AT sau khi gọi burst: lúc đó gọi EggView:Open().
local Common = require(script.Parent.Common)
local Kit = require(script.Parent.Skill.Kit)
local Soft = require(script.Parent.Soft)

local HatchFx = {}

export type Options = { quality: string, reduced: boolean }

local sin, cos, tau, min = math.sin, math.cos, math.pi * 2, math.min
local smooth, span, hash, outCubic = Kit.smooth, Kit.span, Kit.hash, Kit.outCubic
local UP = Vector3.yAxis
HatchFx.BURST_AT = 0.6
HatchFx.PILLAR_TIME = 7
local RANK: { [string]: number } = { Common = 1, Rare = 2, Epic = 3, Legendary = 4, Mythic = 5 }
local SHELL: { [string]: Color3 } = { Fire = Color3.fromHex("FFD1AD"), Wind = Color3.fromHex("CCFFEB"), Ice = Color3.fromHex("D1F0FF"), Storm = Color3.fromHex("E6D6FF") }

local function run(at: Vector3, element: string, opts: Options, meshes: { string }, start: (Kit.Scene) -> (number) -> boolean)
	local el = if Kit.PALETTE[element] then element else "Fire"
	Kit.run({ origin = at, aim = at, element = el, quality = opts.quality, reduced = opts.reduced == true, mine = true, seed = math.random(1, 90) }, { meshes = meshes, start = start })
end
local function hueOf(rarity: string): (string, { Color3 })
	local name = if RANK[rarity] then rarity else "Common"
	return name, Soft.HUE[name]
end
-- ánh sáng lọt qua khe vỏ: vài tia mềm tỏa từ ruột trứng, quay chậm
local function leak(scene: Kit.Scene, core: Vector3, n: number, long: number, alpha: number, color: Color3)
	for i = 1, n do
		local a = i * 2.39996 + 0.5 * scene.t
		local dir = Vector3.new(cos(a), 0.25 + 0.7 * sin(i * 1.7), sin(a)).Unit
		scene.soft.beam("leak" .. i, core + dir, core + dir * long * (0.7 + 0.5 * hash(i, 3)), { tex = "Stream", w0 = 0.35, w1 = 2.2, clear = 1 - alpha * scene.fade * (0.75 + 0.25 * sin(9 * scene.t + i)), color = color, bright = 1.4, repeats = 20, offset = i * 0.3, soft1 = true })
	end
end
local function chip(scene: Kit.Scene, i: number, q: number, from: Vector3, power: number, size: number, element: string)
	local a = tau * hash(i, scene.seed) + i * 2.4
	local out = Vector3.new(cos(a), 0, sin(a))
	local y = power * (0.9 + 0.9 * hash(i, 2)) * q - 24 * q * q
	if q > 0 and q < 0.9 and from.Y + y > scene.ctx.origin.Y - 1 then
		local spin = Vector3.new(cos(9 * q + i), sin(7 * q + i), cos(5 * q + 2 * i))
		scene.solid("chip" .. i, "VfxShell", from + out * (0.8 + power * (0.7 + 0.6 * hash(i, 5)) * q) + UP * y, spin, UP, 6 * q, size, size, size, 0, SHELL[element] or SHELL.Fire)
	end
end

function HatchFx.crack(cf: CFrame, element: string, rarity: string, step: number, opts: Options)
	step = math.clamp(math.floor(step), 1, 3)
	local hue, colors = hueOf(rarity)
	local at = cf.Position
	run(at, element, opts, { "VfxShell" }, function(scene)
		local core = at + UP * 2
		local begun = false
		return function(t: number): boolean
			-- hai nhịp đầu sáng trắng ấm, càng về sau màu độ hiếm càng lộ
			local tint = Soft.HUE.Common[1]:Lerp(colors[2], step / 3)
			local power = min(1, t * 9) * (1 - smooth(t, 0.25, 0.85))
			leak(scene, core, 3 + 2 * step, 3 + 1.4 * step, 0.6 * power, tint)
			if not begun then
				begun = true
				scene.emit(hue .. "Mote", core, UP, 6 + 6 * step, 12, 90)
				scene.emit(hue .. "Halo", core, UP, 2, 0.5, 90, 0.7 + 0.25 * step)
				scene.emit("Dust", at + UP * 0.3, UP, 1 + step, 7, 80, 0.4)
			end
			for i = 1, step + 1 do
				chip(scene, i, t, core, 3.5 + 1.2 * step, 0.4, element)
			end
			scene.soft.light(core, (0.4 + 0.35 * step) * power, tint, 16)
			return t < 0.9
		end
	end)
end

function HatchFx.burst(cf: CFrame, element: string, rarity: string, opts: Options)
	local hue, colors = hueOf(rarity)
	local rank = RANK[hue]
	local at = cf.Position
	run(at, element, opts, { "VfxShell" }, function(scene)
		local core = at + UP * 2
		local BURST = HatchFx.BURST_AT
		local opened = false
		return function(t: number): boolean
			local dt = scene.dt
			local u = min(1, t / BURST)
			local fade = 1 - smooth(t, BURST, BURST + 0.7)
			leak(scene, core, 5 + rank, (4 + rank) * (0.5 + 0.7 * u), 0.7 * u * fade, colors[2])
			if t < BURST then -- ánh sáng lộ độ hiếm dồn vào trứng
				for _ = 1, 2 do
					local a = scene.rng:NextNumber() * tau
					local from = core + Vector3.new(cos(a), scene.rng:NextNumber() - 0.3, sin(a)) * 5
					scene.emit(hue .. "Mote", from, core - from, 60 * dt, 15, 4)
				end
				scene.emit(hue .. "Halo", core, UP, 26 * dt, 0.5, 90, 0.8 + 1.1 * u)
				scene.soft.light(core, 0.4 + 1.2 * u, colors[2], 20)
				return true
			end
			local q = t - BURST
			if not opened then
				opened = true
				scene.soft.emit(hue .. "GroundRing", at + UP * 0.3, UP, 1, 0.1, 0, 6 + rank, true)
				if scene.flash() then
					scene.soft.emit(hue .. "Flash", core, UP, 1, 0.1, 0, 0.9 + 0.15 * rank, true)
				end
				scene.emit(hue .. "Haze", core, UP, 8 + 2 * rank, 13 + rank, 85, 0.7)
				scene.emit(hue .. "Mote", core, UP, 24 + 12 * rank, 26, 85, 1.3)
				scene.body(core, UP, 6, 12, 80, 0.6) -- hơi thở đầu tiên của hệ
				scene.emit("Dust", at + UP * 0.4, UP, 6, 14, 85, 0.6)
			end
			for i = 1, ({ [0] = 4, 6, 9, 14 })[scene.detail] do
				chip(scene, i, q, core, 9, 0.7, element)
			end
			scene.flat("drum", "Drum", at + UP * 0.06, (4 + 0.7 * rank) * outCubic(min(1, q / 0.35)), 0.6 * q, 0.7 * (1 - smooth(q, 1, 1.9)), colors[2])
			if rank >= 3 then
				scene.pillar("sky", at, (8 + 5 * rank) * outCubic(span(q, 0, 0.3)), 1.6 * (1 - 0.6 * smooth(q, 0.2, 1.4)), 1 - smooth(q, 0.5, 1.6), colors)
			end
			local a = scene.rng:NextNumber() * tau
			scene.emit(hue .. "Mote", at + Vector3.new(cos(a), 0.2, sin(a)) * 3, UP, 16 * dt * (1 - smooth(q, 1, 1.8)), 5, 20)
			scene.soft.light(core, 1.7 * (1 - smooth(q, 0, 1.2)), colors[2], 26)
			return q < 2
		end
	end)
end

-- Cột sáng 7 giây cho cả vùng thấy. Kiểu hiếm thấp thì bỏ qua.
function HatchFx.pillar(position: Vector3, rarity: string, opts: Options)
	if rarity ~= "Legendary" and rarity ~= "Mythic" then
		return
	end
	local hue, colors = hueOf(rarity)
	run(position, "Fire", opts, {}, function(scene)
		local life = HatchFx.PILLAR_TIME
		return function(t: number): boolean
			-- tới lúc hiện thẻ (giây 2,4-3,2 sau cú bung) cột sáng nhạt đi để khỏi đè màu lên mặt rồng con
			local alpha = smooth(t, 0, 0.6) * (1 - smooth(t, life - 1.6, life)) * (1 - 0.55 * smooth(t, 2.4, 3.2))
			local shown = colors
			if hue == "Mythic" then -- Thần thoại trôi chậm qua bảy sắc, không chớp
				shown = { colors[1], Color3.fromHSV((t * 0.12) % 1, 0.45, 1), Color3.fromHSV((t * 0.12 + 0.3) % 1, 0.6, 1) }
			end
			scene.pillar("sky", position, 64 * outCubic(span(t, 0, 0.55)) + 2, 3, alpha, shown)
			scene.flat("drum", "Drum", position + UP * 0.08, 8, 0.35 * t, 0.6 * alpha, shown[2])
			for i = 1, 2 do
				local a = 2.4 * t + i * math.pi
				local h = (0.22 * t + i * 0.5) % 1
				scene.emit(hue .. "Halo", position + Vector3.new(cos(a) * 3.4, 40 * h, sin(a) * 3.4), UP, 30 * scene.dt * alpha, 6, 5, 0.35)
			end
			local a = scene.rng:NextNumber() * tau
			scene.emit(hue .. "Mote", position + Vector3.new(cos(a), 0, sin(a)) * 3.5 + UP * 26 * scene.rng:NextNumber(), UP, 40 * scene.dt * alpha, 7, 20, 1.5)
			return t < life
		end
	end)
end

-- Gọi trước khi mở cảnh ấp trứng để cú nứt đầu tiên không thiếu mảnh
function HatchFx.preload(_element: string)
	Common.need({ "VfxShell" })
	Soft.warm({ "CommonMote", "CommonHalo", "CommonHaze", "CommonFlash", "CommonGroundRing" })
end

return HatchFx
