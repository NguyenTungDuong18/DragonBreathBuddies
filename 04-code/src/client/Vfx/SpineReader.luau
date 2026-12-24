--!strict
-- SpineReader: đọc tư thế rồng thật (GetSpine, GetAnchor...) vào bảng số của AuraChoreo.
-- Rồng thiếu hàm (bản tạm, bản cũ) thì suy ra một sống lưng thẳng từ GetSeat/GetMouth, không bao giờ lỗi.
local AuraChoreo = require(script.Parent.AuraChoreo)

local SpineReader = {}

export type Reader = { body: AuraChoreo.Body, read: (self: Reader) -> boolean }
local PAWS = { "PawFL", "PawFR", "PawBL", "PawBR" }

local function store(into: { number }, cf: CFrame, radius: number)
	local x, y, z, r00, r01, r02, r10, r11, r12, r20, r21, r22 = cf:GetComponents()
	into[1], into[2], into[3] = x, y, z
	into[4], into[5], into[6] = r00, r10, r20
	into[7], into[8], into[9] = r01, r11, r21
	into[10], into[11], into[12] = -r02, -r12, -r22
	into[13] = radius
end

function SpineReader.new(dragon: any, samples: number, wantPaws: boolean): Reader
	local body = AuraChoreo.newBody(samples)
	local hasSpine = type(dragon.GetSpine) == "function"
	local hasSeat = type(dragon.GetSeat) == "function"
	local hasAnchor = type(dragon.GetAnchor) == "function"
	body.hasPaws = wantPaws and hasAnchor
	local frames = 0
	local seatGoal = body.seat
	local self = {} :: any
	self.body = body

	local function readAll()
		if hasSpine then
			for k = 1, samples do
				local cf, radius = dragon:GetSpine((k - 1) / (samples - 1))
				store(body.P[k], cf, radius)
			end
		else
			-- dự phòng: đường thẳng từ miệng qua yên về sau, dài 12 stud
			local mouth: CFrame = dragon:GetMouth()
			local seat: CFrame = if hasSeat then (dragon :: any):GetSeat() * CFrame.new(0, -2.6, 0) else mouth * CFrame.new(0, -1, 3)
			for k = 1, samples do
				local u = (k - 1) / (samples - 1)
				local back = 9 * math.max(0, u - 0.3)
				local position = if u < 0.3 then (mouth:Lerp(seat, u / 0.3)).Position else (seat * CFrame.new(0, 0, back)).Position
				store(body.P[k], CFrame.lookAlong(position, seat.LookVector), 0.9 * (1 - 0.75 * u))
			end
		end
		if hasAnchor then
			store(body.head, dragon:GetAnchor("Head"), 0)
			if body.hasPaws then
				for i, name in PAWS do
					local p = dragon:GetAnchor(name).Position
					local into = body.paws[i]
					into[1], into[2], into[3] = p.X, p.Y, p.Z
				end
			end
		else
			for i = 1, 12 do
				body.head[i] = body.P[1][i]
			end
		end
		-- chỗ yên trên thân: tìm lại mỗi nửa giây là đủ
		if frames % 30 == 0 and hasSeat then
			local p = dragon:GetSeat().Position
			local best, at = math.huge, body.seat
			for k = 1, samples do
				local s = body.P[k]
				local d = (s[1] - p.X) ^ 2 + (s[2] - p.Y) ^ 2 + (s[3] - p.Z) ^ 2
				if d < best then
					best, at = d, (k - 1) / (samples - 1)
				end
			end
			seatGoal = math.clamp(at, 0.12, 0.6)
			if frames == 0 then
				body.seat = seatGoal
			end
		end
		body.seat += (seatGoal - body.seat) * 0.05 -- trượt êm, không nhảy theo bậc mẫu
		frames += 1
	end

	-- false nếu rồng đã bị huỷ hoặc trả về số hỏng
	function self.read(_self: Reader): boolean
		local ok = pcall(readAll)
		return ok and body.P[1][1] == body.P[1][1]
	end
	return self :: Reader
end

return SpineReader
