-- Rồng Trưởng thành giả đúng giao diện CONTRACT, dùng khi chưa có AdultAnimator thật.
-- Sống lưng nghỉ lấy từ bản phác thảo (nếu có), chuyển động: đứng, chạy, bay thẳng/lượn, phun hơi.
local roblox = require("@lune/roblox")
local CFrame, Vector3 = roblox.CFrame, roblox.Vector3
local sin, cos, pi = math.sin, math.cos, math.pi
-- (y, z) theo u, dạng gọn của phác thảo: đầu cao 11 stud, thân thấp, đuôi lượn
local REST = { { 0, 11.1, -5.7 }, { .1, 8.0, -4.6 }, { .2, 5.0, -3.3 }, { .28, 4.3, -.4 }, { .38, 4.7, 3.3 }, { .5, 3.9, 7.7 }, { .62, 2.4, 11.6 }, { .74, 3.9, 15.6 }, { .86, 3.2, 19.7 }, { .94, 5.4, 22.0 }, { 1, 7.4, 23.0 } }
local function smooth(t, a, b)
	local v = math.clamp((t - a) / (b - a), 0, 1)
	return v * v * (3 - 2 * v)
end
local function restAt(rest, u)
	for i = 2, #rest do
		local p, q = rest[i - 1], rest[i]
		if u <= q[1] then
			local f = (u - p[1]) / (q[1] - p[1])
			return p[2] + (q[2] - p[2]) * f, p[3] + (q[3] - p[3]) * f, (p[4] or 0) + ((q[4] or 0) - (p[4] or 0)) * f
		end
	end
	local q = rest[#rest]
	return q[2], q[3], q[4] or 0
end
local Fake = {}
function Fake.new(rest)
	local d = { rest = rest or REST, t = 0, cf = CFrame.new(), speed = 0, fly = 0, wave = 0, breathing = false, stride = 0 }
	-- vị trí thô (hệ thân) tại u
	local function raw(u)
		local y, z, x = restAt(d.rest, u)
		local fy = 6.0 + 2.6 * smooth(u, .32, 0) -- bay: thân duỗi, đầu hơi ngẩng
		local fz = -11 + 34 * u
		local k = d.fly
		local wag = (0.10 + 0.9 * math.min(1, d.speed / 16)) * smooth(u, .3, 1)
		local gx = x * (1 - 0.7 * math.min(1, d.speed / 10)) + 1.5 * wag * sin(d.wave - 7 * u) + 0.25 * sin(d.t * 1.1 - 3 * u) * smooth(u, .4, 1)
		local gy = y + 0.12 * sin(d.t * 1.7 - 2 * u) + 0.35 * math.min(1, d.speed / 12) * sin(2 * d.wave - 5 * u)
		local ax = (0.4 + 1.5 * u) * sin(d.wave - 6.5 * u)
		local ay = fy + (0.3 + 1.2 * u) * sin(d.wave * .8 - 5.2 * u + 1)
		return Vector3.new(gx + (ax - gx) * k, gy + (ay - gy) * k, z + (fz - z) * k)
	end
	local cache, stamp = {}, -1
	function d:frameAt(u)
		if stamp ~= d.t then
			cache, stamp = {}, d.t
		end
		local key = math.floor(u * 240 + .5)
		if not cache[key] then
			local p = raw(u)
			local a, b = raw(math.max(0, u - .02)), raw(math.min(1, u + .02))
			cache[key] = d.cf * CFrame.lookAlong(p, a - b, Vector3.new(0, 1, 0))
		end
		return cache[key]
	end
	function d:step(dt, speed, flying, breathing, cf)
		d.t += dt
		d.speed += (speed - d.speed) * (1 - math.exp(-4 * dt))
		d.fly += ((if flying then 1 else 0) - d.fly) * (1 - math.exp(-3 * dt))
		d.wave += dt * (1.2 + d.speed * 0.16)
		d.stride += dt * d.speed / 9
		d.breathing = breathing
		d.cf = cf
	end
	function d:GetSpine(u)
		return self:frameAt(u), (1.55 * smooth(u, -.05, .28) + .35) * (1 - .86 * smooth(u, .38, 1)) + .15
	end
	function d:GetSeat()
		return self:frameAt(.26) * CFrame.new(0, 3.6, 0)
	end
	function d:GetMouth()
		return self:frameAt(0) * CFrame.new(0, .2, -4)
	end
	function d:GetAnchor(name)
		if name == "Head" then
			-- đầu nhìn thẳng tới trước, không ngẩng theo cổ
			local cf = self:frameAt(0)
			return CFrame.lookAlong(cf.Position, d.cf.LookVector)
		end
		local leg = ({ PawFL = { .24, -1, 0 }, PawFR = { .24, 1, .5 }, PawBL = { .44, -1, .5 }, PawBR = { .44, 1, 0 } })[name]
		if leg then
			local hip = self:frameAt(leg[1])
			local ph = (d.stride + leg[3]) % 1
			local reach = math.min(1, d.speed / 6)
			local slide = if ph < .5 then (ph * 4 - 1) * 2.25 else (3 - ph * 4) * 2.25
			local lift = if ph < .5 then 0 else 1.3 * sin((ph - .5) * 2 * pi)
			local p = d.cf:PointToObjectSpace(hip.Position)
			return d.cf * CFrame.new(p.X + leg[2] * 1.9, if d.fly > .5 then p.Y - 2.4 else lift * reach + .1, p.Z + slide * reach)
		end
		return self:frameAt(.3)
	end
	return d
end
return Fake
