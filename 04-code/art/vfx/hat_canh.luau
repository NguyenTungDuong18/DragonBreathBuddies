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
-- cả màn Hợp Hơi khi ĐANG CƯỠI (ride=0: rồng Bé đứng đất). Rồng chính e, rồng phụ e2, chiêu nổ tại (0, 0, -z)
function M.fuse(fake, o, actors)
	local CFrame, Vector3 = fake.roblox.CFrame, fake.roblox.Vector3
	local Real = require("./realdragon")
	local e, e2, look = o.e or "Fire", o.e2 or "Wind", o.look or "Adult"
	local d = dragonAt(fake, actors, e, look)
	local own = actors[1]
	for _ = 1, 40 do d:step(1 / 60, 0, false, false, CFrame.new()) end
	local shown = {}
	local factory = fake.new("ModuleScript")
	factory.Name = "DragonFactory"
	rawset(factory, "value", {
		isReady = function() return true end,
		new = function(element, kind, parent) return fake.load(kind .. "Animator").new(element, parent, "High") end,
		modelOf = function(dragon) return dragon.model end,
		try = function(dragon, method, ...) if dragon[method] then dragon[method](dragon, ...) end end,
		dress = function() return nil end,
		setFade = function(dragon, fade)
			shown[dragon] = shown[dragon] or { mesh = `Dragon{look}{if #actors > 1 or o.ride ~= 0 then e2 else e}`, dragon = { skin = function() return Real.skinOf(dragon) end } }
			local i = table.find(actors, shown[dragon])
			if fade < 0.5 and not i then table.insert(actors, shown[dragon]) elseif fade >= 0.5 and i then table.remove(actors, i) end
		end,
	})
	factory.Parent = fake.client
	local player = fake.new("Folder")
	player:SetAttribute("Stage", look)
	player:SetAttribute("CompanionStage", ({ Baby = 1, Youth = 2, Adult = 3 })[look])
	player:SetAttribute("Mounted", o.ride ~= 0)
	rawset(fake.players, "GetPlayerByUserId", function() return player end)
	local offset, done = CFrame.new(), false
	return function(t, dt)
		d:step(dt, 0, offset.Position.Magnitude > 0.1, t > 2.3 and t < 2.8, CFrame.new(offset.Position) * offset.Rotation)
		if t <= 0.7 or done then return end
		done = true
		fake.load("FusionScene").play({ pair = o.id or "FireTornado", mainKey = "p1", getMain = function() return d:GetMouth() end, main = e, companion = e2, aim = Vector3.new(0, 0, -(o.z or 34)), at = fake.clock, duet = false,
			quality = "High", reduced = false, getPose = function() return CFrame.new() end, hideMain = function(on) if on then table.remove(actors, table.find(actors, own)) else table.insert(actors, own) end end,
			moveMain = function(to) offset = to or CFrame.new() end, getTargets = function() return { Vector3.new(2, 2, -32), Vector3.new(-6, 2, -38) } end })
	end
end
function M.tele(fake, o)
	local Vector3 = fake.roblox.Vector3
	local done
	return function(t)
		if t <= 0.7 or done then return end
		done = true
		for i, a in { { shape = "Circle", range = 6, radius = 6, angle = 0 }, { shape = "Cone", range = 10, radius = 0, angle = 80 }, { shape = "Line", range = 14, radius = 4, angle = 0 }, { shape = "Ring", range = 11, radius = 3, angle = 0, points = { { angle = 0, width = 45 }, { angle = 180, width = 40 } } } } do
			a.origin, a.yaw, a.at, a.hitAt = Vector3.new((i - 2.5) * 19, 0, -22), 0, fake.clock, fake.clock + 1
			fake.load("Telegraph").show(a, { strong = o.strong == 1, reduced = false })
		end
	end
end
-- hào quang và vệt bay. fly=1: bay nhanh; breath=1: đang phun
function M.aura(fake, o, actors)
	local CFrame, Vector3 = fake.roblox.CFrame, fake.roblox.Vector3
	local d = dragonAt(fake, actors, o.e or "Fire")
	d:step(1 / 60, 0, false, false, CFrame.new())
	local opts = { quality = o.q or "High", reduced = false, rarity = o.rarity or "Mythic", mine = true }
	local aura, trail = fake.load("Aura").attach(d.inner, o.e or "Fire", opts), fake.load("FlightTrail").attach(d.inner, o.e or "Fire", opts)
	local z = if o.fly then 26 * 2.2 else 0
	return function(_, dt)
		if o.fly then z -= 30 * dt end
		d:step(dt, if o.fly then 30 else 0, o.fly ~= nil, o.breath ~= nil, CFrame.new(0, if o.fly then 6 else 0, z))
		local info = { speed = if o.fly then 30 else 0, flying = o.fly ~= nil, breathing = o.breath ~= nil, distance = 30 }
		aura:Update(dt, info)
		trail:Update(dt, info)
	end
end
return M
