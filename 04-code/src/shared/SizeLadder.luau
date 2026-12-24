--!strict
-- SizeLadder: làm tròn hệ số phóng về các nấc cố định, mỗi nấc cách nhau 4%.
-- Lý do: mỗi cỡ mới của một MeshPart bắt Roblox dựng và giữ thêm một bản hình khối. Đổi cỡ mượt mỗi khung hình thì
-- số bản tăng mãi và game lag dần theo thời gian chơi. Dùng nấc thì số cỡ khác nhau luôn có hạn.
local SizeLadder = {}

SizeLadder.STEP = 1.04
local LOG = math.log(SizeLadder.STEP)

function SizeLadder.snap(factor: number): number
	if factor <= 0.03 then
		return 0.03
	end
	return math.exp(math.floor(math.log(factor) / LOG + 0.5) * LOG)
end

return SizeLadder
