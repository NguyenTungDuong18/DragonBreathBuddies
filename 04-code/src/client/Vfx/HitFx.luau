--!strict
--!optimize 2
-- HitFx: phản hồi đòn đánh, lên cấp, hồi máu. Tất cả bằng hạt và dải sáng mềm.
--   hit(element, position, normal, "Breath"|"Skill"|"Fusion", { quality, reduced, strong })   tia theo hệ, gọn trong 0,25 giây, không che quái
--   purify(position, height, { quality, reduced, toward })   bóng ác mộng bong khỏi quái, đom đóm bay cong về người hạ
--       toward: Vector3 hoặc hàm trả Vector3 (người hạ đang chạy thì đom đóm bay theo)
--   levelUp(getCFrame, element, opts)   cột sáng và vòng khí bùng quanh rồng, 1,4 giây      heal(getCFrame, opts)
local Workspace = game:GetService("Workspace")

local Common = require(script.Parent.Common)
local Kit = require(script.Parent.Skill.Kit)
local Soft = require(script.Parent.Soft)

local HitFx = {}

export type Opts = { quality: string, reduced: boolean, strong: boolean?, toward: any? }

local sin, cos, tau, min = math.sin, math.cos, math.pi * 2, math.min
local smooth, hash, outCubic = Kit.smooth, Kit.hash, Kit.outCubic
local up = Vector3.yAxis
local random = Random.new()

----------------------------------------------------------------- trúng đòn
-- size: cỡ chùm (nhỏ hơn thân quái), body: cụm lửa hoặc sương, bits: tàn bắn ra
local KIND: { [string]: { size: number, body: number, bits: number, flash: boolean } } = {
	Breath = { size = 0.5, body = 2, bits = 6, flash = false },
	Skill = { size = 0.8, body = 4, bits = 18, flash = true },
	Fusion = { size = 1.1, body = 6, bits = 26, flash = true },
}
local BODY = { Fire = "FireTrail", Ice = "IceBody", Storm = "StormBody", Wind = "WindBody" } :: { [string]: string }
local sprayers: { [string]: { soft: Soft.Soft, idle: number } } = {}

-- mỗi mức chất lượng một bộ vòi dùng chung cho mọi cú trúng; nghỉ 1,5 giây thì trả về kho
local function sprayer(quality: string, reduced: boolean): Soft.Soft
	local key = quality .. tostring(reduced)
	local known = sprayers[key]
	if known then
		known.idle = 0
		return known.soft
	end
	local level = Kit.LEVEL[quality] or Kit.LEVEL.Medium
	local made = { soft = Soft.open(level.fx * Kit.particles() * (if reduced then 0.5 else 1), reduced), idle = 0 }
	sprayers[key] = made
	Common.run(function(dt: number): boolean
		made.idle += dt
		made.soft.finish()
		return made.idle < 1.5
	end, function()
		sprayers[key] = nil
		made.soft.close()
	end)
	return made.soft
end

function HitFx.hit(element: string, position: Vector3, normal: Vector3, kind: string, opts: Opts)
	local k = KIND[kind] or KIND.Breath
	local el = if BODY[element] then element else "Fire"
	local soft = sprayer(opts.quality, opts.reduced == true)
	local size = k.size * (if opts.strong then 1.35 else 1)
	local out = if normal.Magnitude > 0.01 then normal.Unit else up
	-- nhích về phía ống kính cho khỏi chìm trong thân quái
	local camera = Workspace.CurrentCamera
	local eye = if camera then camera.CFrame.Position - position else out
	local at = position + (if eye.Magnitude > 3 then eye.Unit * 0.9 else out)
	local spray = out + up * 0.5
	soft.emit(el .. "Core", at, spray, 1, 2, 60, size * 1.5, true)
	soft.emit(BODY[el], at, spray, k.body, 11 * size + 4, 65, size)
	soft.emit(el .. "Bit", at, spray, k.bits, 30, 70, 0.8 + 0.7 * size)
	if el == "Storm" then
		soft.emit("StormArc", at, spray, 2, 1, 180, size, true)
	elseif el == "Wind" then
		soft.emit("WindGust", at, spray, 1, 3, 30, size * 1.1, true)
	elseif el == "Ice" then
		soft.emit("IceGlint", at, spray, k.bits * 0.5, 9, 90, 1)
	end
	if k.flash then -- đòn nặng: vòng khí xé ra và mảnh vỏ bay
		soft.emit(el .. "Shock", at, spray, 1, 0.1, 0, size * 2.6, true)
	end
	if k.flash and not opts.reduced and Common.allowFlash() then
		soft.emit(el .. "Flash", at, spray, 1, 0.1, 0, size * 0.8, true)
	end
end

----------------------------------------------------------------- thanh tẩy
local FLIES = { [0] = 3, 5, 8, 11 }

