--!strict
--!native
--!optimize 2
-- FusionScene: màn Hợp Hơi 3,2 giây (tài liệu V2 mục 4) rồi tung chiêu của cặp.
--   FusionScene.play(ctx) -> { castAt, Stop }   castAt: giờ server lúc chiêu nổ (= ctx.at + 1,6)
--   0,0 gồng, trống sáng dưới chân   0,2-0,9 rồng phụ hiện dần từ sương   0,9-1,5 hai con xoắn quanh nhau bay lên, khí hai màu bện theo
--   1,5 tan vào ngực, lặng           1,6 chiêu nổ                             3,0-3,2 khí tàn cuốn về đuôi
--   Đang cưỡi (ca chính): rồng thật chở người thật bốc lên, lượn, giật lùi rồi hạ về chỗ cũ qua ctx.moveMain(offset) thuần hình; rồng phụ xoắn quanh.
--   Đứng đất (rồng Bé): rồng chính trong màn là một bản diễn dựng qua DragonFactory, thay chỗ rồng thật từ giây 0,8 tới 2,9 (ctx.getPose, ctx.hideMain).
--   Thiếu các hàm đó hoặc chưa dựng kịp thì rồng chính đứng yên, chỉ rồng phụ và khí xoắn quanh.
--   ctx.getMain: CFrame miệng (hoặc thân) rồng chính. ctx.getPartner: vị trí rồng của người Song Hợp (không có thì tự tìm).
--   FusionScene.preload(player, element, quality): dựng sẵn hai con để lần tung đầu không phải chờ.
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")

local Common = require(script.Parent.Common)
local FireTornado = require(script.Parent.FireTornado)
local Fusion = require(script.Parent.Skill.Fusion)
local Kit = require(script.Parent.Skill.Kit)
local Soft = require(script.Parent.Soft)

local FusionScene = {}

export type Ctx = {
	pair: string, mainKey: string, getMain: () -> CFrame, main: string, companion: string,
	aim: Vector3, at: number, duet: boolean, quality: string, reduced: boolean,
	getPartner: (() -> Vector3)?, getTargets: (() -> { Vector3 })?,
	getPose: (() -> CFrame?)?, -- bàn chân rồng thật (đang cưỡi thì chưa cộng offset), nil khi tiến hóa
	hideMain: ((hidden: boolean) -> ())?,
	moveMain: ((offset: CFrame?) -> ())?, -- đang cưỡi: dời hình rồng và người so với chỗ thật; nil = trả về
}
export type Handle = { castAt: number, Stop: (self: Handle) -> () }

local smooth, span = Kit.smooth, Kit.span
local sin, cos, pi, tau, clamp = math.sin, math.cos, math.pi, math.pi * 2, math.clamp
local max = math.max :: (...number) -> number
local UP = Vector3.yAxis
local CAST, TOTAL = 1.6, 3.2
local SHOW, BODY, TWIST, MERGE = 0.2, 0.55, 0.9, 1.5
local ENTER, DESCEND, LAND = 0.8, 2.1, 2.9 -- bản diễn vào thay rồng thật, hạ xuống, trả chỗ
local LOOKS = { "Baby", "Youth", "Adult" }
-- theo cỡ rồng: bán kính vòng xoắn, độ cao bay lên, tâm thân cách đất
local ORBIT: { [string]: number } = { Baby = 2.6, Youth = 4.6, Adult = 7.5 }
local PUSH: { [string]: number } = { Baby = 0.5, Youth = 0.7, Adult = 1.6 } -- vòng xoắn lướt ra xa ống kính bấy nhiêu lần bán kính
local LIFT: { [string]: number } = { Baby = 4.5, Youth = 6.5, Adult = 9 }
local CENTER: { [string]: number } = { Baby = 1.2, Youth = 2.8, Adult = 5.5 }

----------------------------------------------------------------- hai con rồng diễn: dựng thật qua DragonFactory, giữ lại hai con gần nhất
type Actor = { key: string, dragon: any, look: string, species: string? }
type Role = "Main" | "Companion"
local factory: any = nil
local kept: { Actor } = {}
local function getFactory(): any
	if factory == nil then
		local ok, loaded = pcall(function()
			return (require :: any)(script.Parent.Parent:FindFirstChild("DragonFactory"))
		end)
		factory = if ok and loaded then loaded else false
	end
	return factory
