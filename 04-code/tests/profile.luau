-- Test lưu hồ sơ bằng kho DataStore giả. Chạy riêng: tools/lune run tests/profile.luau (tests/run.luau cũng gọi file này)
local kit = require("./kit")
local Config = require("../src/shared/Config")
local ProfileRepository = require("../src/server/Repositories/ProfileRepository")
local ProfileSchema = require("../src/server/Rules/ProfileSchema")
local ProfileService = require("../src/server/Services/ProfileService")
local test, eq = kit.test, kit.eq

-- Kho giả: mỗi lần gọi mất latency giây; plan quyết định lần gọi nào bị lỗi ("before" = chưa ghi, "after" = ghi rồi mới báo lỗi)
local function world(latency: number?)
	local s = kit.scheduler()
	local store = { data = {} :: { [string]: any }, calls = 0, plan = nil :: any, writes = 0 }
	local backend = {
		update = function(key: string, transform: (any) -> any)
			store.calls += 1
			local fault = store.plan and store.plan(store.calls)
			s.wait(latency or 0.3)
			if fault and fault ~= "after" then
				error(if fault == true then "503 tạm thời" else fault)
			end
			local result = transform(ProfileSchema.copy(store.data[key]))
			if result ~= nil then
				store.writes += 1
				store.data[key] = ProfileSchema.copy(result)
			end
			if fault == "after" then
				error("504 hết giờ")
			end
		end,
	}
	local function server(name: string)
		local warnings: { string } = {}
		local service = ProfileService.new({
			repository = ProfileRepository.new(backend, ProfileSchema, Config.Profile, name, s.now, s.wait) :: any,
			newProfile = ProfileSchema.new,
			autosave = Config.Profile.AutosaveSeconds,
			now = s.now,
			wait = s.wait,
			spawn = s.spawn,
			warn = function(m)
				table.insert(warnings, m)
			end,
		})
		return service, warnings
	end
	return s, store, server
end
local KEY = "p_7"

-- Vào server, trả về một ô chứa hồ sơ sẽ có sau khi đọc xong
local function join(s: any, service: any): any
	local cell = { done = false, profile = nil :: any }
	s.spawn(function()
		cell.profile = service:Load(7)
		cell.done = true
	end)
	return cell
end
local function leave(s: any, service: any)
	s.spawn(function()
		service:Release(7)
	end)
end

