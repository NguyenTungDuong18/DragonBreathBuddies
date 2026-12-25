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
-- một chiêu: rồng đứng tại gốc, quái ở at = "x,z;x,z"
function M.skill(fake, o, actors)
	local CFrame, Vector3 = fake.roblox.CFrame, fake.roblox.Vector3
	local P = require("../../src/shared/Balance/Skills").skills[o.id]
	local d = dragonAt(fake, actors, P.element, o.look)
	for _ = 1, 40 do d:step(1 / 60, 0, false, false, CFrame.new()) end
	local list = {}
	for x, z in (o.at or "0,-26;6,-30"):gmatch("([-%d.]+),([-%d.]+)") do table.insert(list, Vector3.new(tonumber(x), 2.6, tonumber(z))) end
	fake.load("Skills").preload(P.element, "High")
	local done = false
	return function(t, dt)
		d:step(dt, 0, false, false, CFrame.new())
		if not done and t > 0.7 then -- chờ mesh dựng xong; giây trong ảnh trừ 0,7
			done = true
			local origin = d:GetMouth().Position
			local aim = if o.id == "IceGarden" then origin else list[1]
			fake.load("Skills").play(o.id, { origin = if o.id == "IceGarden" then Vector3.new(0, 3, -4) else origin, aim = aim, getMouth = function() return d:GetMouth() end, getTargets = function() return list end,
				element = P.element, quality = o.q or "High", reduced = false, mine = true, seed = 5 })
		end
	end
end
-- trúng đòn, thanh tẩy, lên cấp, hồi máu
function M.hitfx(fake, o, actors)
	local CFrame, Vector3 = fake.roblox.CFrame, fake.roblox.Vector3
	local d = dragonAt(fake, actors, o.e or "Fire", o.look)
	for _ = 1, 40 do d:step(1 / 60, 0, false, false, CFrame.new()) end
	local opts = { quality = o.q or "High", reduced = false, toward = function() return d:GetMouth().Position end }
	local done = false
	return function(t, dt)
		d:step(dt, 0, false, false, CFrame.new())
		if done or t <= 0.7 then return end
		done = true
		local HitFx = fake.load("HitFx")
		if o.what == "hit" then
			for i, e in { "Fire", "Ice", "Storm", "Wind" } do
				for j, kind in { "Breath", "Skill", "Fusion" } do
					HitFx.hit(e, Vector3.new((i - 2.5) * 7, 3, -8 - j * 7), Vector3.new(0, 0, 1), kind, opts)
				end
			end
		elseif o.what == "purify" then
			HitFx.purify(Vector3.new(0, 2.6, -24), 5, opts)
		else
			HitFx[o.what](function() return d:GetMouth() end, if o.what == "heal" then opts else o.e or "Fire", opts)
		end
	end
end
-- tiến hóa (lúc lộ thân thì đổi sang rồng Trưởng thành), lên rồng, trứng nở
function M.ascend(fake, o, actors)
	local CFrame = fake.roblox.CFrame
	local e = o.e or "Fire"
	local d = dragonAt(fake, actors, e, "Youth")
	for _ = 1, 40 do d:step(1 / 60, 0, false, false, CFrame.new()) end
	local result
	return function(t, dt)
		local s = t - 0.7
		local Ascend = fake.load("Ascend")
		local cf = CFrame.new(0, if s > 0 then Ascend.lift(s) else 0, 0)
		if s > 3.1 and #actors == 1 and actors[1].dragon == d and not o.grown then
			o.grown = true
			table.clear(actors)
			d = dragonAt(fake, actors, e, "Adult")
			for _ = 1, 40 do d:step(1 / 60, 0, false, false, cf) end
		end
		d:step(dt, 0, false, false, cf)
		if s > 0 and not result then
			result = Ascend.play(function() return cf end, e, { quality = o.q or "High", reduced = false })
		end
	end
end
function M.mount(fake, o, actors)
	local CFrame = fake.roblox.CFrame
	local d = dragonAt(fake, actors, o.e or "Fire", o.look)
	for _ = 1, 40 do d:step(1 / 60, 0, false, false, CFrame.new()) end
	local done
	return function(t, dt)
		d:step(dt, 0, false, false, CFrame.new())
		if t > 0.7 and not done then
			done = true
			fake.load("MountFx").play(o.kind, if o.kind == "AdultRoar" then d:GetMouth() else CFrame.new(), o.e or "Fire", { quality = "High", reduced = false })
		end
	end
end
function M.hatch(fake, o)
	local CFrame = fake.roblox.CFrame
	fake.load("HatchFx").preload("Ice")
	local done
	return function(t)
		if t > 0.7 and not done then
			done = true
			local H, opts = fake.load("HatchFx"), { quality = "High", reduced = false }
			for i, r in { "Common", "Rare", "Epic", "Legendary", "Mythic" } do
				local at = CFrame.new((i - 3) * 13, 0, -10)
				if o.step then H.crack(at, "Ice", r, o.step, opts) else H.burst(at, "Ice", r, opts) end
				if not o.step then H.pillar(at.Position, r, opts) end
			end
		end
	end
end
-- chỉ phần chiêu của cặp Hợp Hơi, nổ tại (0, 0, -24)
function M.pair(fake, o, actors)
	local CFrame, Vector3 = fake.roblox.CFrame, fake.roblox.Vector3
	local d = dragonAt(fake, actors, o.e or "Storm", o.look)
	for _ = 1, 40 do d:step(1 / 60, 0, false, false, CFrame.new()) end
	local g, done = Vector3.new(0, 0, -(o.z or 24)), false
	return function(t, dt)
		d:step(dt, 0, false, t > 0.7, CFrame.new())
		if t <= 0.7 or done then return end
		done = true
		if o.id == "FireTornado" then
			fake.load("FireTornado").play(g, { quality = o.q or "High", reduced = false, from = { d:GetMouth().Position, d:GetMouth().Position + Vector3.new(3, 3, 0) } })
			return
		end
		local Kit = fake.kit()
		local pair = fake.fusion()[o.id]
		fake.load("Common").need(pair.meshes)
		Kit.run({ origin = g, aim = g, element = o.e or "Storm", quality = o.q or "High", reduced = false, mine = true, seed = 5, getMouth = function() return d:GetMouth() end, getTargets = function() return { g + Vector3.new(2, 2, 3), g + Vector3.new(-6, 2, -4) } end },
			{ meshes = pair.meshes, start = function(scene) return pair.start(scene, { ground = g, size = 1, look = function() return Vector3.new(0, 0, -1) end }) end })
	end
end
return M
