--!strict
--!native
--!optimize 2
-- FusionScene: màn Hợp Hơi 3,2 giây (tài liệu V2 mục 4) rồi tung chiêu của cặp.
--   FusionScene.play(ctx) -> { castAt, Stop }   castAt: giờ server lúc chiêu nổ (= ctx.at + 1,6)
--   0,0 gồng, trống sáng dưới chân   0,2-0,9 rồng phụ hiện từ đuôi lên đầu   0,9-1,5 hai luồng khí bện quanh nhau bay lên
--   1,5 tan vào ngực, lặng           1,6 chiêu nổ                             3,0-3,2 khí tàn cuốn về đuôi
--   ctx.getMain: CFrame miệng (hoặc thân) rồng chính. ctx.getPartner: vị trí rồng của người Song Hợp (không có thì tự tìm).
--   FusionScene.preload(player, element, quality): dựng sẵn rồng phụ để lần tung đầu không phải chờ.
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")

local AuraChoreo = require(script.Parent.AuraChoreo)
local Common = require(script.Parent.Common)
local FireTornado = require(script.Parent.FireTornado)
local Fusion = require(script.Parent.Skill.Fusion)
local Kit = require(script.Parent.Skill.Kit)

local FusionScene = {}

export type Ctx = {
	pair: string, mainKey: string, getMain: () -> CFrame, main: string, companion: string,
	aim: Vector3, at: number, duet: boolean, quality: string, reduced: boolean,
	getPartner: (() -> Vector3)?, getTargets: (() -> { Vector3 })?,
}
export type Handle = { castAt: number, Stop: (self: Handle) -> () }

local PTS = AuraChoreo.points
local PX, PY, PZ, NX, NY, NZ = PTS[1], PTS[2], PTS[3], PTS[4], PTS[5], PTS[6]
local smooth, span = Kit.smooth, Kit.span
local sin, cos, pi, tau, clamp = math.sin, math.cos, math.pi, math.pi * 2, math.clamp
local min, max = math.min :: (...number) -> number, math.max :: (...number) -> number
local UP = Vector3.yAxis
local CAST, TOTAL = 1.6, 3.2
local SHOW, BODY, TWIST, MERGE = 0.2, 0.55, 0.9, 1.5
local SIGIL: { [string]: string } = { Fire = "VfxAuSigilFire", Wind = "VfxAuSigilWind", Ice = "VfxAuSigilIce", Storm = "VfxAuDrums" }
local LOOKS = { "Baby", "Youth", "Adult" }
local ORBIT: { [string]: number } = { Baby = 4, Youth = 6, Adult = 10 } -- bán kính vòng bay theo cỡ rồng

----------------------------------------------------------------- rồng phụ: dựng thật qua DragonFactory, giữ lại con gần nhất
type Cached = { key: string, dragon: any, look: string }
local factory: any = nil
local cached: Cached? = nil
local function getFactory(): any
	if factory == nil then
		local ok, loaded = pcall(function()
			return (require :: any)(script.Parent.Parent:FindFirstChild("DragonFactory"))
		end)
		factory = if ok and loaded then loaded else false
	end
	return factory
end
local function forget(entry: Cached)
	pcall(entry.dragon.Destroy, entry.dragon)
end
-- trả con rồng về kho (chỉ giữ một con, con cũ bị hủy)
local function keep(entry: Cached)
	local model = getFactory().modelOf(entry.dragon)
	local old = cached
	if not model or (old and old.key == entry.key) then
		forget(entry)
		return
	end
	if old then
		forget(old)
	end
	model.Parent = nil
	cached = entry
end
-- có yield. nil nếu chưa có DragonFactory hoặc dựng lỗi: màn vẫn chạy bằng hai luồng khí
local function takeDragon(player: Player?, element: string, quality: string): Cached?
	local maker = getFactory()
	if not maker or not maker.isReady() then
		return nil
	end
	local stage = player and player:GetAttribute("CompanionStage")
	local look = if type(stage) == "number" then LOOKS[stage] or "Youth" else "Youth"
	local species = player and player:GetAttribute("CompanionSpecies")
	local key = `{element}/{look}/{tostring(species)}/{quality}`
	local ready = cached
	if ready and ready.key == key then
		cached = nil
		return ready
	end
	local ok, dragon = pcall(maker.new, element, look, Common.getFolder(), quality, species)
	if not ok or not dragon then
		return nil
	end
	return { key = key, dragon = dragon, look = look }
