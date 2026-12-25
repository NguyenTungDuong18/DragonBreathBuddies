--!strict
-- LeafSkin: khoác ảnh lên MeshPart bằng SurfaceAppearance: lá, vỏ cây, cỏ, ngói, gỗ, đá, mặt trống đồng.
-- Ưu tiên ảnh đã tải lên Roblox (ImageIds). Chưa có mã hoặc tải hỏng thì dựng từ bản nhỏ nhúng trong MeshData (do art/bamboo/paint_tex.py và art/world/paint_scene.py ghi).
-- CHÚ Ý: SurfaceAppearance có ColorMap thì màu đỉnh của mesh mất hẳn (đo trong Studio), nên mesh tô màu đỉnh chỉ được khoác NormalMap.
local AssetService = game:GetService("AssetService")
local ContentProvider = game:GetService("ContentProvider")
local EncodingService = game:GetService("EncodingService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ImageIds: { [string]: string } = require(script.Parent.Parent.ImageIds)

local LeafSkin = {}

-- color, normal: khóa trong ImageIds; small, smallNormal: module dự phòng trong MeshData; cut: ảnh có nền trong
type Info = { color: string?, small: string?, normal: string?, smallNormal: string?, cut: boolean }
local SKINS: { [string]: Info } = {
	TreeLeaf = { color = "TreeLeaf", small = "TexTree", cut = true },
	SceneTrim = { normal = "SceneTrimN", cut = false },
	DrumFace = { color = "DrumFace", normal = "DrumFaceN", cut = false },
	BambooAtlas = { color = "BambooAtlas", small = "TexBamboo", normal = "BambooAtlasN", smallNormal = "TexBambooN", cut = true },
}
LeafSkin.SKINS = SKINS
local ready: { [string]: SurfaceAppearance | false } = {}
local loading: { [string]: boolean } = {}

local function uploaded(key: string?): string?
	local id = if key then ImageIds[key] else nil
	if not id or id == "" then
		return nil
	end
	local uri = if id:match("^%d+$") then "rbxassetid://" .. id else id
	local good = false
	pcall(function()
		(ContentProvider :: any):PreloadAsync({ uri }, function(_, status)
			good = status == Enum.AssetFetchStatus.Success
		end)
	end)
	return if good then uri else nil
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
			local color = uploaded(info.color)
			local skin: any
			if color or not info.small then
				skin = Instance.new("SurfaceAppearance") -- mã đã tải: gán thẳng, không tốn bộ nhớ ảnh
				local any = false
				for map, uri in { ColorMap = color, NormalMap = uploaded(info.normal) } do
					skin[map] = uri
					any = true
				end
				if not any or (info.color and not color) then
					return false -- chưa có ảnh: mesh giữ màu đỉnh
				end
			else
				skin = AssetService:CreateSurfaceAppearanceAsync({ ColorMap = embedded(info.small :: string), NormalMap = if info.smallNormal then embedded(info.smallNormal) else nil })
			end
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
