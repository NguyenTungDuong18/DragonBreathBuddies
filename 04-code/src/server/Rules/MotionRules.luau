--!strict
-- MotionRules: phát hiện di chuyển quá nhanh, quá cao hoặc ra ngoài.
-- So quãng đường trong cả một cửa sổ 1 giây nên mạng giật từng đợt không bị tính là gian lận.
local MotionRules = {}
MotionRules.__index = MotionRules

export type Point = { x: number, y: number, z: number }
export type Verdict = "ok" | "speed" | "height" | "border"
export type Rules = {
	Window: number,
	MaxWalk: number,
	MaxRide: number,
	Grace: number,
	CeilingTolerance: number,
	BorderTolerance: number,
}
export type World = { Ceiling: number, Radius: number }
type Track = { points: { { p: Point, at: number } }, rideUntil: number, extra: number?, extraUntil: number? }
type State = { rules: Rules, world: World, tracks: { [number]: Track } }
export type MotionRules = typeof(setmetatable({} :: State, MotionRules))

function MotionRules.new(rules: Rules, world: World): MotionRules
	local state: State = { rules = rules, world = world, tracks = {} }
	return setmetatable(state, MotionRules)
end

-- Gọi sau khi chính server dịch chuyển nhân vật (hồi sinh, đưa lên bờ, nắn lại)
function MotionRules.Reset(self: MotionRules, userId: number)
	local old = self.tracks[userId]
	self.tracks[userId] = { points = {}, rideUntil = if old then old.rideUntil else 0 }
end

-- Chiêu lướt: cho đi thêm `studs` trong một cửa sổ. Không tắt kiểm tra, nên lướt xong cũng không nhảy xa được.
function MotionRules.Allow(self: MotionRules, userId: number, studs: number, now: number)
	local track = self.tracks[userId]
	if track then
		track.extra, track.extraUntil = studs, now + self.rules.Window + 0.5
	end
end

function MotionRules.Remove(self: MotionRules, userId: number)
	self.tracks[userId] = nil
end

-- Trả về kết luận và điểm nên đưa người chơi về (nil nếu ổn)
function MotionRules.Check(self: MotionRules, userId: number, p: Point, mounted: boolean, now: number): (Verdict, Point?)
	local track = self.tracks[userId]
	if not track then
		self:Reset(userId)
		track = self.tracks[userId]
	end
	if mounted then
		track.rideUntil = now + self.rules.Grace
	end
	local points = track.points
	-- Giữ một điểm cũ hơn cửa sổ để luôn so được đủ 1 giây
	while points[2] and now - points[2].at >= self.rules.Window do
		table.remove(points, 1)
	end
	local ceiling = self.world.Ceiling + self.rules.CeilingTolerance
	if p.y > ceiling then
		self:Reset(userId)
		return "height", { x = p.x, y = self.world.Ceiling - 10, z = p.z }
	end
	local r = math.sqrt(p.x * p.x + p.z * p.z)
	if r > self.world.Radius + self.rules.BorderTolerance then
		self:Reset(userId)
		local k = (self.world.Radius - 20) / r
		return "border", { x = p.x * k, y = p.y, z = p.z * k }
	end
	local old = points[1]
	table.insert(points, { p = p, at = now })
	if old and now - old.at >= self.rules.Window * 0.9 then
		local dx, dz = p.x - old.p.x, p.z - old.p.z
		local dy = math.max(0, p.y - old.p.y) -- rơi xuống nhanh là bình thường
		local limit = if now < track.rideUntil then self.rules.MaxRide else self.rules.MaxWalk
		local extra = if track.extraUntil and now < track.extraUntil then track.extra :: number else 0
		if math.sqrt(dx * dx + dy * dy + dz * dz) > limit * (now - old.at) + extra then
			self:Reset(userId)
			return "speed", old.p
		end
	end
	return "ok", nil
end

return MotionRules
