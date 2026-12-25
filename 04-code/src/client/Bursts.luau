--!strict
-- Bursts: các mảnh hiệu ứng nhỏ dùng lại: mảnh văng, vòng lan, tia lấp lánh.

local Bursts = {}

function Bursts.block(name: string, size: Vector3, color: Color3): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.Color = color
	p.Material = Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	return p
end

-- Hiệu ứng nhỏ chạy bằng hạt của Soft: chọn bộ màu có sẵn gần nhất với màu được đưa
local soft_: any = nil -- nạp muộn: thiếu thư mục Vfx thì mọi hàm dưới đây không làm gì, game vẫn chạy
local function spray(color: Color3, draw: (any, string) -> ())
	if soft_ == nil then
		local vfx = script.Parent:FindFirstChild("Vfx")
		local ok, loaded = pcall(function()
			return (require :: any)((vfx :: any).Soft)
		end)
		soft_ = if ok then loaded else false
	end
	local Soft = soft_
	if not Soft then
		return
	end
	local best, hue = math.huge, "Common"
	for name: string, colors: { Color3 } in Soft.HUE do
		local c = colors[2]
		local d = (c.R - color.R) ^ 2 + (c.G - color.G) ^ 2 + (c.B - color.B) ^ 2
		if d < best then
			best, hue = d, name
		end
	end
	local soft = Soft.open(1, false)
	draw(soft, hue)
	soft.close() -- hạt đang bay tự tan
end

-- Tia sáng nhỏ bắn tung ra rồi rơi xuống
function Bursts.shards(position: Vector3, colors: { Color3 }, count: number, speed: number)
	spray(colors[1], function(soft, hue)
		soft.emit(hue .. "Mote", position, Vector3.yAxis, count * 2, speed * 1.8, 70, 1.5, true)
	end)
end

-- Vòng khí lan ra trên mặt đất (hạt tự lan trong nửa giây, _seconds giữ cho nơi gọi cũ)
function Bursts.ring(position: Vector3, color: Color3, radius: number, _seconds: number)
	spray(color, function(soft, hue)
		soft.emit(hue .. "GroundRing", position, Vector3.yAxis, 1, 0.1, 0, radius / 0.84, true)
	end)
end

function Bursts.sparkle(position: Vector3, color: Color3, count: number, speed: number)
	spray(color, function(soft, hue)
		soft.emit(hue .. "Mote", position, Vector3.yAxis, count, speed, 180, 1.4, true)
		soft.emit(hue .. "Halo", position, Vector3.yAxis, 1, 0.5, 90, 0.8, true)
	end)
end

return Bursts