end

function FusionScene.preload(player: Player, element: string, quality: string)
	task.spawn(function()
		local made = takeDragon(player, element, quality)
		if made then
			keep(made)
		end
	end)
end

----------------------------------------------------------------- ai đang hợp hơi: để nối dải sáng Song Hợp
local playing: { [string]: { at: number, getMain: () -> CFrame } } = {}

local function trace(scene: Kit.Scene, slot: string, mesh: string, tr: number, tint: { number }?, point: (number) -> (Vector3, Vector3))
	for j = 1, 14 do
		local q, n = point((j - 1) / 13)
		PX[j], PY[j], PZ[j] = q.X, q.Y, q.Z
		NX[j], NY[j], NZ[j] = n.X, n.Y, n.Z
	end
	scene.strand(slot, mesh, 14, tr, tint)
end

function FusionScene.play(ctx: Ctx): Handle
	local late = clamp(Workspace:GetServerTimeNow() - ctx.at, 0, TOTAL)
	local main = if SIGIL[ctx.main] then ctx.main else "Fire"
	local companion = if SIGIL[ctx.companion] then ctx.companion else main
	local userId = tonumber(string.match(ctx.mainKey, "%d+$") or "")
	local player = if userId then Players:GetPlayerByUserId(userId) else nil
	local mine = player ~= nil and player == Players.LocalPlayer
	local size = if ctx.duet then 1.4 else 1
	local last = CFrame.new(ctx.aim)
	local function mainAt(): CFrame
		local ok, cf = pcall(ctx.getMain)
		if ok and cf then
			last = cf
		end
		return last
	end
	local function look(): Vector3
		local v = mainAt().LookVector
		local flat = Vector3.new(v.X, 0, v.Z)
		return if flat.Magnitude > 0.05 then flat.Unit else -Vector3.zAxis
	end
	mainAt()
	local mark = { at = ctx.at, getMain = ctx.getMain }
	playing[ctx.mainKey] = mark

	-- người Song Hợp: nơi gọi chỉ rõ, hoặc màn hợp gần nhất của người khác
	local function partner(): Vector3?
		if ctx.getPartner then
			local ok, p = pcall(ctx.getPartner)
			return if ok then p else nil
		end
		for key, other in playing do
			if key ~= ctx.mainKey and math.abs(other.at - ctx.at) <= 4 then
				local ok, cf = pcall(other.getMain)
				if ok and cf then
					return cf.Position
				end
			end
		end
		return nil
	end

	local stopped, cast, kicked, gone = false, false, false, false
	local castHandle: Kit.Handle? = nil
	local aimY = Kit.ground(ctx.aim, 0)
	local ground = Vector3.new(ctx.aim.X, if math.abs(aimY - ctx.aim.Y) < 6 then aimY else ctx.aim.Y, ctx.aim.Z)
	local function kitCtx(element: string): Kit.Ctx
		return {
			origin = last.Position, aim = ctx.aim, element = element, quality = ctx.quality, reduced = ctx.reduced == true, mine = mine,
			getMouth = mainAt, getTargets = ctx.getTargets, seed = math.floor(ctx.at * 10) % 90,
		}
	end
	local tornado = ctx.pair == "FireTornado"
	local pair = Fusion[ctx.pair] or Fusion.Resonance
	if not tornado then
		Common.need(pair.meshes)
	end

	local dragon: Cached? = nil
	if late < TWIST then
		task.spawn(function()
			local made = takeDragon(player, companion, ctx.quality)
			if made and gone then
				keep(made)
			else
				dragon = made
			end
		end)
	end
	local bodyFrom = -1 -- lúc thân rồng phụ thật sự bắt đầu hiện (có thể trễ vì đang dựng)
	local function drop()
		gone = true
		local d = dragon
		if d then
			dragon = nil
			keep(d)
		end
	end

	local veilA, veilB = AuraChoreo.VEIL[main], AuraChoreo.VEIL[companion]
	local tintB = Kit.TINT[companion]
	Kit.run(kitCtx(main), {
		meshes = { veilA, veilB, SIGIL[companion], "VfxDrumCore", "VfxDrumDots" },
		start = function(scene: Kit.Scene)
			local floorY = Kit.ground(last.Position, 6)
			local burst = false
			return function(raw: number): boolean
				local t = raw + late
				local here = mainAt()
				local face = look()
				local right = face:Cross(UP)
				local chest = here.Position - face * 1.5 - UP * 0.6
				local base = Vector3.new(chest.X, floorY, chest.Z)
				local d = dragon
				local orbit = ORBIT[if d then d.look else "Youth"]

				-- 1. gồng: mặt trống sáng dưới chân, tắt khi chiêu nổ
				local drum = smooth(t, 0, 0.12) * (1 - smooth(t, CAST, CAST + 0.3))
				if drum > 0.02 then
					scene.put("dc", "VfxDrumCore", 0, base.X, base.Y, base.Z, 0, 0, 1.5 * t + 3 * t * t, 1.1, 1.1, 1.1, 1 - drum, 1, 1, 1)
					scene.put("dd", "VfxDrumDots", 0, base.X, base.Y + 0.03, base.Z, 0, 0, -t - 2 * t * t, 1.1, 1.1, 1.1, 1 - drum * smooth(t, 0.1, 0.3), 1, 1, 1)
				end
				if t < TWIST then
					local a = scene.rng:NextNumber() * tau
					local rim = Vector3.new(cos(a), 0, sin(a))
					scene.spark(base + rim * 6 + UP * 0.3, UP - rim * 0.6, 1.4, 18, 8)
				end

				-- đường xoắn chung: k = 0 lúc bắt đầu bện, 1 lúc chạm ngực; side 1 = rồng phụ, -1 = khí rồng chính
				local function helix(k: number, side: number): (Vector3, Vector3)
					local a = side * pi / 2 + 2.6 * pi * k * k
					local radial = right * sin(a) + face * cos(a)
					return chest + radial * ((orbit + 1.5) * (1 - smooth(k, 0.55, 1))) + UP * (7 * sin(pi * min(1, k))), radial
				end

				-- 2. rồng phụ: luồng khí vẽ thân từ đuôi lên đầu, vảy lấp theo sau
				if d and t < MERGE then
					local dr = d.dragon
					if bodyFrom < 0 then
						bodyFrom = max(t, BODY)
						local model = factory.modelOf(dr)
						if model then
							model.Parent = Common.getFolder()
						end
						factory.try(dr, "SetRidden", true) -- bám sát đường bay, không trễ
					end
					local k = span(t, TWIST, MERGE)
					local at = helix(k, 1)
					local dir = helix(min(1, k + 0.04), 1) - at
					dir = if k > 0.01 and dir.Magnitude > 0.05 then dir.Unit else face
					dr:SetState(if k > 0.01 then "FlyFast" else "Hover")
					factory.try(dr, "SetFlight", if k > 0.01 then dir * 60 else Vector3.zero, if k > 0.01 then 0.6 else 0)
					dr:SetTarget(CFrame.lookAlong(at + UP * (0.4 * sin(5 * t)), face:Lerp(dir, smooth(k, 0, 0.2)), UP))
					pcall(dr.Update, dr, scene.dt)
					local shown = smooth(t, bodyFrom, bodyFrom + 0.3) * (1 - smooth(t, MERGE - 0.1, MERGE))
					factory.setFade(dr, 1 - shown, shown > 0.99)
				elseif t >= MERGE and not gone then
					drop()
					d = nil
				end
				if t > SHOW and t < TWIST + 0.15 then
					local grow = smooth(t, SHOW, BODY + 0.15)
					local tr = 1 - smooth(t, SHOW, SHOW + 0.1) * (1 - smooth(t, TWIST - 0.1, TWIST + 0.15))
					local function spine(along: number): (CFrame?, number)
						if d then
							local ok, cf, r = pcall(d.dragon.GetSpine, d.dragon, along)
							if ok then
								return cf, r or 0.5
							end
						end
						return nil, 0.5
					end
					for s = -1, 1, 2 do
						trace(scene, "edge" .. s, veilB, tr, tintB, function(u: number)
							local along = 1 - (1 - u) * grow -- 1 = chóp đuôi, đầu dải chạy dần về phía đầu rồng
							local cf, r = spine(along)
							if cf then
								return cf.Position + cf.RightVector * (s * (r + 0.25)) + cf.UpVector * 0.2, cf.UpVector
							end
							return helix(0, 1) + right * (s * 0.8) - face * ((along - 0.4) * 12) + UP * (0.8 * sin(along * 6 + 4 * t)), UP
						end)
					end
					local ring = spine(1 - grow)
					if ring and grow < 1 then -- vầng sáng quét dọc thân
						scene.disc("sweep", SIGIL[companion], ring.Position, ring.RightVector, ring.UpVector, 2.6, 5 * t, 0.2 + tr * 0.8, tintB)
					end
				end

				-- 3. hai luồng khí hai màu bện quanh nhau bay lên rồi dồn vào ngực
				if t > TWIST - 0.15 and t < CAST then
					local head = span(t, TWIST - 0.1, MERGE)
					local tail = smooth(t, TWIST + 0.2, CAST)
					for s = -1, 1, 2 do
						trace(scene, "braid" .. s, if s == 1 then veilB else veilA, 1 - 0.9 * smooth(t, TWIST - 0.15, TWIST), if s == 1 then tintB else nil, function(u: number)
							return helix(head + (tail - head) * u, s)
						end)
					end
				end

				-- 4. nhập vào ngực: một chùm sáng, rồi lặng tới lúc nổ
				if t >= MERGE and not burst then
					burst = true
					scene.spark(chest, UP, 26, 20, 90)
				end
				-- 5. hai màu quấn thân lúc phun, cuối cùng cuốn về đuôi
				if t >= CAST then
					local away = smooth(t, 2.9, TOTAL)
					local tr = 1 - 0.75 * smooth(t, CAST, CAST + 0.12) * (1 - away)
					for s = -1, 1, 2 do
						trace(scene, "wrap" .. s, if s == 1 then veilB else veilA, tr, if s == 1 then tintB else nil, function(u: number)
							local a = s * pi / 2 + 9 * t - u * 5
							local radial = right * cos(a) + UP * sin(a)
							return chest - face * (u * 9 + away * 6 - 1) + radial * 2.4, radial
						end)
					end
				end
				-- Song Hợp: dải sáng nối hai rồng
				local other = if ctx.duet and t > 0.3 then partner() else nil
				if other then
					local gap = other - chest
					if gap.Magnitude > 2 and gap.Magnitude < 120 then
						local n = gap:Cross(UP)
						n = if n.Magnitude > 0.1 then n.Unit else right
						local tr = 1 - 0.8 * smooth(t, 0.3, 0.6) * (1 - smooth(t, 2.7, TOTAL))
						for s = -1, 1, 2 do
							trace(scene, "link" .. s, if s == 1 then veilB else veilA, tr, if s == 1 then tintB else nil, function(u: number)
								local bow = sin(pi * u)
								return chest + gap * u + UP * (bow * (3 + s * 1.2 * sin(9 * t - u * 9))) + n * (s * bow * 1.4 * cos(9 * t - u * 9)), n
							end)
						end
					end
				end
				scene.glow(chest, if t < MERGE then t / MERGE else 1 - span(t, MERGE, TOTAL))

				-- tung chiêu (Lốc Lửa tự có 0,3 giây báo trước nên gọi sớm hơn)
				if not cast and not stopped and t >= CAST - (if tornado then 0.3 else 0) then
					cast = true
					if tornado then
						FireTornado.play(ground, { quality = ctx.quality, reduced = ctx.reduced == true, from = { here.Position, chest + right * orbit }, scale = size })
					else
						castHandle = Kit.run(kitCtx(if pair == Fusion.Resonance then main else companion), {
							meshes = pair.meshes,
							start = function(inner: Kit.Scene)
								return pair.start(inner, { ground = ground, size = size, look = look })
							end,
						})
					end
				end
				if not kicked and t >= CAST then
					kicked = true
					if mine and not stopped then
						Common.kick(chest, 0.6, 0.26, ctx.reduced == true)
					end
				end
				if stopped then
					scene.stopping = true
				end
				return t < TOTAL
			end
		end,
	}, function()
		drop()
		if playing[ctx.mainKey] == mark then
			playing[ctx.mainKey] = nil
		end
	end)

	local handle = { castAt = ctx.at + CAST }
	function handle.Stop(_self: Handle)
		stopped = true
		if castHandle then
			castHandle:Stop()
		end
	end
	return handle :: Handle
end

return FusionScene
