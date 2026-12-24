--!strict
-- ProfileSchema: hình dạng hồ sơ lưu trong DataStore, giống entity + migration của EF Core.
-- Thuần logic: chỉ dùng bảng, số, chuỗi vì DataStore không lưu được Instance.
local ProfileSchema = {}

export type Dragon = {
	id: string,
	species: string,
	level: number,
	xp: number,
	nameKey: string,
	locked: boolean,
	zone: number,
	trained: boolean,
}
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
	settings: { music: boolean, sound: boolean, quality: string?, reduced: boolean? },
	tutorial: { [string]: boolean },
}

ProfileSchema.VERSION = 1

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
		settings = { music = true, sound = true },
		tutorial = {},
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

-- Đưa dữ liệu thô về hồ sơ dùng được. Trả về nil nếu dữ liệu của phiên bản game MỚI hơn:
-- server cũ không được đoán bừa rồi ghi đè.
function ProfileSchema.upgrade(raw: any): Profile?
	if raw == nil then
		return ProfileSchema.new()
	elseif type(raw) ~= "table" then
		return nil
	end
	local p = ProfileSchema.copy(raw)
	local version = number(p.schemaVersion, 0, 0)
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
		local s = p.settings
		result.settings = {
			music = s.music ~= false,
			sound = s.sound ~= false,
			quality = if type(s.quality) == "string" then s.quality else nil,
			reduced = if type(s.reduced) == "boolean" then s.reduced else nil,
		}
	end
	return result
end

return ProfileSchema
