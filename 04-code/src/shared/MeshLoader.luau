--!strict
-- Dựng MeshPart từ dữ liệu do art/lib/meshpack.py xuất ra. Không cần tải asset lên Roblox.
local LruCache = require(script.Parent.LruCache)
-- Dịch vụ lấy muộn (lúc dựng thật) để module nạp được cả ngoài Roblox khi kiểm thử hàm thuần
local function service(name: string): any
	return game:GetService(name)
end

export type Packed = {
	scale: number,
	vertices: number,
	triangles: number,
	pos: string,
	nrm: string,
	col: string,
	tri: string,
	uv: string?,
	bi: string?,
	bw: string?,
	zip: boolean?, -- các chuỗi nén zstd và uv là u16/32768 (art/lib/meshzip.py)
}
export type BoneInfo = { name: string, parent: number, pos: { number } }
export type Data = { mesh: Packed, outline: Packed?, bones: { BoneInfo }? }

local MeshLoader = {}
type Entry = { content: Content, center: Vector3 }
-- Đổi màu theo loài: key phân biệt bộ nhớ đệm, recolor nhận màu gốc của đỉnh và trả về màu mới
export type Look = { key: string, recolor: (Color3) -> Color3 }
local cache: { [any]: Entry } = {} -- mesh màu gốc: ít loại nên giữ luôn
-- Mesh đổi màu theo loài: chỉ giữ 14 bản dùng gần nhất (7 con rồng, mỗi con có thân và viền). MeshPart đang hiện
-- tự giữ mesh của nó, nên bỏ khỏi đây chỉ có nghĩa là lần sau phải dựng lại.
local recent = (LruCache.new(14) :: any) :: LruCache.LruCache<Entry>
local packedIds: { [any]: number } = {}
local nextPackedId = 0

local function decode(text: string, zip: boolean?): buffer
	local coding = service("EncodingService")
	local raw = coding:Base64Decode(buffer.fromstring(text))
	return if zip then coding:DecompressBuffer(raw, Enum.CompressionAlgorithm.Zstd) else raw
end

-- Hộp bao của các đỉnh (tọa độ gốc trong file mesh). decodeFn: chuỗi base64 -> buffer, mặc định là của Roblox.
function MeshLoader.bounds(packed: Packed, decodeFn: ((string) -> buffer)?): (Vector3, Vector3)
	local pos = if decodeFn then decodeFn(packed.pos) else decode(packed.pos, packed.zip)
	local s = packed.scale
	local low: any = Vector3.new(math.huge, math.huge, math.huge)
	local high: any = -low
	for i = 0, packed.vertices - 1 do
		local point = Vector3.new(buffer.readi16(pos, i * 6) * s, buffer.readi16(pos, i * 6 + 2) * s, buffer.readi16(pos, i * 6 + 4) * s)
		low = low:Min(point)
		high = high:Max(point)
	end
	return low, high
end

-- QUY LUẬT ĐÃ ĐO TRONG STUDIO: MeshPart dựng từ EditableMesh được vẽ đỉnh đúng tọa độ trong mesh quanh CFrame (engine KHÔNG
-- dời về tâm hộp bao); riêng mesh có xương thì xương Root (đã trừ tâm) bù lại. Vì vậy mesh KHÔNG xương phải được trừ tâm hộp bao
-- khỏi mọi đỉnh lúc dựng; PivotOffset = -tâm khi đó mới cho PivotTo(cf) đặt đúng gốc (0,0,0) của model vào cf.
-- Trả về phần phải trừ khỏi mọi đỉnh.
function MeshLoader.vertexShift(packed: Packed, hasBones: boolean, decodeFn: ((string) -> buffer)?): Vector3
	if hasBones then
		return Vector3.zero
	end
	local low, high = MeshLoader.bounds(packed, decodeFn)
	return low:Lerp(high, 0.5)
end

