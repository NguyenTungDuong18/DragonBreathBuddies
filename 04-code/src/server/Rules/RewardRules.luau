--!strict
-- RewardRules: ai được thưởng và được bao nhiêu. Mỗi người góp sức đều nhận ĐỦ phần, không chia.
local RewardRules = {}

-- lastActive[userId] = lần cuối người chơi có thao tác thật; nil = đã rời server hoặc là Bé Khói
function RewardRules.isEligible(userId: number, lastActive: { [number]: number }, now: number, idleSeconds: number): boolean
	local last = lastActive[userId]
	return last ~= nil and now - last < idleSeconds
end

-- Danh sách người được thưởng, đã bỏ người trùng, người đứng yên quá lâu và Bé Khói
function RewardRules.eligible(userIds: { number }, lastActive: { [number]: number }, now: number, idleSeconds: number): { number }
	local result: { number } = {}
	for _, userId in userIds do
		if not table.find(result, userId) and RewardRules.isEligible(userId, lastActive, now, idleSeconds) then
			table.insert(result, userId)
		end
	end
	return result
end

-- Giới hạn mỗi ngày. Trả về số thật sự được cộng, ngày đang đếm và tổng trong ngày.
function RewardRules.capDaily(gain: number, day: number, countedDay: number, counted: number, max: number): (number, number, number)
	if day ~= countedDay then
		counted = 0
	end
	local given = math.clamp(max - counted, 0, gain)
	return given, day, counted + given
end

return RewardRules
