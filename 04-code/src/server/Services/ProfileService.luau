--!strict
-- ProfileService: vòng đời hồ sơ: đọc khi vào, tự lưu định kỳ, lưu khi rời và khi server tắt.
-- Không đọc được hồ sơ thì chơi bằng hồ sơ tạm và KHÔNG BAO GIỜ ghi, để không đè lên dữ liệu tốt.
local ProfileService = {}
ProfileService.__index = ProfileService

export type Repository = {
	Load: (any, number, () -> boolean) -> (string, any, string?),
	Save: (any, number, any, string, boolean, number) -> (string, string?),
}
type Entry = {
	profile: any,
	lockId: string?, -- nil = hồ sơ tạm, không lưu
	saving: boolean,
	savedAt: number,
	wantSave: boolean,
	closed: boolean,
	collect: () -> (), -- chép tiền từ leaderstats vào hồ sơ ngay trước khi lưu
}
type State = {
	repository: Repository?,
	newProfile: () -> any,
	autosave: number,
	now: () -> number,
	wait: (number) -> (),
	spawn: (() -> ()) -> (),
	warn: (string) -> (),
	entries: { [number]: Entry },
	releasing: number, -- số hồ sơ đang lưu lần cuối
	pending: { [number]: any }, -- lượt đọc đang chạy; đổi giá trị là hủy lượt cũ
}
export type ProfileService = typeof(setmetatable({} :: State, ProfileService))

local MIN_GAP = 20 -- hai lần lưu của một người cách nhau ít nhất chừng này giây
local LEAVE_TIME = 60 -- thử lưu tối đa bao lâu khi người chơi rời đi
local CLOSE_TIME = 25 -- Roblox chỉ cho 30 giây khi server tắt

export type Options = {
	repository: Repository?,
	newProfile: () -> any,
	autosave: number,
	now: () -> number,
	wait: (number) -> (),
	spawn: (() -> ()) -> (),
	warn: (string) -> (),
}

function ProfileService.new(options: Options): ProfileService
	local state: State = {
		repository = options.repository,
		newProfile = options.newProfile,
		autosave = options.autosave,
		now = options.now,
		wait = options.wait,
		spawn = options.spawn,
		warn = options.warn,
		entries = {},
		releasing = 0,
		pending = {},
	}
	return setmetatable(state, ProfileService)
end

-- Có yield. Trả về hồ sơ, hoặc nil nếu người chơi rời đi trước khi đọc xong.
function ProfileService.Load(self: ProfileService, userId: number): any
	local ticket = {}
	self.pending[userId] = ticket
	local profile: any = nil
	local lockId: string? = nil
	local repository = self.repository
	if repository then
		local status, data, extra = repository:Load(userId, function(): boolean
			return self.pending[userId] == ticket
		end)
		if status == "ok" then
			profile, lockId = data, extra
		elseif status == "failed" then
			self.warn(`Không đọc được hồ sơ của {userId}, chơi bằng hồ sơ tạm và không lưu: {extra}`)
		end
	end
	if self.pending[userId] ~= ticket then
		-- Rời đi giữa lúc đọc: trả khóa lại ngay để server sau vào được liền
		if repository and profile and lockId then
			repository:Save(userId, profile, lockId, true, self.now() + LEAVE_TIME)
		end
		return nil
	end
	self.pending[userId] = nil
	local entry: Entry = {
		profile = profile or self.newProfile(),
		lockId = lockId,
		saving = false,
		savedAt = self.now(),
		wantSave = false,
		closed = false,
		collect = function() end,
	}
	self.entries[userId] = entry
	return entry.profile
end

function ProfileService.SetCollector(self: ProfileService, userId: number, collect: () -> ())
	local entry = self.entries[userId]
	if entry then
		entry.collect = collect
	end
end

function ProfileService.IsSaving(self: ProfileService, userId: number): boolean
	local entry = self.entries[userId]
	return entry ~= nil and entry.lockId ~= nil
end

-- Có yield
local function save(self: ProfileService, userId: number, entry: Entry, release: boolean, deadline: number)
	-- Hai lần ghi của một hồ sơ luôn nối tiếp nhau, không chạy chồng
	while entry.saving do
		self.wait(0.1)
	end
	local repository, lockId = self.repository, entry.lockId
	if not repository or not lockId then
		return
	end
	entry.saving = true
	entry.wantSave = false
	entry.savedAt = self.now()
	local status, message = repository:Save(userId, entry.profile, lockId, release, deadline)
	entry.saving = false
	if status == "lost" then
		entry.lockId = nil -- server khác đã giữ hồ sơ này: từ giờ không ghi nữa
		self.warn(`Hồ sơ {userId} đã được mở ở server khác, server này ngừng lưu`)
	elseif status == "failed" then
		self.warn(`Lưu hồ sơ {userId} thất bại, sẽ thử lại: {message}`)
		entry.wantSave = true
	end
end

-- Việc quan trọng vừa xảy ra (ấp trứng, mở vùng): lưu sớm thay vì chờ tới lượt
function ProfileService.RequestSave(self: ProfileService, userId: number)
	local entry = self.entries[userId]
	if entry then
		entry.wantSave = true
	end
end

function ProfileService.Step(self: ProfileService)
	local now = self.now()
	for userId, entry in self.entries do
		local gap = now - entry.savedAt
		if entry.lockId and not entry.saving and (gap >= self.autosave or (entry.wantSave and gap >= MIN_GAP)) then
			entry.collect()
			self.spawn(function()
				save(self, userId, entry, false, self.now() + LEAVE_TIME)
			end)
		end
	end
end

-- Có yield. Lấy số cuối cùng rồi lưu và mở khóa.
function ProfileService.Release(self: ProfileService, userId: number, seconds: number?)
	self.pending[userId] = nil
	local entry = self.entries[userId]
	if not entry or entry.closed then
		return
	end
	entry.closed = true
	entry.collect()
	self.entries[userId] = nil
	self.releasing += 1
	save(self, userId, entry, true, self.now() + (seconds or LEAVE_TIME))
	self.releasing -= 1
end

-- Server tắt: lưu song song mọi người rồi mới cho tắt. Có yield.
function ProfileService.CloseAll(self: ProfileService)
	for userId in table.clone(self.entries) do
		self.spawn(function()
			self:Release(userId, CLOSE_TIME)
		end)
	end
	-- Chờ cả những người vừa rời đi ngay trước khi server tắt
	local deadline = self.now() + CLOSE_TIME + 3
	while self.releasing > 0 and self.now() < deadline do
		self.wait(0.1)
	end
end

return ProfileService
