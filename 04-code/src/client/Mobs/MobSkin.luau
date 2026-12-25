--!strict
--!native
-- MobSkin: ảnh nướng sẵn (màu, pháp tuyến, phát sáng, nhám) trong MeshData -> SurfaceAppearance, dùng chung cho quái và boss.
-- skin = { size = S, data = base64(zstd(R, G, B, nx, ny, sáng, nhám)) }: mỗi lớp S×S byte, từng hàng là hiệu với điểm bên trái;
-- nx, ny: 127 là phẳng, lên trên và sang phải là dương. Dữ liệu do art/mobs/build_mobs.py (skin_bytes) xuất.
export type Skin = { size: number, data: string }

local MobSkin = {}
local made: { [Skin]: SurfaceAppearance | false } = {}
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
		local content = Content.fromObject(image)
		local ok, status, frozen = pcall(function()
			return assets:CreateDataModelContentAsync(content)
		end)
		if ok and status == Enum.CreateContentResult.Success then
			image:Destroy()
			content = frozen
		end
		maps[name] = content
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

-- Bản mới của SurfaceAppearance cho một MeshPart (nhớ theo bảng skin nên chỉ giải ảnh một lần). nil: máy không dựng được, dùng màu đỉnh.
-- Đổi được lúc chạy: Color (nhuộm), EmissiveStrength, EmissiveTint.
function MobSkin.get(skin: Skin): SurfaceAppearance?
	while busy and made[skin] == nil do
		task.wait()
	end
	if made[skin] == nil then
		busy = true
		local ok, result = pcall(build, skin)
		busy = false
		if not ok then
			warn("[DBB] MobSkin: không dựng được ảnh, dùng màu đỉnh: " .. tostring(result))
		end
		made[skin] = if ok then result else false
	end
	local first = made[skin]
	return if first then first:Clone() else nil
end

-- Mesh đi kèm ảnh phải có màu đỉnh trắng, không thì màu bị nhân hai lần. Chỉ thay chuỗi màu, giữ nguyên mọi thứ khác.
local whites: { [any]: any } = {}
function MobSkin.white(data: any): any
	local copy = whites[data]
	if not copy then
		local mesh = table.clone(data.mesh)
		mesh.col = string.rep("////", math.ceil(mesh.vertices * 4 / 3)) -- base64 của toàn byte 255
		copy = table.clone(data)
		copy.mesh = mesh
		whites[data] = copy
	end
	return copy
end

return MobSkin