local function buildMesh(packed: Packed, bones: { BoneInfo }?, look: Look?): (EditableMesh, Vector3)
	local mesh = service("AssetService"):CreateEditableMesh()
	assert(mesh, "Không tạo được EditableMesh: hết hạn mức bộ nhớ, hoặc chưa bật Allow Mesh / Image APIs")
	local zip = packed.zip
	local pos, nrm, col, tri = decode(packed.pos, zip), decode(packed.nrm, zip), decode(packed.col, zip), decode(packed.tri, zip)
	local uv = if packed.uv then decode(packed.uv, zip) else nil
	local boneIds: { number } = {}
	if bones then
		for i, bone in bones do
			boneIds[i] = mesh:AddBone({
				Name = bone.name,
				ParentId = if bone.parent > 0 then boneIds[bone.parent] else nil,
				CFrame = CFrame.new(bone.pos[1], bone.pos[2], bone.pos[3]),
				Virtual = false,
			})
		end
	end
	local bi = if packed.bi then decode(packed.bi, zip) else nil
	local bw = if packed.bw then decode(packed.bw, zip) else nil
	local n = packed.vertices
	local v, nn, cc, uu = table.create(n, 0), table.create(n, 0), table.create(n, 0), table.create(n, 0)
	local s = packed.scale
	local low: any = Vector3.new(math.huge, math.huge, math.huge)
	local high: any = -low
	local shift = MeshLoader.vertexShift(packed, bones ~= nil)
	-- Model chỉ có vài chục màu phẳng nên nhớ kết quả đổi màu theo từng màu
	local recolored: { [number]: Color3 } = {}
	local function colorAt(i: number): Color3
		local r, g, b = buffer.readu8(col, i * 4), buffer.readu8(col, i * 4 + 1), buffer.readu8(col, i * 4 + 2)
		if not look then
			return Color3.fromRGB(r, g, b)
		end
		local id = r * 65536 + g * 256 + b
		local color = recolored[id]
		if not color then
			color = look.recolor(Color3.fromRGB(r, g, b))
			recolored[id] = color
		end
		return color
	end
	for i = 0, n - 1 do
		local point =
			Vector3.new(buffer.readi16(pos, i * 6) * s, buffer.readi16(pos, i * 6 + 2) * s, buffer.readi16(pos, i * 6 + 4) * s)
		low = low:Min(point)
		high = high:Max(point)
		v[i + 1] = mesh:AddVertex(point - shift)
		nn[i + 1] = mesh:AddNormal(
			Vector3.new(buffer.readi8(nrm, i * 3), buffer.readi8(nrm, i * 3 + 1), buffer.readi8(nrm, i * 3 + 2)).Unit
		)
		cc[i + 1] = mesh:AddColor(
			colorAt(i),
			buffer.readu8(col, i * 4 + 3) / 255
		)
		if uv then
			uu[i + 1] = mesh:AddUV(
				if zip
					then Vector2.new(buffer.readu16(uv, i * 4), buffer.readu16(uv, i * 4 + 2)) / 32768
					else Vector2.new(buffer.readf32(uv, i * 8), buffer.readf32(uv, i * 8 + 4))
			)
		end
		if bi and bw then
			local ids, weights = {}, {}
			for j = 0, 3 do
				local w = buffer.readu8(bw, i * 4 + j)
				if w > 0 then
					table.insert(ids, boneIds[buffer.readu8(bi, i * 4 + j) + 1])
					table.insert(weights, w / 255)
				end
			end
			mesh:SetVertexBones(v[i + 1], ids)
			mesh:SetVertexBoneWeights(v[i + 1], weights)
		end
	end
	for t = 0, packed.triangles - 1 do
		local a = buffer.readu16(tri, t * 6) + 1
		local b = buffer.readu16(tri, t * 6 + 2) + 1
		local c = buffer.readu16(tri, t * 6 + 4) + 1
		local face = mesh:AddTriangle(v[a], v[b], v[c])
		mesh:SetFaceNormals(face, { nn[a], nn[b], nn[c] })
		mesh:SetFaceColors(face, { cc[a], cc[b], cc[c] })
		if uv then
			mesh:SetFaceUVs(face, { uu[a], uu[b], uu[c] })
		end
	end
	return mesh, low:Lerp(high, 0.5)
