--!strict
-- ProfileSchema: hình dạng hồ sơ lưu trong DataStore, giống entity + migration của EF Core.
-- Thuần logic: chỉ dùng bảng, số, chuỗi vì DataStore không lưu được Instance.
local ProfileSchema = {}

export type Stats = { hp: number, atk: number, skill: number, mana: number }
export type Dragon = {
	id: string,
	species: string,
	level: number,
	xp: number,
	nameKey: string,
	locked: boolean,
	zone: number,
	trained: boolean,
	stage: number, -- 1 Bé, 2 Thiếu niên, 3 Trưởng thành
	stats: Stats,
	autoStats: boolean,
	overflowXp: number,
	kills: number, -- đếm cho nhiệm vụ tiến hóa của riêng con này
	elites: number,
	sealId: string?,
}
export type Seal = { id: string, kind: string, tier: number }
export type Quests = { active: { [string]: number }, done: { [string]: boolean }, tracked: string? }
export type Profile = {
	schemaVersion: number,
	gold: number,
	hearts: number,
	heartsDay: number, -- ngày (UTC) đang đếm giới hạn Tim Rồng
	heartsToday: number,
	dragons: { Dragon },
	mainId: string?,
	nextId: number,
	pity: number,
	discovered: { [string]: boolean },
	zones: { [string]: boolean },
	settings: { [string]: any }, -- chỉ chứa khóa hợp lệ của SETTINGS; thiếu khóa thì client dùng mặc định
	tutorial: { [string]: boolean },
	companionId: string?,
	items: { [string]: number },
	seals: { Seal },
	bossShards: { [string]: number },
	freeReset: boolean, -- còn một lần tẩy điểm miễn phí
	quests: Quests,
	bossKills: { [string]: number },
	titles: { [string]: boolean },
	whistleAt: number,
}

ProfileSchema.VERSION = 2

-- Cài đặt hợp lệ: kiểu và biên. Khóa hình ảnh có thêm bản theo loại máy (quality_Touch, viewDistance_Desktop...).
local SETTING_ENUMS = {
	quality = { "Auto", "High", "Medium", "Light", "Potato" },
	othersFx = { "Full", "Reduced", "Off" },
	touchLayout = { "Right", "Left" },
	language = { "vi", "en" },
}
ProfileSchema.SETTINGS = {
	volMaster = { "number", 0, 1 }, volMusic = { "number", 0, 1 }, volSfx = { "number", 0, 1 }, volDragon = { "number", 0, 1 },
	volUi = { "number", 0, 1 }, muteUnfocused = { "boolean" },
	quality = { "enum", SETTING_ENUMS.quality }, viewDistance = { "number", 0, 1 }, shadows = { "boolean" },
	othersFx = { "enum", SETTING_ENUMS.othersFx }, damageNumbers = { "boolean" }, showFps = { "boolean" },
	decor = { "boolean" }, outlines = { "boolean" }, water = { "boolean" }, particles = { "number", 0, 1 },
	camSensitivity = { "number", 0.3, 2 }, invertFly = { "boolean" }, holdBreath = { "boolean" }, autoAim = { "boolean" },
	touchScale = { "number", 0.7, 1.5 }, touchLayout = { "enum", SETTING_ENUMS.touchLayout }, haptics = { "boolean" },
	keys = { "keys" },
	reducedEffects = { "boolean" }, cameraShake = { "boolean" }, textScale = { "number", 0.8, 1.4 }, colorBlind = { "boolean" },
	strongTelegraph = { "boolean" },
	language = { "enum", SETTING_ENUMS.language }, compactHud = { "boolean" }, hideNames = { "boolean" }, hideHud = { "boolean" },
	skipSeenCutscenes = { "boolean" },
} :: { [string]: { any } }
local DEVICE_KEYS = { "quality", "viewDistance", "shadows", "othersFx", "decor", "outlines", "water", "particles" }
for _, key in DEVICE_KEYS do
	for _, device in { "Touch", "Desktop", "Console" } do
		ProfileSchema.SETTINGS[key .. "_" .. device] = ProfileSchema.SETTINGS[key]
	end
end