end
local function forget(entry: Actor)
	pcall(entry.dragon.Destroy, entry.dragon)
end
-- trả con rồng về kho (giữ hai con, con cũ nhất bị hủy)
local function keep(entry: Actor)
	local model = getFactory().modelOf(entry.dragon)
	if not model then
		forget(entry)
		return
	end
	model.Parent = nil
	table.insert(kept, entry)
	if #kept > 2 then
		forget(table.remove(kept, 1) :: Actor)
	end
end
local function lookOf(player: Player?, role: Role): string
	local stage = player and player:GetAttribute(if role == "Main" then "Stage" else "CompanionStage")
	if role == "Companion" then
		return if type(stage) == "number" then LOOKS[stage] or "Youth" else "Youth"
	elseif player and player:GetAttribute("BorrowedDragon") ~= nil then
		return "Adult"
	end
	return if stage == "Adult" or stage == "Baby" then stage :: string else "Youth"
end
-- có yield. nil nếu chưa có DragonFactory hoặc dựng lỗi: màn vẫn chạy bằng hai luồng khí
local function takeDragon(player: Player?, element: string, quality: string, role: Role): Actor?
	local maker = getFactory()
	if not maker or not maker.isReady() then
		return nil
	end
	local look = lookOf(player, role)
	local species = player and player:GetAttribute(if role == "Main" then "Species" else "CompanionSpecies")
	if role == "Main" and player and player:GetAttribute("BorrowedDragon") ~= nil then
		species = element .. "Common"
	end
	local key = `{element}/{look}/{tostring(species)}/{quality}`
	for i, entry in kept do
		if entry.key == key then
			table.remove(kept, i)
			return entry
		end
	end
	local ok, dragon = pcall(maker.new, element, look, Common.getFolder(), quality, species)
	if not ok or not dragon then
		return nil
	end
	local model = maker.modelOf(dragon)
	if model then
		model.Parent = nil -- chưa tới lượt diễn thì không hiện
	end
	return { key = key, dragon = dragon, look = look, species = if type(species) == "string" then species else nil }
end

function FusionScene.preload(player: Player, element: string, quality: string)
	task.spawn(function()
		local own = player:GetAttribute("Element")
		local main = if type(own) == "string" and quality ~= "Potato" then takeDragon(player, own, quality, "Main") else nil
		local companion = takeDragon(player, element, quality, "Companion")
		if main then
			keep(main)
		end
		if companion then
			keep(companion)
		end
	end)
end

----------------------------------------------------------------- ai đang hợp hơi: để nối dải sáng Song Hợp
local playing: { [string]: { at: number, getMain: () -> CFrame } } = {}

-- khí của một hệ chảy dọc một đường (u 0..1): dải sáng liền làm thân, vài cụm khí mềm phủ ngoài
local function trace(scene: Kit.Scene, slot: string, element: string, alpha: number, size: number, point: (number) -> Vector3)
	if alpha <= 0.02 then
		return
	end
	local rate = scene.dt * alpha
	local parts = if scene.detail >= 2 then 4 else 2
	for i = 1, parts do
		local u0, u1 = (i - 1) / parts, i / parts
		local a, b = point(u0), point(u1)
		local wide = size * 4.4
		scene.soft.beam(slot .. i, a, b, { tex = "Stream", w0 = wide * (1 - 0.8 * u0), w1 = wide * (1 - 0.8 * u1), clear = 1 - 0.85 * alpha * scene.fade, color = Kit.PALETTE[element][2], glow = 0.6, bright = 1.3, repeats = 14, offset = -scene.t * 3,
			bow0 = (point(u0 + 0.02) - a) * 50 / parts / 3, bow1 = (b - point(u1 - 0.02)) * 50 / parts / 3, soft0 = i == 1, soft1 = i == parts, z = 0.5 })
	end
	for _ = 1, if scene.detail >= 2 then 2 else 1 do
		local u = scene.rng:NextNumber()
		local at = point(u)
		local along = point(math.max(0, u - 0.04)) - at -- đầu dải (u = 0) dẫn đường
		scene.emit(element .. "Body", at, along, 70 * rate, 9, 18, size * 0.9)
		scene.emit(element .. "Mote", at, along, 14 * rate, 8, 40, 1.8)
	end
	scene.emit(element .. "Halo", point(0), Vector3.yAxis, 40 * rate, 1, 90, size * 0.9)
	scene.emit(element .. "Bit", point(scene.rng:NextNumber()), Vector3.yAxis, 24 * rate, 9, 60)
