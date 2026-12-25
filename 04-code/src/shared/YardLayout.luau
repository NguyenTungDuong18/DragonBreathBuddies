--!strict
-- YardLayout: số thuần của sảnh Trống Đồng và cầu ra chuồng, server (khối) và client (mesh) cùng đọc. Bố cục trong chuồng ở WorldLayout.NestPlan.
local WorldLayout = if game
	then require(game:GetService("ReplicatedStorage").DBB.WorldLayout)
	else (require :: any)("./WorldLayout")

local YardLayout = {}

-- Bốn đôi cột đình nhìn vào giữa trống, chừa trống bốn hướng Bắc, Nam, Đông, Tây
YardLayout.Portal = {
	radius = 65,
	halfSpan = 12.35, -- từ giữa đôi tới tâm cột
	columnRadius = 1.9,
	beamY = 24, -- mặt dưới xà, tính từ mặt sân
	beamHalf = 21,
	scrollX = 17.2, -- câu đối treo ở đầu xà đua ra ngoài
	anglesDeg = { 45, 135, 225, 315 }, -- từ +Z sang +X; 225 là phía Chùa Trứng
	couplets = { -- { vế phải, vế trái }, mỗi tiếng một dòng
		{ "NÚI CAO SINH KHÍ LỚN", "BIỂN RỘNG CHỨA LÒNG TRONG" },
		{ "MÂY LÀNH CHE BẾN NƯỚC", "GIÓ MÁT THỔI SÂN ĐÌNH" },
		{ "TRỨNG ẤM NUÔI TÌNH BẠN", "LỬA HỒNG GIỮ NGHĨA XƯA" },
		{ "TRỐNG ĐỒNG VANG BỐN CÕI", "RỒNG VIỆT LƯỢN CHÍN TẦNG" },
	},
}
-- Ba bệ trứng, tọa độ cục bộ của Chùa Trứng (+Z ra giữa sân): Đồng, Bạc hai bên chân cầu thang, Vàng trong chùa
YardLayout.EggStands = { Bronze = { -8.2, 1.1, 13.5 }, Silver = { 8.2, 1.1, 13.5 }, Gold = { 0, 10.5, -1 } } :: { [string]: { number } }
YardLayout.ShrineFloor = 10.5
-- Cổng tre đi Bìa Rừng, trong tầm mắt người vừa vào game
YardLayout.ForestGate = { x = 33, z = -74, target = "BiaRung" }
YardLayout.IsleGate = { x = -33, z = -74 } -- cổng đối xứng: mở bản đồ đi các đảo khác

-- Cầu ra chuồng chia nhịp khoảng 12 stud. left, right: có lan can bên đó không (chỗ cầu khác rẽ vào thì bỏ).
-- Nhịp nhìn dọc +Z từ chân cầu tới đảo; right là phía +X cục bộ.
export type Span = { x: number, z: number, yaw: number, length: number, left: boolean, right: boolean }
function YardLayout.spans(index: number): { Span }
	local b = WorldLayout.NestBridges[index]
	local dx, dz = (b.bx - b.ax) / b.length, (b.bz - b.az) / b.length
	local yaw = math.atan2(dx, dz)
	local from = if b.from then WorldLayout.NestWalk.width / 2 - 1 else 0 -- cầu nhánh bắt đầu từ mép cầu chính
	local n = math.max(1, math.floor((b.length - from) / 12 + 0.5))
	local long = (b.length - from) / n
	local list: { Span } = {}
	for i = 1, n do
		local mid = from + (i - 0.5) * long
		local span: Span = { x = b.ax + dx * mid, z = b.az + dz * mid, yaw = yaw, length = long, left = true, right = true }
		for _, c in WorldLayout.NestBridges do
			if c.from == index then
				local along = (c.ax - b.ax) * dx + (c.az - b.az) * dz
				if math.abs(along - mid) < long / 2 + 5 then
					-- +X cục bộ là (cos yaw, -sin yaw) = (dz, -dx)
					if (c.bx - c.ax) * dz - (c.bz - c.az) * dx > 0 then
						span.right = false
					else
						span.left = false
					end
				end
			end
		end
		table.insert(list, span)
	end
	return list
end

return YardLayout
