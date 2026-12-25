--!strict
-- Telegraph: vệt báo đòn của quái. Vẽ bằng Beam trải trên đất, không Part nào ngoài một chỗ bám. Mép là dải sáng mềm, lòng loang đậm dần ra mép.
--   Telegraph.show(act: MobAct, { strong, reduced, safe }) -> { Stop }. safe: chế độ mù màu, xanh đậm và vàng thay đỏ cam, luôn đậm và có gạch chéo
-- Phần tô chạy từ tâm ra và chạm mép đúng lúc act.hitAt (giờ server). Hình khớp hàm trúng ở CombatRules:
--   Circle: bán kính range.  Cone: range, góc cả nón angle (độ), hướng yaw.  Line: dài range, rộng radius, hướng yaw.
--   Ring: vòng dày radius lan đều từ tâm tới bán kính ngoài range; points = khe an toàn { angle, width } (độ, so với yaw).
local Workspace = game:GetService("Workspace")

local Common = require(script.Parent.Common)
local Kit = require(script.Parent.Skill.Kit)
local Soft = require(script.Parent.Soft)

local Telegraph = {}

export type Act = {
	at: number, hitAt: number, shape: string, origin: Vector3, yaw: number, range: number, radius: number, angle: number,
	points: { { angle: number, width: number } }?,
}
export type Handle = { Stop: (self: Handle) -> () }

local sin, cos, rad, deg, min, max, clamp, floor, ceil = math.sin, math.cos, math.rad, math.deg, math.min, math.max, math.clamp, math.floor, math.ceil
local up = Vector3.yAxis
local NORMAL = { base = Color3.fromHex("D93A2B"), fill = Color3.fromHex("FF6A2A"), edge = Color3.fromHex("FFD9A0") }
local SAFE = { base = Color3.fromHex("14206B"), fill = Color3.fromHex("FFD400"), edge = Color3.fromHex("FFFFFF") }
Telegraph.COLORS = { normal = NORMAL, safe = SAFE }
local FADE = 0.16 -- tan sau khi trúng
local STEP = 15 -- độ mỗi múi

type Strip = { a: Attachment, b: Attachment, beam: Beam }
type Board = { part: Part, strips: { Strip }, used: number }
local boards: { Board } = {}
local MAX_IDLE = 8 -- giữ lại tối đa chừng này bảng rảnh, nhiều hơn thì bỏ hẳn

-- edge: dải mép, dùng ảnh khí chảy nên hai bên tan mềm (chưa có ảnh thì dải trơn)
local softEdge: string? = Soft.own("Stream")
local function strip(board: Board, color: Color3, transparency: NumberSequence, order: number, edge: boolean?): Strip
	board.used += 1
	local s = board.strips[board.used]
	if not s then
		local a, b, beam = Instance.new("Attachment"), Instance.new("Attachment"), Instance.new("Beam")
		a.Parent, b.Parent = board.part, board.part
		beam.Attachment0, beam.Attachment1 = a, b
		beam.FaceCamera = false
		beam.Segments = 1
		beam.CurveSize0, beam.CurveSize1 = 0, 0
		beam.LightInfluence = 0
		beam.TextureMode = Enum.TextureMode.Wrap
		beam.TextureLength = 9
		beam.Parent = board.part
		s = { a = a, b = b, beam = beam }
		board.strips[board.used] = s
	end
	s.beam.Color = ColorSequence.new(color)
	s.beam.Transparency = transparency
	s.beam.ZOffset = order -- lớp trên vẽ sau
	local soft = edge and softEdge
	s.beam.Texture = soft or ""
	s.beam.LightEmission = if soft then 0.35 else 0
	s.beam.Enabled = true
	return s
end

-- đặt một dải từ p tới q, nằm trên đất, rộng w0 ở p và w1 ở q
local function lay(s: Strip, p: Vector3, q: Vector3, w0: number, w1: number)
	local d = q - p
	if d.Magnitude < 0.02 then
		s.beam.Width0, s.beam.Width1 = 0, 0
		return
	end
	local along = d.Unit
	local side = up:Cross(along)
	side = if side.Magnitude > 1e-3 then side.Unit else Vector3.xAxis
	s.a.WorldCFrame = CFrame.fromMatrix(p, along, side)
	s.b.WorldCFrame = CFrame.fromMatrix(q, along, side)
	s.beam.Width0, s.beam.Width1 = w0, w1
end

local flat = NumberSequence.new