print("ProfileSchema")
test("bản 0 (một con rồng) lên bản mới không mất gì", function()
	local p = ProfileSchema.upgrade({ gold = 123, hearts = 4, element = "Ice", level = 12, xp = 55, zones = { DongNgoc = true } })
	assert(p)
	eq(p.schemaVersion, ProfileSchema.VERSION)
	eq(p.dragons[1].stage, 2)
	eq(p.gold, 123)
	eq(#p.dragons, 1)
	eq(p.dragons[1].species, "IceCommon")
	eq(p.dragons[1].level, 12)
	eq(p.dragons[1].xp, 55)
	eq(p.mainId, "d1")
	eq(p.nextId, 2)
	eq(p.discovered.IceCommon, true)
	eq(p.zones.DongNgoc, true)
end)
test("hồ sơ mới, hồ sơ của bản game mới hơn, dữ liệu rác", function()
	eq(#(ProfileSchema.upgrade(nil) :: any).dragons, 0)
	eq(ProfileSchema.upgrade({ schemaVersion = 99, gold = 5 }), nil)
	eq(ProfileSchema.upgrade("rác"), nil)
	local p: any = ProfileSchema.upgrade({ schemaVersion = 1, gold = 0 / 0, hearts = -5, dragons = { 5, { id = "a" }, { id = "d3", species = "FireRare" } }, settings = 3 })
	eq(p.gold, 0)
	eq(p.hearts, 0)
	eq(#p.dragons, 1)
	eq(p.mainId, "d3")
	eq(next(p.settings), nil) -- từ bản 2, khóa thiếu nghĩa là client dùng mặc định
end)
test("bản 1 lên 2: giai đoạn theo cấp cũ, cài đặt cũ đổi sang khóa mới, giữ nguyên rồng và tiền", function()
	local old = { schemaVersion = 1, gold = 700, mainId = "b", settings = { music = false, sound = true, reduced = true, quality = "Light" }, dragons = {} }
	for id, level in { a = 9, b = 10, c = 24, d = 25 } do
		table.insert(old.dragons, { id = id, species = "FireRare", level = level, xp = 7, kills = 12, elites = 1, nameKey = "Sam", locked = true, zone = 2, trained = true })
	end
	local p: any = ProfileSchema.upgrade(old)
	eq(p.gold, 700)
	eq(p.mainId, "b")
	eq(#p.dragons, 4)
	for _, d in p.dragons do
		eq(d.stage, ({ a = 1, b = 2, c = 2, d = 3 } :: any)[d.id])
		assert(d.xp == 7 and d.nameKey == "Sam" and d.locked and d.zone == 2 and d.trained and d.kills == 12 and d.elites == 1)
	end
	eq(p.settings.volMusic, 0)
	eq(p.settings.volSfx, 1)
	eq(p.settings.reducedEffects, true)
	eq(p.settings.quality, "Light")
end)
test("hồ sơ hỏng kiểu gì cũng không nổ, và ra hồ sơ lưu lại được", function()
	local JUNK: { any } = { 5, "x", true, 0 / 0, math.huge, -3, 1.5, {}, { 5 }, { { 1 } }, { a = "b" }, { { id = "d", species = 3 } } }
	local keys = { "schemaVersion", "seals", "quests", "items", "titles", "bossShards", "companionId", "whistleAt", "pity", "nextId", "element", "level" }
	for key in ProfileSchema.new() :: any do
		table.insert(keys, key)
	end
	for _, key in keys do
		for _, value in JUNK do
			for version = 0, ProfileSchema.VERSION do
				local raw: any = { schemaVersion = version, gold = 5, dragons = { { id = "d1", species = "FireRare", level = 12 } } }
				raw[key] = value
				local ok, p: any = pcall(ProfileSchema.upgrade, raw)
				assert(ok, `{key} = {value}, bản {version}: {p}`)
				if p then
					assert(ProfileSchema.upgrade(p), "không đọc lại được")
				end
			end
		end
	end
end)
test("nâng cấp hai lần vẫn ra cùng kết quả", function()
	local once: any = ProfileSchema.upgrade({ gold = 9, element = "Fire", level = 3 })
	local twice: any = ProfileSchema.upgrade(once)
	eq(twice.dragons[1].level, 3)
	eq(#twice.dragons, 1)
	eq(twice.gold, 9)
end)

print("Lưu hồ sơ")
test("20 lần vào ra, đổi server liên tục, không mất gì", function()
	local s, store, server = world()
	for i = 1, 20 do
		local service = server("server" .. i)
		local cell = join(s, service)
		s.run(10)
		assert(cell.done, `lần {i} chưa đọc xong`)
		eq(cell.profile.gold, (i - 1) * 10)
		eq(#cell.profile.dragons, i - 1)
		cell.profile.gold += 10
		table.insert(cell.profile.dragons, { id = "d" .. i, species = "FireCommon", level = i, xp = 0, nameKey = "", locked = false, zone = 1, trained = false })
		s.run(3)
		leave(s, service)
		if i % 3 == 0 then
			s.run(0.1) -- vào server khác ngay khi server cũ còn đang ghi
		else
			s.run(5)
		end
	end
	s.run(10)
	eq(store.data[KEY].data.gold, 200)
	eq(#store.data[KEY].data.dragons, 20)
	eq(store.data[KEY].lock, nil)
	eq(#s.errors, 0)
end)
test("vào lại cùng server khi lần lưu cũ chưa xong", function()
	local s, _, server = world(2)
	local service = server("A")
	local first = join(s, service)
	s.run(5)
	first.profile.gold = 77
	leave(s, service)
	s.run(0.2)
	local second = join(s, service)
	s.run(20)
	assert(second.done)
	eq(second.profile.gold, 77)
end)
test("hai server tranh khóa: server sau phải chờ server trước lưu xong", function()
	local s, _, server = world()
	local a, b = server("A"), server("B")
	local first = join(s, a)
	s.run(2)
	first.profile.gold = 50
	local second = join(s, b)
	s.run(15)
	eq(second.done, false, "B đọc sớm")
	leave(s, a)
	s.run(8)
	assert(second.done)
	eq(second.profile.gold, 50)
end)
test("server bị cướp khóa thì ngừng ghi, không đè dữ liệu mới", function()
	local s, store, server = world()
	local a, warnings = server("A")
	local b = server("B")
	local first = join(s, a)
	s.run(2)
	local second = join(s, b)
	s.run(60) -- quá thời gian chờ: B lấy khóa
	assert(second.done)
	second.profile.gold = 500
	first.profile.gold = 1
	leave(s, b)
	s.run(2)
	leave(s, a)
	s.run(5)
	eq(store.data[KEY].data.gold, 500)
	eq(#warnings, 1)
end)
test("đọc lỗi: chơi bằng hồ sơ tạm và không bao giờ ghi đè dữ liệu tốt", function()
	local s, store, server = world()
	store.data[KEY] = { data = { schemaVersion = 1, gold = 900 } }
	store.plan = function()
		return true
	end
	local service, warnings = server("A")
	local cell = join(s, service)
	s.run(60)
	assert(cell.done)
	eq(cell.profile.gold, 0)
	eq(service:IsSaving(7), false)
	eq(#warnings, 1)
	store.plan = nil -- kho hoạt động lại
	cell.profile.gold = 3
	service:RequestSave(7)
	s.run(400, function()
		service:Step()
	end)
	leave(s, service)
	s.run(10)
	eq(store.writes, 0)
	eq(store.data[KEY].data.gold, 900)
end)
test("hồ sơ của bản game mới hơn: không đọc bừa, không ghi", function()
	local s, store, server = world()
	store.data[KEY] = { data = { schemaVersion = 9, gold = 900 } }
	local service = server("A")
	local cell = join(s, service)
	s.run(10)
	assert(cell.done)
	eq(service:IsSaving(7), false)
	leave(s, service)
	s.run(5)
	eq(store.data[KEY].data.schemaVersion, 9)
end)
test("lỗi thoáng qua khi đọc thì tự thử lại", function()
	local s, store, server = world()
	store.data[KEY] = { data = { schemaVersion = 1, gold = 12 } }
	store.plan = function(n)
		return n <= 2
	end
	local service = server("A")
	local cell = join(s, service)
	s.run(10)
	eq(cell.profile.gold, 12)
	eq(service:IsSaving(7), true)
end)
test("lỗi giữa lúc lưu (đã ghi mà vẫn báo lỗi) không mất, không cảnh báo nhầm", function()
	local s, store, server = world()
	local service, warnings = server("A")
	local cell = join(s, service)
	s.run(2)
	cell.profile.gold = 42
	local first = store.calls + 1
	store.plan = function(n)
		return if n == first then "after" elseif n == first + 1 then true else nil
	end
	leave(s, service)
	s.run(20)
	eq(store.data[KEY].data.gold, 42)
	eq(store.data[KEY].lock, nil)
	eq(#warnings, 0)
end)
test("server sập: mất tối đa một nhịp tự lưu, server sau vẫn vào được", function()
	local s, store, server = world()
	local a = server("A")
	local cell = join(s, a)
	s.run(2)
	cell.profile.gold = 10
	s.run(Config.Profile.AutosaveSeconds + 5, function()
		a:Step()
	end)
	cell.profile.gold = 25 -- chưa kịp lưu thì sập, từ đây A không chạy nữa
	eq(store.data[KEY].data.gold, 10)
	local b = server("B")
	local second = join(s, b)
	s.run(Config.Profile.LockWaitSeconds + 10)
	assert(second.done, "B bị kẹt")
	eq(second.profile.gold, 10)
	eq(b:IsSaving(7), true)
end)
test("khóa quá hạn thì vào ngay, không phải chờ", function()
	local s, store, server = world()
	store.data[KEY] = { data = { schemaVersion = 1, gold = 8 }, lock = { id = "server đã chết", at = s.now() - Config.Profile.LockSeconds - 1 } }
	local service = server("A")
	local cell = join(s, service)
	s.run(2)
	assert(cell.done)
	eq(cell.profile.gold, 8)
end)
test("rời đi giữa lúc đang đọc thì trả khóa lại ngay", function()
	local s, store, server = world(3)
	local service = server("A")
	local cell = join(s, service)
	s.run(1)
	leave(s, service)
	s.run(15)
	assert(cell.done)
	eq(cell.profile, nil)
	eq(store.data[KEY].lock, nil)
end)
test("server tắt: 16 người được lưu song song trong 30 giây, kể cả khi kho chậm", function()
	local s, store, server = world(4)
	local service = server("A")
	local profiles = {}
	for id = 1, 16 do
		s.spawn(function()
			profiles[id] = service:Load(id)
		end)
	end
	s.run(6)
	for id = 1, 16 do
		profiles[id].gold = id
	end
	s.spawn(function()
		service:Release(16) -- người này vừa thoát ngay trước khi server tắt
	end)
	local closedAt = nil
	local started = s.now()
	s.spawn(function()
		service:CloseAll()
		closedAt = s.now()
	end)
	s.run(40)
	assert(closedAt and closedAt - started < 30, "đóng quá lâu")
	for id = 1, 16 do
		eq(store.data["p_" .. id].data.gold, id)
		eq(store.data["p_" .. id].lock, nil)
	end
end)
test("chưa bật quyền DataStore trong Studio: không chờ thử lại, chơi được ngay", function()
	local s, store, server = world()
	store.plan = function()
		return "403: Cannot write to DataStore from studio if API access is not enabled."
	end
	local service = server("A")
	local cell = join(s, service)
	s.run(1)
	assert(cell.done and cell.profile)
	eq(service:IsSaving(7), false)
end)
test("việc quan trọng được lưu sớm nhưng không dồn dập", function()
	local s, store, server = world()
	local service = server("A")
	join(s, service)
	s.run(1)
	local before = store.calls
	s.run(60, function()
		service:RequestSave(7)
		service:Step()
	end)
	local saves = store.calls - before
	assert(saves >= 2 and saves <= 4, `lưu {saves} lần`)
	eq(#s.errors, 0)
end)

kit.finish("hồ sơ") -- có lỗi thì mã thoát khác 0, kể cả khi run.luau gọi
return true