end

-- Đã thử trong Studio: Roblox không tự sinh Bone, và gốc của MeshPart là tâm hộp bao,
-- nên phải tạo Bone bằng tay và trừ đi tâm đó.
local function addBones(meshPart: MeshPart, bones: { BoneInfo }, center: Vector3)
	local made: { Bone } = {}
	for i, info in bones do
		local position = Vector3.new(info.pos[1], info.pos[2], info.pos[3])
		local bone = Instance.new("Bone")
		bone.Name = info.name
		if info.parent > 0 then
			local parent = bones[info.parent].pos
			bone.CFrame = CFrame.new(position - Vector3.new(parent[1], parent[2], parent[3]))
			bone.Parent = made[info.parent]
		else
			bone.CFrame = CFrame.new(position - center)
			bone.Parent = meshPart
		end
		made[i] = bone
	end
end

-- Client có hạn mức nhỏ cho EditableMesh, nên dựng lần lượt từng mesh, "đóng băng" thành content rồi xóa bản nháp.
local busy = false
local function getEntry(packed: Packed, bones: { BoneInfo }?, look: Look?): Entry
	local id = packedIds[packed]
	if not id then
		nextPackedId += 1
		id = nextPackedId
		packedIds[packed] = id
	end
	local key = if look then `{id}/{look.key}` else ""
	local function find(): Entry?
		return if look then recent:Get(key) else cache[packed]
	end
	while busy and not find() do
		task.wait()
	end
	local ready = find()
	if ready then
		return ready
	end
	busy = true
	local ok, result = pcall(function()
		local mesh, center = buildMesh(packed, bones, look)
		local content = Content.fromObject(mesh)
		local frozenOk, status, frozen = pcall(function()
			return service("AssetService"):CreateDataModelContentAsync(content)
		end)
		if frozenOk and status == Enum.CreateContentResult.Success then
			mesh:Destroy()
			content = frozen
		else
			warn("[DBB] Không đóng băng được mesh:", status)
		end
		return { content = content, center = center }
	end)
	busy = false
	if not ok then
		error(result, 2)
	end
	if look then
		recent:Put(key, result)
	else
		cache[packed] = result
	end
	return result
end

-- Trả về MeshPart mới (Anchored, không va chạm). part = "mesh" | "outline".
-- PivotTo(cf) đặt đúng gốc tọa độ (0,0,0) của model Blender vào cf, cả mesh có và không xương, cả sau khi đổi Size hay Clone
-- (đỉnh nằm quanh tâm MeshPart, PivotOffset = -tâm). Tâm hộp bao (tọa độ gốc) nằm ở attribute "Center".
-- Nếu có xương thì các Bone đã được tạo sẵn; xoay bằng bone.Transform.
-- look: đổi màu theo loài rồng, bỏ trống = màu gốc.
function MeshLoader.create(data: Data, part: string?, look: Look?): MeshPart
	local packed = (data :: any)[part or "mesh"] :: Packed
	local entry = getEntry(packed, data.bones, look)
	local meshPart = service("AssetService"):CreateMeshPartAsync(entry.content, {
		CollisionFidelity = Enum.CollisionFidelity.Box,
		RenderFidelity = Enum.RenderFidelity.Precise,
	})
	meshPart.PivotOffset = CFrame.new(-(entry.center :: any))
	meshPart:SetAttribute("Center", entry.center)
	if data.bones then
		addBones(meshPart, data.bones, entry.center)
	end
	meshPart.Anchored = true
	meshPart.CanCollide = false
	meshPart.CanQuery = false
	meshPart.CanTouch = false
	meshPart.CastShadow = part ~= "outline"
	meshPart.Material = Enum.Material.SmoothPlastic
	meshPart.Color = Color3.new(1, 1, 1)
	return meshPart
end

return MeshLoader