function Telegraph.show(act: Act, opts: { strong: boolean, reduced: boolean, safe: boolean? }): Handle
	local colors = if opts.safe then SAFE else NORMAL
	local BASE, FILL, EDGE = colors.base, colors.fill, colors.edge
	local strong = opts.strong or opts.safe == true
	local origin = act.origin
	local R: number = max(0.5, act.range)
	local shape = act.shape
	local ring = shape == "Ring"
	local thick = if ring then max(0.5, act.radius) else 0
	local total = max(0.05, act.hitAt - act.at)
	-- act.at còn ở tương lai (vòng gai báo trước): đứng yên chờ, vùng và khe đã hiện
	local t = min(Workspace:GetServerTimeNow() - act.at, total)

	local board = table.remove(boards)
	if not board then
		board = { part = Common.anchorPart("VetBao", Vector3.one), strips = {}, used = 0 }
	end
	local own = board :: Board
	own.used = 0
	own.part.CFrame = CFrame.new(origin)
	-- Bảng dùng xong vẫn nằm trong cảnh, chỉ tắt Beam: gắn/gỡ một Part có Beam là Roblox dựng lại cả cụm mesh có xương.
	if own.part.Parent ~= Common.getFolder() then
		own.part.Parent = Common.getFolder()
	end

	-- độ cao đất tại (x, z): tia dò, lệch quá 4 stud so với chân quái thì coi như trúng vật khác
	local function at(angle: number, r: number): Vector3
		local x, z = origin.X + sin(angle) * r, origin.Z - cos(angle) * r
		local y = Kit.ground(Vector3.new(x, origin.Y, z), 0)
		if math.abs(y - origin.Y) > 4 then
			y = origin.Y
		end
		return Vector3.new(x, y + 0.08, z)
	end
	local facing = -act.yaw -- góc quay theo chiều +x, 0 nhìn về -Z
	local center = at(0, 0)

	local baseTr = if strong then flat(0.5) else NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.86), NumberSequenceKeypoint.new(1, 0.56) })
	local fillTr = NumberSequence.new({ NumberSequenceKeypoint.new(0, if strong then 0.5 else 0.8), NumberSequenceKeypoint.new(1, if strong then 0.12 else 0.3) })
	local edgeTr = flat(if strong then 0 else 0.1)
	local edgeWidth = (if strong then 0.55 else 0.4) * (if softEdge then 2.2 else 1) -- ảnh mềm chỉ đậm ở giữa
	local updates: { (number) -> () } = {} -- nhận phần đã đầy 0..1

	local function safe(angle: number): boolean -- góc (rad) nằm trong khe của vòng
		for _, gap in act.points or {} do
			local d = math.abs((deg(angle - facing) - gap.angle + 180) % 360 - 180)
			if d <= gap.width / 2 then
				return true
			end
		end
		return false
	end

	if shape == "Line" then
		local dir = Vector3.new(sin(facing), 0, -cos(facing))
		local side = Vector3.new(cos(facing), 0, sin(facing))
		local half: number = max(0.5, act.radius) / 2
		local parts = max(1, ceil(R / 8)) -- chia khúc để ôm dốc
		local mids: { Vector3 } = {}
		for i = 0, parts do
			mids[i + 1] = at(facing, R * i / parts)
		end
		for i = 1, parts do
			local p, q = mids[i], mids[i + 1]
			lay(strip(own, BASE, baseTr, 0), p, q, half * 2, half * 2)
			local fill = strip(own, FILL, fillTr, 0.05)
			table.insert(updates, function(u: number)
				local f = clamp(u * parts - (i - 1), 0, 1)
				lay(fill, p, p:Lerp(q, f), half * 2, half * 2)
			end)
			for s = -1, 1, 2 do
				lay(strip(own, EDGE, edgeTr, 0.1, true), p + side * (half * s), q + side * (half * s), edgeWidth, edgeWidth)
			end
		end
		local tip = mids[parts + 1]
		lay(strip(own, EDGE, edgeTr, 0.1, true), tip - side * half, tip + side * half, edgeWidth, edgeWidth)
		lay(strip(own, EDGE, edgeTr, 0.1, true), center - side * half, center + side * half, edgeWidth, edgeWidth)
		-- mũi tên chạy trước phần tô: biết ngay đòn đi hướng nào
		local left, right = strip(own, EDGE, edgeTr, 0.12, true), strip(own, EDGE, edgeTr, 0.12, true)
		table.insert(updates, function(u: number)
			local nose = at(facing, R * u)
			local back = nose - dir * min(half, R * u)
			lay(left, back - side * half * 0.8, nose, edgeWidth, edgeWidth)
			lay(right, back + side * half * 0.8, nose, edgeWidth, edgeWidth)
		end)
	else
		local full: number = if shape == "Cone" then clamp(act.angle, 5, 360) else 360
		local start = facing - rad(full) / 2
		-- chia múi; với vòng gai thì cắt đúng tại mép khe để hình khớp hàm trúng
		local cuts: { number } = { start, start + rad(full) }
		for _, gap in if ring then act.points or {} else {} do
			for s = -1, 1, 2 do
				local edge = facing + rad(gap.angle + s * gap.width / 2)
				table.insert(cuts, start + (edge - start) % (2 * math.pi))
				lay(strip(own, EDGE, edgeTr, 0.1, true), center, at(edge, R), edgeWidth, edgeWidth)
			end
		end
		table.sort(cuts)
		local slices: { { number } } = {}
		for c = 1, #cuts - 1 do
			local n = ceil(deg(cuts[c + 1] - cuts[c]) / STEP - 0.01)
			for i = 1, n do
				local size = (cuts[c + 1] - cuts[c]) / n
				table.insert(slices, { cuts[c] + (i - 1) * size, cuts[c] + i * size })
			end
		end
		for _, slice in slices do
			local a0, a1 = slice[1], slice[2]
			local mid, width = (a0 + a1) / 2, a1 - a0
			local rim = R * cos(width / 2)
			local chord = 2 * R * sin(width / 2)
			local open = ring and safe(mid)
			local p0, p1 = at(a0, R), at(a1, R)
			local far = at(mid, rim)
			if not open then
				lay(strip(own, BASE, if ring then flat(if strong then 0.72 else 0.86) else baseTr, 0), center, far, 0, chord)
				lay(strip(own, EDGE, edgeTr, 0.1, true), p0, p1, edgeWidth, edgeWidth)
				if ring then
					local band = strip(own, FILL, flat(if strong then 0.05 else 0.2), 0.05)
					local front = strip(own, EDGE, edgeTr, 0.1, true)
					table.insert(updates, function(u: number)
						local outer = max(0.05, R * u)
						local inner = max(0, outer - thick)
						local k0, k1 = inner / R, outer / R
						lay(band, center:Lerp(far, k0), center:Lerp(far, k1), chord * k0, chord * k1)
						lay(front, center:Lerp(p0, k1), center:Lerp(p1, k1), edgeWidth, edgeWidth)
					end)
				else
					local fill = strip(own, FILL, fillTr, 0.05)
					table.insert(updates, function(u: number)
						lay(fill, center, center:Lerp(far, u), 0, chord * u)
					end)
				end
			end
		end
		if shape == "Cone" and full < 350 then
			lay(strip(own, EDGE, edgeTr, 0.1, true), center, at(start, R), edgeWidth, edgeWidth)
			lay(strip(own, EDGE, edgeTr, 0.1, true), center, at(start + rad(full), R), edgeWidth, edgeWidth)
		end
	end

	-- gạch chéo cho người mù màu: đường 45 độ, chỉ giữ đoạn nằm trong hình
	if strong then
		local reach = if shape == "Line" then R / 2 else R
		local cx, cz = 0, 0
		if shape == "Line" then
			cx, cz = sin(facing) * R / 2, -cos(facing) * R / 2
		end
		local halfCone = if shape == "Cone" then rad(clamp(act.angle, 5, 360)) / 2 else math.pi
		local function inside(x: number, z: number): boolean
			if shape == "Line" then
				local along = x * sin(facing) - z * cos(facing)
				return along >= 0 and along <= R and math.abs(x * cos(facing) + z * sin(facing)) <= act.radius / 2
			end
			local a = math.atan2(x, -z)
			local off = (a - facing + math.pi) % (2 * math.pi) - math.pi
			return x * x + z * z <= R * R and math.abs(off) <= halfCone and not (ring and safe(a))
		end
		local gap = clamp(reach / 5, 1.2, 4)
		local k = 0.70711
		for i = -floor(reach / gap), floor(reach / gap) do
			local from: Vector3? = nil
			local prev = Vector3.zero
			for j = 0, 33 do
				local s = (j / 16 - 1) * reach
				local x, z = cx + (i * gap + s) * k, cz + (i * gap - s) * k
				if j <= 32 and inside(x, z) then
					local p = Vector3.new(origin.X + x, center.Y + 0.02, origin.Z + z)
					from = from or p
					prev = p
				elseif from then
					lay(strip(own, EDGE, flat(0.45), 0.2), from, prev, 0.22, 0.22)
					from = nil
				end
			end
		end
	end

	for i = own.used + 1, #own.strips do
		own.strips[i].beam.Enabled = false
	end
	for _, update in updates do
		update(max(0, t) / total)
	end

	local stopped = false
	local done = 0
	Common.run(function(dt: number): boolean
		t += dt
		if t < total and not stopped then
			for _, update in updates do
				update(max(0, t) / total)
			end
			return true
		end
		if done == 0 and not stopped then
			for _, update in updates do
				update(1)
			end
		end
		done += dt
		local gone = flat(min(1, 0.35 + done / FADE))
		for i = 1, own.used do
			own.strips[i].beam.Transparency = gone
		end
		return done < FADE
	end, function()
		for i = 1, own.used do
			own.strips[i].beam.Enabled = false
		end
		if #boards < MAX_IDLE then
			table.insert(boards, own)
		else
			own.part:Destroy()
		end
	end)

	local handle = {}
	function handle.Stop(_self: Handle)
		stopped = true
	end
	return handle :: Handle
end

return Telegraph