local FLY = Color3.fromHex("FFE9A0")
function HitFx.purify(position: Vector3, height: number, opts: Opts)
	local toward = opts.toward
	local home = toward ~= nil
	local last = position + up * (height + 6)
	local function target(): Vector3
		if type(toward) == "function" then
			local ok, found = pcall(toward)
			if ok and typeof(found) == "Vector3" then
				last = found
			end
		elseif toward then
			last = toward :: any
		end
		return last
	end
	target()
	local seed = random:NextNumber(0, 50)
	local ctx: Kit.Ctx = { origin = position, aim = position, element = "Fire", quality = opts.quality, reduced = opts.reduced == true, mine = true, side = true, seed = random:NextInteger(1, 90) }
	Kit.run(ctx, {
		meshes = {},
		start = function(scene: Kit.Scene)
			local count = FLIES[scene.detail]
			local away = Vector3.new(position.X - last.X, 0, position.Z - last.Z)
			away = if away.Magnitude > 0.5 then away.Unit else Vector3.zAxis
			local list: { { from: Vector3, mid: Vector3, side: Vector3, go: number, tail: Vector3, beat: number } } = {}
			for i = 1, count do
				local a = i * 2.39996 + seed
				local out = Vector3.new(cos(a), 0, sin(a))
				local from = position + out * 0.5 + up * ((hash(i, seed) - 0.5) * height * 0.8)
				local mid = from + out * (1 + 1.6 * hash(i, 3)) + away * 0.8 + up * (1 + height * 0.35 * hash(i, 5))
				list[i] = { from = from, mid = mid, side = out * (3 + 2 * hash(i, 7)) + up * 2.5, go = 0.42 + 0.26 * (i / count), tail = from, beat = -1 }
			end
			local released, landed = false, false
			return function(t: number): boolean
				local goal = target()
				if not released then -- bóng đen bong ra, bên trong là ánh sáng ấm
					released = true
					for k = -1, 1 do
						scene.emit("Night", position + up * (k * height * 0.3), up, 3, 7, 60, 0.36 * height ^ 0.7)
					end
					scene.emit("LegendaryHalo", position, up, 2, 0.5, 90, 0.35 * height ^ 0.7)
					scene.emit("LegendaryMote", position, up, 14, 11, 90)
				end
				for i, item in list do
					local v = (t - item.go) / 0.44
					local at: Vector3
					if v <= 0 then -- bung ra rồi lơ lửng
						at = item.from:Lerp(item.mid, outCubic(min(1, t / 0.4))) + up * (0.25 * sin(7 * t + i))
					elseif v >= 1 then
						continue
					elseif home then -- hút về theo đường cong, càng gần càng nhanh
						local k = v ^ 2.1
						at = item.mid * (1 - k) ^ 2 + (item.mid + item.side) * (2 * k * (1 - k)) + goal * (k * k)
					else -- không có người hạ: bốc lên rồi tắt
						at = item.mid + up * (5 * v)
					end
					-- đuôi sao băng là một dải sáng, đốm chỉ rắc thưa: hạ cả đàn cùng lúc vẫn nhẹ
					item.tail = item.tail:Lerp(at, 1 - math.exp(-9 * scene.dt))
					scene.soft.beam("fly" .. i, at, item.tail, { tex = "Stream", w0 = 0.9, w1 = 0.1, clear = 1 - 0.9 * scene.fade, color = FLY, bright = 1.6, repeats = 10, soft1 = true })
					local beat = math.floor(t * 12 + i / count)
					if beat ~= item.beat then
						item.beat = beat
						scene.soft.emit("Pure", at, up, 1, 0.5, 20, if i % 3 == 0 then 1.7 else 1.2, true)
					end
				end
				if home and not landed and t > 1.12 then
					landed = true
					scene.emit("LegendaryMote", goal, up, 12, 9, 90)
					scene.emit("LegendaryHalo", goal, up, 1, 0.5, 90, 0.7)
				end
				return t < 1.2
			end
		end,
	})
end

----------------------------------------------------------------- lên cấp, hồi máu
-- cỡ rồng suy từ độ cao miệng so với đất: Bé ~0,7, Thiếu niên ~1, Trưởng thành ~2
local function follow(getCFrame: () -> CFrame): (() -> (Vector3, number))?
	local ok, first = pcall(getCFrame)
	if not ok then
		return nil
	end
	local last = first.Position
	local back = Vector3.new(-first.LookVector.X, 0, -first.LookVector.Z)
	local rise = last.Y - Kit.ground(last, 8)
	local flying = rise > 14
	local size = if flying then 1.5 else math.clamp(rise / 5, 0.7, 2)
	return function(): (Vector3, number)
		local good, now = pcall(getCFrame)
		if good then
			last = now.Position
			back = Vector3.new(-now.LookVector.X, 0, -now.LookVector.Z)
		end
		local body = last + back * (2.6 * size) -- tâm thân nằm sau miệng
		return Vector3.new(body.X, if flying then last.Y - 6 else Kit.ground(last, 8), body.Z), size
	end
end

