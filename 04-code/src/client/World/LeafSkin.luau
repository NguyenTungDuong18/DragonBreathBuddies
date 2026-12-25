--!strict
-- LeafSkin: khoác ảnh lên MeshPart bằng SurfaceAppearance: lá, vỏ cây, cỏ, ngói, gỗ, đá, mặt trống đồng.
-- Ưu tiên bản dựng sẵn trong World/Skins/*.model.json (ảnh đã tải lên Roblox); script game không có quyền ghi hay đọc ColorMap, NormalMap nên chỉ nhân bản.
-- Chưa có hoặc ảnh tải hỏng thì dựng từ bản nhỏ nhúng trong MeshData (do art/bamboo/paint_tex.py và art/world/paint_scene.py ghi).
-- CHÚ Ý: SurfaceAppearance có ColorMap thì màu đỉnh của mesh mất hẳn (đo trong Studio), nên mesh tô màu đỉnh chỉ được khoác NormalMap.
local AssetService = game:GetService("AssetService")
local ContentProvider = game:GetService("ContentProvider")
local EncodingService = game:GetService("EncodingService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local LeafSkin = {}

-- small: module dự phòng của ảnh màu (không có thì mesh giữ màu đỉnh); cut: ảnh có nền trong
type Info = { small: string?, cut: boolean }
local SKINS: { [string]: Info } = {
	BambooAtlas = { small = "TexBamboo", cut = true },
	TreeLeaf = { small = "TexTree", cut = true },
	SceneTrim = { cut = false },
	DrumFace = { cut = false },
}
local ready: { [string]: SurfaceAppearance | false } = {}
local loading: { [string]: boolean } = {}

-- Bản dựng sẵn, đã tải xong ảnh; ảnh hỏng mà vẫn khoác thì mesh thành khối nhạt màu
local function uploaded(name: string): any
	local folder = script.Parent:FindFirstChild("Skins")
	local skin = folder and folder:FindFirstChild(name) :: any
	if not skin then
		return nil
	end
	-- script cũng không có quyền ĐỌC ColorMap, nên mã ảnh ghi thêm ở attribute Maps
	for uri in string.gmatch(skin:GetAttribute("Maps") or "", "%S+") do
		local good = false
		local label = Instance.new("ImageLabel") -- PreloadAsync đưa thẳng chuỗi mã thì báo Failure với ảnh
		label.Image = uri;
		(ContentProvider :: any):PreloadAsync({ label }, function(_, status)
			good = status == Enum.AssetFetchStatus.Success
		end)
		if not good then
			return nil
		end
	end
	return skin
end

-- Bản nhúng: 15 màu và một ô trong suốt, mỗi byte hai điểm ảnh. Có tile thì mỗi ô vuông tile điểm dùng một bảng màu riêng.
function LeafSkin.unpack(tex: { w: number, h: number, pal: string, px: string, tile: number? }, raw: buffer): buffer
	local colors: { number } = table.create(#tex.pal // 90 * 16, 0)
	for p = 0, #tex.pal // 90 - 1 do
		for i = 0, 14 do
			local v = tonumber(tex.pal:sub(p * 90 + i * 6 + 1, p * 90 + i * 6 + 6), 16) :: number
			colors[p * 16 + i + 1] = v // 65536 + v // 256 % 256 * 256 + v % 256 * 65536 + 0xFF000000
		end
		colors[p * 16 + 16] = 0x003A5A3A -- trong suốt, nền xanh sẫm để mép lá không viền sáng
	end
	local w, tile = tex.w, tex.tile or tex.w
	local across = w // tile
	local out = buffer.create(w * tex.h * 4)
	for y = 0, tex.h - 1 do
		local row = if tex.tile then y // tile * across * 16 else 0
		for x = 0, w // 2 - 1 do
			local i = y * w // 2 + x
			local pair, base = buffer.readu8(raw, i), row + x * 2 // tile * 16
			buffer.writeu32(out, i * 8, colors[base + pair % 16 + 1])
			buffer.writeu32(out, i * 8 + 4, colors[base + pair // 16 + 1])
		end
	end
	return out
end

local function embedded(name: string): any
	local module = ReplicatedStorage.DBB.MeshData:FindFirstChild(name)
	if not module then
		return nil
	end
	local tex = (require :: any)(module)
	local image = AssetService:CreateEditableImage({ Size = Vector2.new(tex.w, tex.h) }) :: any
	image:WritePixelsBuffer(Vector2.zero, Vector2.new(tex.w, tex.h), LeafSkin.unpack(tex, EncodingService:Base64Decode(buffer.fromstring(tex.px))))
	return Content.fromObject(image) -- CreateSurfaceAppearanceAsync chỉ nhận EditableImage, không nhận bản đóng băng
end

-- Chuẩn bị một loại ảnh (yield). Gọi trước khi put. Trả về false nếu máy không dựng được.
function LeafSkin.load(name: string): boolean
	while loading[name] do
		task.wait()
	end
	if ready[name] == nil then
		loading[name] = true
		local info = SKINS[name]
		local ok, made = pcall(function()
			local skin = uploaded(name)
			if skin or not info.small then
				return skin or false
			end
			skin = AssetService:CreateSurfaceAppearanceAsync({ ColorMap = embedded(info.small :: string) })
			skin.AlphaMode = if info.cut then Enum.AlphaMode.Transparency else Enum.AlphaMode.Overlay
			return skin
		end)
		if not ok then
			warn("[DBB] LeafSkin không dựng được " .. name .. ": " .. tostring(made))
		end
		ready[name] = if ok then made else false
		loading[name] = nil
	end
	return ready[name] ~= false
end

-- Khoác ảnh lên mesh (đã load). tint nhân với màu ảnh. Không có ảnh thì trả về false: thẻ lá phải bị bỏ.
function LeafSkin.put(mesh: MeshPart, name: string, tint: Color3?): boolean
	local skin = ready[name]
	if not skin then
		return false
	end
	local copy = skin:Clone()
	if tint then
		copy.Color = tint
	end
	copy.Parent = mesh
	mesh.DoubleSided = SKINS[name].cut
	return true
end

return LeafSkin
