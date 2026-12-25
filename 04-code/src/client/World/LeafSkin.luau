--!strict
-- LeafSkin: khoác ảnh lên MeshPart bằng SurfaceAppearance: lá, vỏ cây, cỏ, ngói, gỗ, đá, mặt trống đồng.
-- Ưu tiên ảnh đã tải lên Roblox (ImageIds). Chưa có mã hoặc tải hỏng thì dựng từ bản nhỏ nhúng trong MeshData (do art/bamboo/paint_tex.py và art/world/paint_scene.py ghi).
-- CHÚ Ý: SurfaceAppearance có ColorMap thì màu đỉnh của mesh mất hẳn (đo trong Studio), nên mesh tô màu đỉnh chỉ được khoác NormalMap, RoughnessMap.
local AssetService = game:GetService("AssetService")
local ContentProvider = game:GetService("ContentProvider")
local EncodingService = game:GetService("EncodingService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ImageIds: { [string]: string } = require(script.Parent.Parent.ImageIds)

local LeafSkin = {}

-- color, normal, rough, metal: khóa trong ImageIds; small: module dự phòng của ảnh màu; cut: ảnh có nền trong
type Info = { color: string?, small: string?, normal: string?, rough: string?, metal: string?, cut: boolean }
local SKINS: { [string]: Info } = {
	BambooLeaf = { color = "BambooLeaf", small = "TexLeaf", cut = true },
	TreeLeaf = { color = "TreeLeaf", small = "TexTree", cut = true },
	SceneTrim = { normal = "SceneTrimN", rough = "SceneTrimR", cut = false },
	DrumFace = { color = "DrumFace", normal = "DrumFaceN", rough = "DrumFaceR", metal = "DrumFaceM", cut = false },
	BambooBark = { color = "BambooBark", small = "TexBark", normal = "BambooBarkN", cut = false },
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

-- Bản nhúng: 15 màu và một ô trong suốt, mỗi byte hai điểm ảnh
function LeafSkin.unpack(tex: { w: number, h: number, pal: string, px: string }, raw: buffer): buffer
	local colors: { number } = table.create(16, 0)
	for i = 0, 14 do
		local r, g, b = tonumber(tex.pal:sub(i * 6 + 1, i * 6 + 2), 16), tonumber(tex.pal:sub(i * 6 + 3, i * 6 + 4), 16), tonumber(tex.pal:sub(i * 6 + 5, i * 6 + 6), 16)
		colors[i + 1] = (r :: number) + (g :: number) * 256 + (b :: number) * 65536 + 0xFF000000
	end
	colors[16] = 0x003A5A3A -- trong suốt, nền xanh sẫm để mép lá không viền sáng
	local out = buffer.create(tex.w * tex.h * 4)
	for i = 0, tex.w * tex.h / 2 - 1 do
		local pair = buffer.readu8(raw, i)
		buffer.writeu32(out, i * 8, colors[pair % 16 + 1])
		buffer.writeu32(out, i * 8 + 4, colors[pair // 16 + 1])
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
				for map, uri in { ColorMap = color, NormalMap = uploaded(info.normal), RoughnessMap = uploaded(info.rough), MetalnessMap = uploaded(info.metal) } do
					skin[map] = uri
					any = true
				end
				if not any or (info.color and not color) then
					return false -- chưa có ảnh: mesh giữ màu đỉnh
				end
			else
				skin = AssetService:CreateSurfaceAppearanceAsync({ ColorMap = embedded(info.small :: string) })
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

-- Khoác ảnh lên mesh (đã load). tint nhân với màu ảnh. Không có ảnh thì trả về false: thẻ lá phải bị bỏ, thân cây vẫn dùng màu đỉnh.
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