-- Trả về giá trị đã làm sạch, hoặc nil nếu khóa lạ hay giá trị sai kiểu, ngoài biên, NaN
function ProfileSchema.cleanSetting(key: any, value: any): any?
	local spec = if type(key) == "string" then ProfileSchema.SETTINGS[key] else nil
	if not spec then
		return nil
	elseif spec[1] == "boolean" then
		return if type(value) == "boolean" then value else nil
	elseif spec[1] == "number" then
		if type(value) ~= "number" or value ~= value or value == math.huge or value == -math.huge then
			return nil
		end
		return math.clamp(value, spec[2], spec[3])
	elseif spec[1] == "enum" then
		return if table.find(spec[2], value) then value else nil
	end
	-- keys: bảng thao tác -> tên phím, tối đa 12 mục, tên tối đa 24 ký tự
	if type(value) ~= "table" then
		return nil
	end
	local result, count = {}, 0
	for action, name in value do
		if type(action) == "string" and #action <= 24 and type(name) == "string" and #name <= 24 and count < 12 then
			result[action] = name
			count += 1
		end
	end
	return result
end

function ProfileSchema.new(): Profile
	return {
		schemaVersion = ProfileSchema.VERSION,
		gold = 0,
		hearts = 0,
		heartsDay = 0,
		heartsToday = 0,
		dragons = {},
		mainId = nil,
		nextId = 1,
		pity = 0,
		discovered = {},
		zones = {},
		settings = {},
		tutorial = {},
		items = {},
		seals = {},
		bossShards = {},
		freeReset = true,
		quests = { active = {}, done = {} },
		bossKills = {},
		titles = {},
		whistleAt = 0,
	}
end

function ProfileSchema.copy(value: any): any
	if type(value) ~= "table" then
		return value
	end
	local result = {}
	for k, v in value do
		result[k] = ProfileSchema.copy(v)
	end
	return result
end

-- MIGRATIONS[n] đổi hồ sơ từ phiên bản n lên n + 1. Thêm phiên bản mới thì thêm một hàm, không sửa hàm cũ.
local MIGRATIONS: { [number]: (any) -> () } = {
	-- Phiên bản 0: bản thử chỉ có một con rồng nằm ngay trong hồ sơ
	[0] = function(p: any)
		if type(p.element) == "string" and type(p.dragons) ~= "table" then
			p.dragons = {
				{ id = "d1", species = p.element .. "Common", level = p.level or 1, xp = p.xp or 0, nameKey = "", locked = false, zone = 1, trained = true },
			}
			p.mainId = "d1"
			p.nextId = 2
			p.discovered = { [p.element .. "Common"] = true }
		end
		p.element, p.level, p.xp = nil, nil, nil
	end,
	-- Phiên bản 1 -> 2: giai đoạn lưu riêng (cấp 10+ Thiếu niên, 25+ Trưởng thành), chỉ số, cài đặt kiểu mới
	[1] = function(p: any)
		for _, d in if type(p.dragons) == "table" then p.dragons else {} do
			if type(d) == "table" then -- mục hỏng để upgrade lọc; nổ ở đây là chủ hồ sơ không vào chơi được nữa
				local level = if type(d.level) == "number" then d.level else 1
				d.stage = if level >= 25 then 3 elseif level >= 10 then 2 else 1
			end
		end
		local s = if type(p.settings) == "table" then p.settings else {}
		local settings = {}
		if type(s.music) == "boolean" then
			settings.volMusic = if s.music then 1 else 0
		end
		if type(s.sound) == "boolean" then
			settings.volSfx = if s.sound then 1 else 0
		end
		if s.quality == "High" or s.quality == "Medium" or s.quality == "Light" then
			settings.quality = s.quality
		end
		if type(s.reduced) == "boolean" then
			settings.reducedEffects = s.reduced
		end
		p.settings = settings
	end,
}

local function number(value: any, default: number, low: number): number
	-- value ~= value là NaN, DataStore từ chối lưu nên phải loại
	if type(value) ~= "number" or value ~= value or value == math.huge then
		return default
	end
	return math.max(low, value)
end

local function flags(value: any): { [string]: boolean }
	local result: { [string]: boolean } = {}
	if type(value) == "table" then
		for k, v in value do
			if type(k) == "string" and v == true then
				result[k] = true
			end
		end
	end
	return result
end

-- Bảng tên -> số nguyên không âm
local function counts(value: any): { [string]: number }
	local result: { [string]: number } = {}
	if type(value) == "table" then
		for k, v in value do
			if type(k) == "string" and type(v) == "number" and v == v and v ~= math.huge then
				result[k] = math.max(0, math.floor(v))
			end
		end
	end
	return result
