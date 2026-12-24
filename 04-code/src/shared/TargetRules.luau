--!strict
-- TargetRules: chọn viên ngọc để thổi. Đang cưỡi thì ưu tiên viên ở phía trước mặt rồng,
-- hết viên phía trước mới lấy viên bên hông hay sau lưng, để hơi thở không bắn ngược.
local TargetRules = {}

export type Point = { x: number, z: number }
export type Candidate = { id: string, x: number, z: number, distance: number }

local FRONT = math.cos(math.rad(75)) -- nửa góc nhìn phía trước

local function inFront(from: Point, facing: Point, target: Candidate): boolean
	local dx, dz = target.x - from.x, target.z - from.z
	local length = math.sqrt(dx * dx + dz * dz)
	local look = math.sqrt(facing.x * facing.x + facing.z * facing.z)
	if length < 4 or look < 1e-3 then
		return true -- ngay dưới chân thì hướng nào cũng được
	end
	return (dx * facing.x + dz * facing.z) / (length * look) >= FRONT
end

-- candidates đã lọc còn sống và trong tầm. preferredId: viên bạn mình đang thổi, để dễ hợp hơi.
-- facing = nil khi đi bộ: rồng tự xoay người được nên không cần xét hướng.
function TargetRules.pick(candidates: { Candidate }, from: Point, facing: Point?, preferredId: string?): string?
	local best: Candidate? = nil
	local bestScore = math.huge
	for _, candidate in candidates do
		local score = candidate.distance
		if facing and not inFront(from, facing, candidate) then
			score += 1e6
		end
		if candidate.id == preferredId then
			score -= 1e4 -- hơn mọi viên cùng phía, nhưng không kéo được viên sau lưng lên trước
		end
		if score < bestScore then
			best, bestScore = candidate, score
		end
	end
	return if best then best.id else nil
end

return TargetRules