end

function FusionScene.play(ctx: Ctx): Handle
	local late = clamp(Workspace:GetServerTimeNow() - ctx.at, 0, TOTAL)
	local main = if Kit.PALETTE[ctx.main] then ctx.main else "Fire"
	local companion = if Kit.PALETTE[ctx.companion] then ctx.companion else main
	local userId = tonumber(string.match(ctx.mainKey, "%d+$") or "")
	local player = if userId then Players:GetPlayerByUserId(userId) else nil
	local mine = player ~= nil and player == Players.LocalPlayer
	local size = if ctx.duet then 1.4 else 1
	local last = CFrame.new(ctx.aim)
	local double: Actor? = nil -- bản diễn của rồng chính
	local acting = false -- bản diễn đang thay chỗ rồng thật
	local function mainAt(): CFrame
		local actor = double
		local ok, cf
		if acting and actor then
			ok, cf = pcall(actor.dragon.GetMouth, actor.dragon)
		else
			ok, cf = pcall(ctx.getMain)
		end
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
	local function mounted(): boolean
		return player ~= nil and player:GetAttribute("Mounted") == true
	end
	-- chỗ rồng thật đứng; nil khi không diễn được
	local function poseAt(): CFrame?
		if not ctx.getPose or (if mounted() then not ctx.moveMain else not ctx.hideMain) then
			return nil
		end
		local ok, cf = pcall(ctx.getPose)
		return if ok then cf else nil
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

	local dragon: Actor? = nil
	local dress: any = nil
	local glow: Highlight? = nil
	local function summon(element: string, role: Role, set: (Actor?) -> ())
		task.spawn(function()
			local made = takeDragon(player, element, ctx.quality, role)
			if made and gone then
				keep(made)
			else
				set(made)
			end
		end)
	end
	if late < TWIST then
		summon(companion, "Companion", function(made)
			dragon = made
		end)
		if late < ENTER and ctx.quality ~= "Potato" and not mounted() and poseAt() then
			summon(main, "Main", function(made)
				double = made
			end)
		end
	end
	local bodyFrom = -1 -- lúc thân rồng phụ thật sự bắt đầu hiện (có thể trễ vì đang dựng)
	local function dropCompanion()
		local d = dragon
		if d then
			dragon = nil
			keep(d)
		end
	end
	local function dropDouble()
		if acting then
			acting = false
			pcall(ctx.hideMain :: (boolean) -> (), false)
		end
		if dress then
			pcall(dress.Destroy, dress)
			dress = nil
		end
		if glow then
			glow:Destroy()
			glow = nil
		end
		local d = double
		if d then
			double = nil
			factory.try(d.dragon, "SetBreathing", false)
			factory.try(d.dragon, "SetAim", nil)
			keep(d)
		end
	end
	local moved = false -- rồng thật đang bị dời hình
	local function settleMain()
		if moved then
			moved = false
			pcall(ctx.moveMain :: (CFrame?) -> (), nil)
		end
	end
	local function drop()
		gone = true
		settleMain()
		dropDouble()
		dropCompanion()
	end

	local hueA, hueB = Soft.HUE[main], Soft.HUE[companion]
	Kit.run(kitCtx(main), {
		meshes = {},
		start = function(scene: Kit.Scene)
			local floorY = Kit.ground(last.Position, 6)
			local burst = false
			local mainLook = lookOf(player, "Main")
			local big = if ORBIT[lookOf(player, "Companion")] > ORBIT[mainLook] then lookOf(player, "Companion") else mainLook
			local R, lift, push = ORBIT[big], LIFT[big], PUSH[big] * ORBIT[big]
			local ahead = look() -- hướng nhìn lúc bắt đầu bện: mốc của vòng xoắn
			local toward = ahead:Cross(UP) -- từ rồng chính sang rồng phụ
			local chosen = false
			local home = last.Position -- tâm thân rồng chính lúc đứng trên đất
			local before: Vector3? = nil
			local turnSign = 1
			local ride = Vector3.zero -- phần dời hiện tại của rồng thật khi đang cưỡi
			-- vòng xoắn hướng về nơi ngắm, nằm ở phía gần giữa màn hình để camera thường thấy cả hai con
			local function chooseSide()
				chosen = true
				local toAim = Vector3.new(ctx.aim.X - home.X, 0, ctx.aim.Z - home.Z)
				ahead = if toAim.Magnitude > 1 then toAim.Unit else look()
				toward = ahead:Cross(UP)
				local camera = Workspace.CurrentCamera
				if camera and (home - camera.CFrame.Position):Dot(camera.CFrame.RightVector) * toward:Dot(camera.CFrame.RightVector) > 0 then
					toward = -toward
				end
				turnSign = if toward:Dot(ahead:Cross(UP)) > 0 then 1 else -1
			end
			-- Vòng xoắn chung, k = 0 lúc bắt đầu bện, 1 lúc chạm ngực; side 1 = rồng phụ, -1 = rồng chính.
			-- Có bản diễn: hai con ở hai đầu đường kính nên thân luôn song song, không chạm nhau tới lúc rồng phụ tan.
			-- Không có: rồng phụ và khí xoắn quanh rồng chính đứng yên.
			local function helix(k: number, side: number): (Vector3, Vector3)
				local a = tau * k ^ 1.2
				local radial = (toward * cos(a) - ahead * sin(a)) * side
				local open = R * (1 - smooth(k, 0.78, 1))
				-- rồng phụ hiện ra trên cao để người chơi đứng giữa không che mất
				local up = UP * (lift * smooth(k, 0, 0.7) + (if side > 0 then 0.55 * lift * (1 - smooth(k, 0, 0.7)) else 0))
				-- cả vòng lướt ra xa người chơi ở giữa đường; rồng phụ hiện sẵn ở phía xa
				local forward = ahead * (push * ((if acting then sin(pi * k) ^ 2 else 0) + (if side > 0 then 1 - smooth(k, 0, 0.6) else 0)))
				if acting then
					return home + toward * open + radial * open + forward + up, radial
				elseif moved then -- rồng phụ xoắn quanh rồng đang chở người
					return home + ride + radial * (2.1 * open) + UP * (lift * (0.35 * sin(2 * pi * k) + 0.5 * (1 - smooth(k, 0, 0.7)))), radial
				end
				return home + radial * (2 * open) + UP * (lift * (0.8 * sin(pi * k) + 0.55 * (1 - smooth(k, 0, 0.7)))) + forward, radial
			end
			-- hướng bay trên vòng xoắn: tiếp tuyến, ngóc lên giữa đường
			local function heading(k: number, side: number): Vector3
				local a = tau * k ^ 1.2
				return ((ahead * cos(a) + toward * sin(a)) * -side + UP * (0.45 * sin(pi * k))).Unit
			end
			-- đang cưỡi: rồng thật chở người bốc lên, lượn một vòng nhỏ, giật lùi khi chiêu nổ, hạ êm về chỗ cũ
			local function carry(t: number)
				if not mounted() or not ctx.moveMain or t >= LAND or stopped then
					settleMain()
					ride = Vector3.zero
					return
				end
				if t < SHOW or not chosen then
					return
				end
				moved = true
				local rise = smooth(t, SHOW, 1.3) * (1 - smooth(t, DESCEND, LAND - 0.05))
				local k = span(t, TWIST - 0.3, MERGE)
				local a = tau * k ^ 1.2
				local round = 3.2 * sin(pi * k) ^ 2
				local kick = t - CAST
				local recoil = if kick > 0 then 2.6 * smooth(kick, 0, 0.07) * math.exp(-4 * kick) else 0
				ride = UP * (lift * rise + 0.35 * sin(3.5 * t) * rise) + (toward * cos(a) - ahead * sin(a)) * round - ahead * recoil
				local bank = 0.5 * sin(pi * k) * -turnSign
				local pitch = 0.22 * smooth(t, SHOW, 0.8) * (1 - smooth(t, 1.1, MERGE)) + 0.16 * recoil / 2.6
				pcall(ctx.moveMain :: (CFrame?) -> (), CFrame.new(ride) * CFrame.Angles(pitch, 0, bank))
			end
			-- bản diễn của rồng chính: nhập vai, xoắn lên, lơ lửng phun chiêu, hạ xuống rồi trả chỗ
			local function act(t: number, dt: number)
				local d = double
				if not d then
					return
				end
				local dr = d.dragon
				local pose = poseAt()
				if not pose or mounted() or t >= LAND or (t > ENTER + 0.15 and not acting) then
					dropDouble()
					return
				end
				if not acting then
					dr:SetState("Idle")
					factory.try(dr, "SetRidden", true) -- bám sát đường bay, không trễ
					dr:SetTarget(pose)
					pcall(dr.Update, dr, dt)
					if t < ENTER then
						return
					end
					acting = true
					pcall(ctx.hideMain :: (boolean) -> (), true)
					local model = factory.modelOf(dr)
					if model then
						model.Parent = Common.getFolder()
						local light = Instance.new("Highlight")
						light.FillColor, light.OutlineColor = Kit.PALETTE[main][2], Kit.PALETTE[companion][3]
						light.FillTransparency, light.OutlineTransparency = 1, 1
						light.DepthMode = Enum.HighlightDepthMode.Occluded
						light.Parent = model
						glow = light
					end
					factory.setFade(dr, 0, true)
					dress = factory.dress(dr, d.look, d.species)
				end
				local at: Vector3
				local dir = pose.LookVector
				if t < MERGE then
					local k = span(t, TWIST, MERGE)
					at = helix(k, -1)
				else
					local kick = t - CAST
					local toAim = Vector3.new(ctx.aim.X - home.X, 0, ctx.aim.Z - home.Z)
					local settle = pose.LookVector
					local down = smooth(t, DESCEND, LAND - 0.15)
					toAim = if toAim.Magnitude > 1 then toAim.Unit else ahead
					dir = ahead:Lerp(toAim, smooth(t, MERGE - 0.05, CAST + 0.05)):Lerp(settle, down)
					local recoil = if kick > 0 then 1.8 * smooth(kick, 0, 0.06) * math.exp(-5 * kick) else 0
					at = home + UP * (lift * (1 - down) + 0.3 * sin(4 * (t - MERGE)) * (1 - down)) - toAim * recoil
				end
				local move = if before then (at - before) / max(dt, 1e-3) else Vector3.zero
				before = at
				local flying = t > TWIST and t < LAND - 0.18
				local twisting = t > TWIST and t < MERGE
				if twisting then
					dir = pose.LookVector:Lerp(heading(span(t, TWIST, MERGE), -1), smooth(t, TWIST, TWIST + 0.12))
				end
				dir = if dir.Magnitude > 0.05 then dir.Unit else ahead
				dr:SetState(if twisting then "FlyFast" elseif flying then "Hover" else "Idle")
				factory.try(dr, "SetFlight", if twisting then dir * 55 else Vector3.zero, if twisting then 0.7 * turnSign else 0)
				factory.try(dr, "SetBreathing", t >= CAST - 0.05 and t < DESCEND)
				factory.try(dr, "SetAim", if t >= MERGE and t < DESCEND then ctx.aim else nil)
				dr:SetTarget(if flying then CFrame.lookAlong(at, dir, UP) else pose)
				pcall(dr.Update, dr, dt)
				if dress then
					pcall(dress.Update, dress, dt, { speed = move.Magnitude, flying = flying, breathing = false, distance = 20 })
				end
				if glow then
					-- nhập xong thì cả thân bừng hai màu rồi dịu dần, không che vảy
					local lit = smooth(t, MERGE - 0.08, MERGE) * (1 - smooth(t, DESCEND, LAND))
					glow.FillTransparency = 1 - lit * (0.1 + 0.5 * (1 - smooth(t, MERGE, CAST + 0.25)))
					glow.OutlineTransparency = 1 - lit
				end
			end
			return function(raw: number): boolean
				local t = raw + late
				local pose = poseAt()
				act(t, scene.dt)
				carry(t)
				local here = mainAt()
				local face = look()
				local right = face:Cross(UP)
				local chest = here.Position - face * 1.5 - UP * 0.6
				local actor = double
				if acting and actor then
					local ok, cf = pcall(actor.dragon.GetSpine, actor.dragon, 0.28)
					chest = if ok then cf.Position else chest
				end
				if pose then
					local rest = actor and (actor.dragon :: any).rootRest
					home = if typeof(rest) == "Vector3" and not mounted() then pose:PointToWorldSpace(rest) else pose.Position + UP * CENTER[mainLook]
				else
					home = chest
				end
				if not chosen and t > SHOW then -- chốt một lần, trước khi rồng phụ hiện
					chooseSide()
				end
				local base = Vector3.new(home.X, if pose then pose.Position.Y + 0.12 else floorY, home.Z)
				local d = dragon

				-- 1. gồng: mặt trống sáng dưới chân, tắt khi chiêu nổ
				local drum = smooth(t, 0, 0.12) * (1 - smooth(t, CAST, CAST + 0.3))
				scene.flat("drum", "Drum", base + UP * 0.05, 1.15 * R + 3, 1.5 * t + 3 * t * t, 0.75 * drum, hueA[2])
				scene.flat("swirl", "Swirl", base + UP * 0.03, 1.7 * R + 4, -2 * t - 2 * t * t, 0.5 * drum, hueB[2], 0.6)
				if t < TWIST then -- khí hai màu bị hút từ mép vào
					for side = 1, 2 do
						local a = scene.rng:NextNumber() * tau
						local rim = Vector3.new(cos(a), 0.05, sin(a))
						scene.emit((if side == 1 then main else companion) .. "Mote", base + rim * (R + 5) + UP * 0.3, UP * 0.8 - rim, 60 * scene.dt, 20, 10, 1.5)
					end
				end

				-- 2. rồng phụ: sương tụ dọc thân từ đuôi lên đầu, vảy hiện ra bên trong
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
					local dir = heading(k, 1) -- quay ngược đầu nhau, như hai cá trong vòng âm dương
					dr:SetState(if k > 0.01 then "FlyFast" else "Hover")
					factory.try(dr, "SetFlight", if k > 0.01 then dir * 60 else Vector3.zero, if k > 0.01 then 0.7 * turnSign else 0)
					dr:SetTarget(CFrame.lookAlong(at + UP * (0.4 * sin(5 * t)), dir, UP))
					pcall(dr.Update, dr, scene.dt)
					local shown = smooth(t, bodyFrom, bodyFrom + 0.3) * (1 - smooth(t, MERGE - 0.13, MERGE - 0.02))
					factory.setFade(dr, 1 - shown, shown > 0.99)
				elseif t >= MERGE and d then
					dropCompanion()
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
					local head = helix(0, 1)
					trace(scene, "show", companion, 1 - tr, 0.16 * R + 0.35, function(u: number)
						local along = 1 - (1 - u) * grow -- 1 = chóp đuôi, đầu dải chạy dần về phía đầu rồng
						local cf = spine(along)
						return if cf then cf.Position else head + ahead * ((along - 0.4) * 12) + UP * (0.8 * sin(along * 6 + 4 * t))
					end)
					local cf = spine(scene.rng:NextNumber())
					scene.emit(companion .. "Haze", if cf then cf.Position else head, UP, 110 * scene.dt * (1 - tr), 4, 90, 0.24 * R + 0.3)
				end

				-- 3. hai luồng khí hai màu bện quanh nhau bay lên rồi dồn vào ngực
				if t > TWIST - 0.15 and t < CAST then
					local head = span(t, TWIST - 0.1, MERGE)
					local tail = smooth(t, TWIST + 0.2, CAST)
					for s = -1, 1, 2 do
						trace(scene, "twist" .. s, if s == 1 then companion else main, smooth(t, TWIST - 0.15, TWIST), 0.14 * R + 0.4, function(u: number)
							return (helix(head + (tail - head) * u, s))
						end)
					end
				end

				-- 4. nhập vào ngực: một chùm sáng, rồi lặng tới lúc nổ
				if t >= MERGE and not burst then
					burst = true
					for _, el in { main, companion } do
						scene.emit(el .. "Halo", chest, UP, 3, 1, 90, 0.3 * R + 1)
						scene.emit(el .. "Mote", chest, UP, 26, 30, 180, 1.8)
						scene.emit(el .. "Haze", chest, UP, 6, 13, 180, 0.14 * R + 0.4)
					end
				end
				-- 5. hai màu quấn thân lúc phun, cuối cùng cuốn về đuôi
				if t >= CAST then
					local away = smooth(t, 2.7, TOTAL)
					for s = -1, 1, 2 do
						trace(scene, "wrap" .. s, if s == 1 then companion else main, 0.7 * (1 - away) * (1 - 0.5 * smooth(t, CAST, 2.4)), 0.07 * R + 0.3, function(u: number)
							local a = s * pi / 2 + 9 * t - u * 5
							return chest - face * (u * 9 - 1) + (right * cos(a) + UP * sin(a)) * (1.4 + 0.2 * R)
						end)
					end
					-- miệng phun: lóe hai màu lúc chiêu nổ
					if t < CAST + 0.12 then
						scene.emit(main .. "Core", here.Position, face, 90 * scene.dt, 30, 12, 0.3 * R + 1)
						scene.emit(companion .. "Core", here.Position, face, 60 * scene.dt, 40, 16, 0.24 * R + 0.8)
					end
				end
				-- Song Hợp: dải sáng nối hai rồng
				local other = if ctx.duet and t > 0.3 then partner() else nil
				if other then
					local gap = other - chest
					if gap.Magnitude > 2 and gap.Magnitude < 120 then
						local lit = smooth(t, 0.3, 0.6) * (1 - smooth(t, 2.7, TOTAL))
						for s = -1, 1, 2 do
							local bow = UP * (9 + 3 * s * sin(5 * t))
							scene.soft.beam("link" .. s, chest, other, { tex = "Stream", w0 = 2.4, w1 = 2.4, clear = 1 - 0.7 * lit * scene.fade, color = if s == 1 then hueB[2] else hueA[2], bright = 1.4, repeats = 14, offset = -t * 2.5 * s, bow0 = gap / 3 + bow, bow1 = gap / 3 - bow, soft0 = true, soft1 = true })
						end
					end
				end
				scene.glow(chest, if t < MERGE then t / MERGE else 1 - span(t, MERGE, TOTAL))

				-- tung chiêu (Lốc Lửa tự có 0,3 giây báo trước nên gọi sớm hơn)
				if not cast and not stopped and t >= CAST - (if tornado then 0.3 else 0) then
					cast = true
					if tornado then
						FireTornado.play(ground, { quality = ctx.quality, reduced = ctx.reduced == true, from = { here.Position, chest + UP * 2 }, scale = size })
					else
						castHandle = Kit.run(kitCtx(if pair == Fusion.Resonance then main else companion), {
							meshes = pair.meshes,
							start = function(inner: Kit.Scene)
								local shot = { ground = ground, size = size, look = look }
								local step, bang = pair.start(inner, shot), pair.bang
								return function(at: number): boolean
									if bang and at >= bang[1] then
										inner.finale(shot.ground, bang[2] * size, main, companion)
										bang = nil
									end
									return step(at)
								end
							end,
						})
					end
				end
				if t < CAST then
					Soft.hold(scene.soft) -- máy ít bộ nhớ hay bỏ ảnh dải: nạp lại trước lúc nổ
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