end

local function stats(value: any): Stats
	local t = if type(value) == "table" then value else {}
	return {
		hp = math.floor(number(t.hp, 0, 0)),
		atk = math.floor(number(t.atk, 0, 0)),
		skill = math.floor(number(t.skill, 0, 0)),
		mana = math.floor(number(t.mana, 0, 0)),
	}
end

local function hasDragon(dragons: { Dragon }, id: string): boolean
	for _, d in dragons do
		if d.id == id then
			return true
		end
	end
	return false
end

-- Đưa dữ liệu thô về hồ sơ dùng được. Trả về nil nếu dữ liệu của phiên bản game MỚI hơn:
-- server cũ không được đoán bừa rồi ghi đè.
function ProfileSchema.upgrade(raw: any): Profile?
	if raw == nil then
		return ProfileSchema.new()
	elseif type(raw) ~= "table" then
		return nil
	end
	local p = ProfileSchema.copy(raw)
	local version = math.floor(number(p.schemaVersion, 0, 0))
	if version > ProfileSchema.VERSION then
		return nil
	end
	for v = version, ProfileSchema.VERSION - 1 do
		MIGRATIONS[v](p)
	end

	local result = ProfileSchema.new()
	result.gold = math.floor(number(p.gold, 0, 0))
	result.hearts = math.floor(number(p.hearts, 0, 0))
	result.heartsDay = number(p.heartsDay, 0, 0)
	result.heartsToday = number(p.heartsToday, 0, 0)
	result.pity = math.floor(number(p.pity, 0, 0))
	result.nextId = math.floor(number(p.nextId, 1, 1))
	result.discovered = flags(p.discovered)
	result.zones = flags(p.zones)
	result.tutorial = flags(p.tutorial)
	if type(p.dragons) == "table" then
		for _, d in p.dragons do
			if type(d) == "table" and type(d.id) == "string" and type(d.species) == "string" then
				table.insert(result.dragons, {
					id = d.id,
					species = d.species,
					level = math.floor(number(d.level, 1, 1)),
					xp = number(d.xp, 0, 0),
					nameKey = if type(d.nameKey) == "string" then d.nameKey else "",
					locked = d.locked == true,
					zone = math.floor(number(d.zone, 1, 1)),
					trained = d.trained == true,
					stage = math.clamp(math.floor(number(d.stage, 1, 1)), 1, 3),
					stats = stats(d.stats),
					autoStats = d.autoStats == true,
					overflowXp = number(d.overflowXp, 0, 0),
					kills = math.floor(number(d.kills, 0, 0)),
					elites = math.floor(number(d.elites, 0, 0)),
					sealId = if type(d.sealId) == "string" then d.sealId else nil,
				})
				if d.id == p.mainId then
					result.mainId = d.id
				end
			end
		end
	end
	-- Có rồng mà không rõ con chính (dữ liệu hỏng một phần) thì lấy con đầu
	if not result.mainId and result.dragons[1] then
		result.mainId = result.dragons[1].id
	end
	if type(p.settings) == "table" then
		for key, value in p.settings do
			local clean = ProfileSchema.cleanSetting(key, value)
			if clean ~= nil then
				result.settings[key] = clean
			end
		end
	end
	if type(p.companionId) == "string" and hasDragon(result.dragons, p.companionId) then
		result.companionId = p.companionId
	end
	result.items = counts(p.items)
	result.bossShards = counts(p.bossShards)
	result.bossKills = counts(p.bossKills)
	result.titles = flags(p.titles)
	result.freeReset = p.freeReset ~= false
	result.whistleAt = number(p.whistleAt, 0, 0)
	if type(p.seals) == "table" then
		for _, seal in p.seals do
			if type(seal) == "table" and type(seal.id) == "string" and type(seal.kind) == "string" then
				table.insert(result.seals, { id = seal.id, kind = seal.kind, tier = math.clamp(math.floor(number(seal.tier, 1, 1)), 1, 3) })
			end
		end
	end
	if type(p.quests) == "table" then
		result.quests.active = counts(p.quests.active)
		result.quests.done = flags(p.quests.done)
		result.quests.tracked = if type(p.quests.tracked) == "string" then p.quests.tracked else nil
	end
	return result
end

return ProfileSchema
