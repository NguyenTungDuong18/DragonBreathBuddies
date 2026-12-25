--!strict
--!native
-- BossMesh: giải nén mesh của Mộc Tinh và đồ đi kèm (art/boss/build_boss.py, squeeze) về đúng dạng MeshLoader đọc, phóng to theo `size`.
-- Thứ tự khối, mỗi cột là hiệu với đỉnh trước: tam giác, vị trí, pháp tuyến, màu, uv, xương, trọng số. Số 16 bit tách byte thấp rồi byte cao.
local EncodingService = game:GetService("EncodingService") :: any

local BossMesh = {}
local opened: { [any]: any } = {} -- MeshLoader nhớ mesh theo bảng, nên mỗi lớp chỉ mở một lần
local band = bit32.band

local function text(data: buffer): string
	return buffer.tostring(EncodingService:Base64Encode(data))
end

local function unzip(z: any, size: number): any
	local src: buffer = EncodingService:DecompressBuffer(EncodingService:Base64Decode(buffer.fromstring(z.zip)), Enum.CompressionAlgorithm.Zstd)
	local n: number, corners: number, at = z.vertices, z.triangles * 3, 0
	local function thin(out: buffer, stride: number, columns: number)
		for c = 0, columns - 1 do
			local value = 0
			for i = 0, n - 1 do
				value = band(value + buffer.readu8(src, at + i), 255)
				buffer.writeu8(out, i * stride + c, value)
			end
			at += n
		end
		return out
	end
	local function wide(columns: number, write: (index: number, column: number, value: number) -> ())
		for c = 0, columns - 1 do
			local value = 0
			for i = 0, n - 1 do
				value = band(value + buffer.readu8(src, at + i) + 256 * buffer.readu8(src, at + columns * n + i), 65535)
				write(i, c, value)
			end
			at += n
		end
		at += columns * n
	end
	local tri, top = buffer.create(corners * 2), 0
	for i = 0, corners - 1 do
		local back = buffer.readu8(src, i) + 256 * buffer.readu8(src, corners + i)
		buffer.writeu16(tri, i * 2, top - back)
		if back == 0 then
			top += 1
		end
	end
	at = corners * 2
	local pos = buffer.create(n * 6)
	wide(3, function(i, c, value)
		buffer.writeu16(pos, i * 6 + c * 2, value)
	end)
	local out: any = { scale = z.scale * size, vertices = n, triangles = z.triangles, tri = text(tri), pos = text(pos) }
	out.nrm = text(thin(buffer.create(n * 3), 3, 3))
	local col = buffer.create(n * 4)
	buffer.fill(col, 0, 255)
	out.col = text(thin(col, 4, 3))
	if z.uvs then
		local uv = buffer.create(n * 8)
		wide(2, function(i, c, value)
			buffer.writef32(uv, i * 8 + c * 4, value / 65535)
		end)
		out.uv = text(uv)
	end
	if z.bones then
		out.bi = text(thin(buffer.create(n * 4), 4, 4))
		out.bw = text(thin(buffer.create(n * 4), 4, 4))
	end
	return out
end

function BossMesh.open(layer: any, size: number): any
	local done = opened[layer]
	if not done then
		local bones: any = nil
		if layer.bones then
			bones = {}
			for i, b in layer.bones do
				bones[i] = { name = b.name, parent = b.parent, pos = { b.pos[1] * size, b.pos[2] * size, b.pos[3] * size } }
			end
		end
		done = { mesh = unzip(layer.mesh, size), bones = bones }
		opened[layer] = done
	end
	return done
end

return BossMesh