function HitFx.levelUp(getCFrame: () -> CFrame, element: string, opts: Opts)
	local base = follow(getCFrame)
	if not base then
		return
	end
	local el = if BODY[element] then element else "Fire"
	local colors = Soft.HUE[el]
	local origin = base()
	Kit.run({ origin = origin, aim = origin, element = el, quality = opts.quality, reduced = opts.reduced == true, mine = true, side = true, seed = random:NextInteger(1, 90) }, {
		meshes = {},
		start = function(scene: Kit.Scene)
			local burst = false
			return function(t: number): boolean
				local dt = scene.dt
				local g, k = base()
				local R, H = 5.6 * k, 24 * k
				local fade = 1 - smooth(t, 0.75, 1.3)
				-- hoa văn trống trải ra dưới chân
				scene.flat("drum", "Drum", g + up * 0.06, R * 1.15 * outCubic(min(1, t / 0.4)), 0.9 * t, 0.5 * smooth(t, 0, 0.08) * fade, colors[2])
				-- 0,00-0,22: khí hút vào; 0,22: bùng; sau đó cột sáng dâng và tan
				if t < 0.22 then
					for _ = 1, 3 do
						local a = scene.rng:NextNumber() * tau
						local rim = Vector3.new(cos(a), 0.15 + 0.5 * scene.rng:NextNumber(), sin(a))
						scene.emit(el .. "Mote", g + rim * R * 1.4, up * k * 2 - rim * R, 130 * dt, R * 5, 6, 1.7)
					end
					scene.glow(g + up * 3 * k, t * 6, 34)
					return true
				end
				local s = t - 0.22
				if not burst then
					burst = true
					scene.soft.emit(el .. "GroundRing", g + up * 0.25, up, 1, 0.1, 0, R * 1.3, true) -- không lóe: camera của rồng Bé đứng sát
					for i = 1, 14 do -- vòng khí tỏa sát đất
						local a = i / 14 * tau
						local out = Vector3.new(cos(a), 0.12, sin(a))
						scene.emit(el .. "Haze", g + out * R * 0.4 + up * 0.7, out, 2, 26 * k, 10, 0.75 * k)
					end
					scene.emit(el .. "Mote", g + up * 2 * k, up, 50, 46 * k, 40, 2)
				end
				scene.pillar("pillar", g, H * (0.35 + 0.65 * outCubic(min(1, s / 0.28))), R * (1 - 0.55 * smooth(s, 0.3, 1)), 0.6 * smooth(s, 0, 0.05) * fade, colors)
				-- ba vệt sáng xoắn quanh thân dâng lên
				if s < 0.75 then
					for i = 1, 3 do
						local h, a = s / 0.75, 11 * t + i * tau / 3
						local at = g + Vector3.new(cos(a) * R, H * 0.8 * h, sin(a) * R) * (1 - 0.35 * h)
						at = Vector3.new(at.X, g.Y + H * 0.8 * h + 0.4, at.Z)
						local along = Vector3.new(-sin(a), 0.4, cos(a))
						scene.emit(el .. "Halo", at, along, 60 * dt, 6, 5, 0.6 * k)
						scene.emit(el .. "Mote", at, along, 70 * dt, 5, 30, 1.2)
					end
				end
				local a = scene.rng:NextNumber() * tau
				scene.emit(el .. "Mote", g + Vector3.new(cos(a), 0.05, sin(a)) * R * 0.9, up, 90 * dt * fade, 20 * k, 6, 1.3)
				scene.emit(el .. "Haze", g + Vector3.new(cos(a), 0.1, sin(a)) * R * 0.8, up, 16 * dt * fade, 9, 20, 0.6 * k)
				scene.glow(g + up * 4 * k, 1.5 * fade * (1 - 0.5 * smooth(s, 0, 0.5)), 46)
				return t < 1.4
			end
		end,
	})
end

function HitFx.heal(getCFrame: () -> CFrame, opts: Opts)
	local base = follow(getCFrame)
	if not base then
		return
	end
	local origin = base()
	Kit.run({ origin = origin, aim = origin, element = "Wind", quality = opts.quality, reduced = opts.reduced == true, mine = true, side = true, seed = random:NextInteger(1, 90) }, {
		meshes = {},
		start = function(scene: Kit.Scene)
			scene.soft.emit("WindMote", origin + up, up, 5, 14, 50, 2, true) -- mức nào cũng thấy được hồi máu
			return function(t: number): boolean
				local dt = scene.dt
				local g, k = base()
				local fade = smooth(t, 0, 0.08) * (1 - smooth(t, 0.5, 0.9))
				scene.flat("drum", "Drum", g + up * 0.06, 4.5 * k, t, 0.4 * fade)
				for _ = 1, 2 do
					local a = scene.rng:NextNumber() * tau
					local out = Vector3.new(cos(a), 0, sin(a)) * 3 * k
					scene.emit("WindMote", g + out + up * 0.4, up, 60 * dt * fade, 12 * k, 8, 1.8)
					scene.emit("WindHaze", g + out, up, 14 * dt * fade, 7, 15, 0.5 * k)
				end
				scene.glow(g + up * 3 * k, 0.7 * fade)
				return t < 0.9
			end
		end,
	})
end

return HitFx
