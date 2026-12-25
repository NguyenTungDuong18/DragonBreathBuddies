--!strict
--!native
-- MobSkin: ảnh nướng sẵn (màu, pháp tuyến, nhám, phát sáng) -> SurfaceAppearance, dùng chung cho quái và boss.
-- Có đủ mã <tên>, <tên>N, <tên>R, <tên>E trong ImageIds thì dùng ảnh đã tải; thiếu thì dựng từ bản nhúng `skin` trong MeshData.
-- skin = { size = S, data = base64(zstd(R, G, B, nx, ny, sáng, nhám)) }: mỗi lớp S×S byte, từng hàng là hiệu với điểm bên trái;
-- nx, ny: 127 là phẳng, lên trên và sang phải là dương. Dữ liệu do art/mobs/build_mobs.py (skin_bytes) xuất.
export type Skin = { size: number, data: string }

local MobSkin = {}
local made: { [any]: SurfaceAppearance | false } = {}
local busy = false

local function service(name: string): any
	return game:GetService(name)
end

-- Tách lớp thô thành ba ảnh RGBA: màu, pháp tuyến, và (sáng, nhám) ở hai kênh riêng. rest: gọi sau mỗi 64 hàng để nhường khung hình.
function MobSkin.unpack(raw: buffer, size: number, rest: (() -> ())?): (buffer, buffer, buffer, buffer)
	local n = size * size
	local color, normal, glow, rough = buffer.create(n * 4), buffer.create(n * 4), buffer.create(n * 4), buffer.create(n * 4)
	local band = bit32.band
	for y = 0, size - 1 do
		local r, g, b, nx, ny, e, q = 0, 0, 0, 0, 0, 0, 0
		for x = y * size, y * size + size - 1 do
			r = band(r + buffer.readu8(raw, x), 255)
			g = band(g + buffer.readu8(raw, x + n), 255)
			b = band(b + buffer.readu8(raw, x + 2 * n), 255)
			nx = band(nx + buffer.readu8(raw, x + 3 * n), 255)
			ny = band(ny + buffer.readu8(raw, x + 4 * n), 255)
			e = band(e + buffer.readu8(raw, x + 5 * n), 255)
			q = band(q + buffer.readu8(raw, x + 6 * n), 255)
			local u, v = (nx - 127) / 127, (ny - 127) / 127
			local nz = math.floor(127 + 127 * math.sqrt(math.max(1 - u * u - v * v, 0)))
			buffer.writeu32(color, x * 4, r + g * 256 + b * 65536 + 4278190080)
			buffer.writeu32(normal, x * 4, nx + ny * 256 + nz * 65536 + 4278190080)
			buffer.writeu32(glow, x * 4, e * 65793 + 4278190080)
			buffer.writeu32(rough, x * 4, q * 65793 + 4278190080)
		end
		if rest and y % 64 == 63 then
			rest()
		end
	end
	return color, normal, glow, rough
end

local function build(skin: Skin): SurfaceAppearance
	local coding, assets = service("EncodingService"), service("AssetService")
	local raw = coding:DecompressBuffer(coding:Base64Decode(buffer.fromstring(skin.data)), Enum.CompressionAlgorithm.Zstd)
	local size = Vector2.new(skin.size, skin.size)
	local maps: { [string]: Content } = {}
	-- hạn mức EditableImage của máy người chơi nhỏ: từng ảnh một, đóng băng rồi xóa bản nháp (như MeshLoader)
	local function add(name: string, pixels: buffer)
		local image = assets:CreateEditableImage({ Size = size })
		assert(image, "hết hạn mức EditableImage")
		image:WritePixelsBuffer(Vector2.zero, size, pixels)
		maps[name] = Content.fromObject(image) -- CreateSurfaceAppearanceAsync chỉ nhận EditableImage, không nhận bản đóng băng
	end
	local color, normal, glow, rough = MobSkin.unpack(raw, skin.size, function()
		task.wait()
	end)
	add("ColorMap", color)
	add("NormalMap", normal)
	add("EmissiveMask", glow)
	add("RoughnessMap", rough)
	return assets:CreateSurfaceAppearanceAsync(maps)
end

-- Ảnh đã tải lên; nil khi chưa khai đủ bốn mã
local MAPS: { [string]: string } = { ColorMap = "", NormalMap = "N", RoughnessMap = "R", EmissiveMaskContent = "E" }
function MobSkin.uploaded(name: string, ids: { [string]: string }): SurfaceAppearance?
	for _, suffix in MAPS do
		if (ids[name .. suffix] or "") == "" then
			return nil
		end
	end
	local look = Instance.new("SurfaceAppearance") :: any
	for map, suffix in MAPS do
		local id = ids[name .. suffix]
		local uri = if string.match(id, "^%d+$") then "rbxassetid://" .. id else id
		look[map] = if map == "EmissiveMaskContent" then Content.fromUri(uri) else uri
	end
	return look
end

-- Chờ cả bốn ảnh về máy. Sai: có ảnh không tải được (chưa duyệt, mất mạng).
local function arrived(name: string, ids: { [string]: string }): boolean
	local list: { any } = {}
	for _, suffix in MAPS do
		table.insert(list, ids[name .. suffix])
	end
	local ok = true
	service("ContentProvider"):PreloadAsync(list, function(_, status)
		ok = ok and status == Enum.AssetFetchStatus.Success
	end)
	return ok
end

-- Bản mới của SurfaceAppearance cho một MeshPart (mỗi bộ ảnh chỉ dựng một lần). nil: máy không dựng được, dùng màu đỉnh.
-- Hàm này chờ tới khi ảnh sẵn sàng, nên gọi trong task.spawn và để thân mang màu đỉnh trong lúc chờ.
-- skin: bảng Skin, hoặc ModuleScript trả về nó (chỉ nạp khi thiếu ảnh đã tải). name: tên bộ ảnh trong ImageIds.
-- Đổi được lúc chạy: Color (nhuộm), EmissiveStrength, EmissiveTint.
function MobSkin.get(skin: (Skin | ModuleScript)?, name: string?): SurfaceAppearance?
	local key: any = name or skin
	while busy and made[key] == nil do
		task.wait()
	end
	if made[key] == nil then
		busy = true
		local ok, result = pcall(function(): any
			local ids = (require :: any)(script.Parent.Parent.ImageIds)
			local look = if name then MobSkin.uploaded(name, ids) else nil
			if look and not arrived(name :: string, ids) then
				look = nil
			end
			return look or build(if typeof(skin) == "Instance" then (require :: any)(skin) else assert(skin, "thiếu cả mã ảnh lẫn bản nhúng") :: any)
		end)
		busy = false
		if not ok then
			warn("[DBB] MobSkin: không dựng được ảnh, dùng màu đỉnh: " .. tostring(result))
		end
		made[key] = if ok then result else false
	end
	local first = made[key]
	return if first then first:Clone() else nil
end

return MobSkin
