--!strict
-- ProfileRepository: đọc và ghi hồ sơ, giống lớp Repository trong ASP.NET. Không biết gì về luật chơi.
--
-- Khóa phiên: mỗi hồ sơ ghi kèm lock = { id, at }. Server chỉ được ghi khi lock vẫn là của mình,
-- nên hai server không bao giờ ghi đè nhau. Server sập không kịp mở khóa thì khóa tự hết hạn.
local ProfileRepository = {}
ProfileRepository.__index = ProfileRepository

export type Backend = { update: (key: string, transform: (old: any) -> any) -> () }
export type Schema = { VERSION: number, upgrade: (any) -> any, copy: (any) -> any }
export type Rules = { LockSeconds: number, LockWaitSeconds: number }
export type LoadStatus = "ok" | "failed" | "cancelled"
export type SaveStatus = "ok" | "lost" | "failed"
type State = {
	backend: Backend,
	schema: Schema,
	rules: Rules,
	lockId: string, -- mã riêng của server này
	now: () -> number,
	wait: (number) -> (),
	claims: number,
}
export type ProfileRepository = typeof(setmetatable({} :: State, ProfileRepository))

local ATTEMPTS = 5
local LOCK_POLL = 5

function ProfileRepository.new(
	backend: Backend,
	schema: Schema,
	rules: Rules,
	lockId: string,
	now: () -> number,
	wait: (number) -> ()
): ProfileRepository
	local state: State =
		{ backend = backend, schema = schema, rules = rules, lockId = lockId, now = now, wait = wait, claims = 0 }
	return setmetatable(state, ProfileRepository)
end

local function keyOf(userId: number): string
	return string.format("p_%d", userId)
end

-- Lỗi do chưa bật quyền thì thử lại bao nhiêu lần cũng vậy
local function isHopeless(message: string): boolean
	local text = string.lower(message)
	return string.find(text, "studio", 1, true) ~= nil or string.find(text, "publish", 1, true) ~= nil or string.find(text, "403", 1, true) ~= nil
end

-- Thử lại với thời gian chờ tăng gấp đôi: 1, 2, 4, 8 giây
local function attempt(self: ProfileRepository, key: string, deadline: number, transform: (any) -> any): (boolean, string?)
	local delay = 1
	local message: string? = nil
	for i = 1, ATTEMPTS do
		local ok, err = pcall(self.backend.update, key, transform)
		if ok then
			return true, nil
		end
		message = tostring(err)
		if isHopeless(message :: string) or i == ATTEMPTS or self.now() + delay > deadline then
			break
		end
		self.wait(delay)
		delay *= 2
	end
	return false, message
end

-- Giành khóa và đọc hồ sơ. Có yield. stillWanted trả về false khi người chơi đã rời đi.
-- Khóa trả về phải đưa lại cho save; mỗi lần đọc một mã khác nhau để phiên cũ cùng server không ghi nhầm.
function ProfileRepository.Load(self: ProfileRepository, userId: number, stillWanted: () -> boolean): (LoadStatus, any, string?)
	self.claims += 1
	local lockId = self.lockId .. "#" .. self.claims
	local startedAt = self.now()
	while stillWanted() do
		local profile: any = nil
		local busy = false
		-- Hết thời gian chờ thì lấy khóa luôn: một người chỉ ở một server, nên server cũ đã sập hoặc sắp đuổi kịp
		local takeOver = self.now() - startedAt >= self.rules.LockWaitSeconds
		local ok, message = attempt(self, keyOf(userId), self.now() + 30, function(old: any): any
			profile, busy = nil, false
			local record = if type(old) == "table" then old else nil
			if old ~= nil and not record then
				return nil -- dữ liệu lạ: để nguyên, không ghi đè
			end
			local lock = record and record.lock
			if lock and lock.id ~= lockId and not takeOver and self.now() - (lock.at or 0) < self.rules.LockSeconds then
				busy = true
				return nil
			end
			local upgraded = self.schema.upgrade(record and record.data)
			if not upgraded then
				return nil
			end
			profile = upgraded
			return { data = self.schema.copy(upgraded), lock = { id = lockId, at = self.now() } }
		end)
		if not ok then
			-- Có thể lần ghi đã thành công dù báo lỗi; khóa đó sẽ tự hết hạn
			return "failed", nil, message
		elseif profile then
			return "ok", profile, lockId
		elseif not busy then
			return "failed", nil, "dữ liệu không đọc được hoặc của phiên bản mới hơn"
		end
		self.wait(LOCK_POLL)
	end
	return "cancelled", nil, nil
end

-- Ghi hồ sơ. release = true thì mở khóa luôn (người chơi rời đi). Ghi lại nhiều lần vẫn ra cùng kết quả,
-- nên lỗi giữa chừng cứ thử lại là an toàn.
function ProfileRepository.Save(
	self: ProfileRepository,
	userId: number,
	profile: any,
	lockId: string,
	release: boolean,
	deadline: number
): (SaveStatus, string?)
	local snapshot = self.schema.copy(profile) -- chụp lại ngay, vì người chơi vẫn đang chơi trong lúc ghi
	snapshot.schemaVersion = self.schema.VERSION
	local lost = false
	local wrote = false
	local ok, message = attempt(self, keyOf(userId), deadline, function(old: any): any
		local lock = type(old) == "table" and old.lock
		if not lock or lock.id ~= lockId then
			-- Lần trước báo lỗi nhưng thật ra đã ghi xong và mở khóa rồi: không phải mất khóa
			lost = not (release and wrote and type(old) == "table" and old.lock == nil)
			return nil
		end
		lost = false
		wrote = true
		return { data = self.schema.copy(snapshot), lock = if release then nil else { id = lockId, at = self.now() } }
	end)
	if not ok then
		return "failed", message
	end
	return if lost then "lost" else "ok", nil
end

return ProfileRepository
