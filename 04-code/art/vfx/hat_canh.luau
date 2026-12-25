-- Kịch bản xem trước cho hat_sim. Mỗi hàm nhận (fake, tham số, rồng) và trả về hàm chạy mỗi khung (hoặc nil).
local M = {}
local function dragonAt(fake, actors, element, look, speed)
	local d = require("./realdragon").new(element, look)
	table.insert(actors, { dragon = d, mesh = `Dragon{look or "Adult"}{element}` })
	return d
end
function M.breath(fake, o, actors)
	local CFrame, Vector3 = fake.roblox.CFrame, fake.roblox.Vector3
	local e = o.e or "Fire"
	local d = dragonAt(fake, actors, e, o.look)
	for _ = 1, 40 do d:step(1 / 60, 0, false, false, CFrame.new()) end
	local handle, from, stop = nil, o.from or 0.05, o.stop or 2.5
	local aim = Vector3.new(o.x or 0, o.y or 2.5, -(o.z or 32))
	return function(t, dt)
		d:step(dt, 0, false, t > from and t < stop, CFrame.new())
		if t >= from and not handle then
			handle = fake.load("Breath").start(e, function() return d:GetMouth() end, function() return aim + Vector3.new((o.sway or 0) * math.sin(3 * t), 0, 0) end, o.q or "High", false, function() return o.k or 1.5 end)
		elseif t >= stop and handle and handle ~= true then
			handle:Stop()
			handle = true
		end
	end
end
return M
