--!strict
-- BreathSync: khi cả hai trẻ cùng GIỮ nút, nhịp thổi có thể lệch mãi và không bao giờ hợp hơi.
-- Một trong hai máy sẽ chờ thêm một chút để bắt kịp nhịp của bạn.
local BreathSync = {}

-- Trả về số giây nên chờ trước lần thổi lặp lại kế tiếp (0 = thổi ngay).
function BreathSync.delay(now: number, partnerStart: number, cycle: number, window: number): number
	local elapsed = now - partnerStart
	if elapsed < 0 or elapsed > cycle + 0.5 then
		return 0 -- bạn không thổi đều nữa
	end
	local safe = window * 0.7 -- chừa chỗ cho trễ mạng
	local phase = elapsed % cycle
	if phase <= safe or phase >= cycle - safe then
		return 0
	end
	return cycle - safe * 0.4 - phase
end

return BreathSync
