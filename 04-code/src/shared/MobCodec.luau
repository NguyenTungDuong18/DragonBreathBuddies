--!strict
-- MobCodec: nén vị trí quái thành buffer để gửi 10 lần mỗi giây. 9 byte mỗi con, sai số vị trí 1/16 stud, hướng 1,4 độ.
export type Entry = { n: number, x: number, y: number, z: number, yaw: number }

local MobCodec = {}

local SCALE = 16
local ENTRY = 9
local TAU = math.pi * 2

function MobCodec.encode(list: { Entry }): buffer
	local data = buffer.create(2 + #list * ENTRY)
	buffer.writeu16(data, 0, #list)
	for i, e in list do
		local at = 2 + (i - 1) * ENTRY
		buffer.writeu16(data, at, e.n)
		buffer.writei16(data, at + 2, math.clamp(math.round(e.x * SCALE), -32768, 32767))
		buffer.writei16(data, at + 4, math.clamp(math.round(e.y * SCALE), -32768, 32767))
		buffer.writei16(data, at + 6, math.clamp(math.round(e.z * SCALE), -32768, 32767))
		buffer.writeu8(data, at + 8, math.round((e.yaw % TAU) / TAU * 256) % 256)
	end
	return data
end

-- Dữ liệu hỏng hoặc ngắn thì trả danh sách rỗng, không báo lỗi
function MobCodec.decode(data: buffer): { Entry }
	local result: { Entry } = {}
	if buffer.len(data) < 2 then
		return result
	end
	local count = math.min(buffer.readu16(data, 0), (buffer.len(data) - 2) // ENTRY)
	for i = 1, count do
		local at = 2 + (i - 1) * ENTRY
		result[i] = {
			n = buffer.readu16(data, at),
			x = buffer.readi16(data, at + 2) / SCALE,
			y = buffer.readi16(data, at + 4) / SCALE,
			z = buffer.readi16(data, at + 6) / SCALE,
			yaw = buffer.readu8(data, at + 8) / 256 * TAU,
		}
	end
	return result
end

return MobCodec
