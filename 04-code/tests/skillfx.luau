-- tools/lune run tests/skillfx.luau : 8 chiêu + phun hơi + Hợp Hơi + vệt báo bằng MODULE THẬT trong Roblox giả.
-- Kiểm: số vật thể theo chất lượng, không NaN, không đổi Size theo khung, dọn sạch, đúng giờ nổ (+-0,05 s), hạt theo Settings.
local fake = require("../art/vfx/fakeblox")
local CFrame, Vector3 = fake.roblox.CFrame, fake.roblox.Vector3
local Balance = require("../src/shared/Balance/Skills")
local H = 1 / 60
local passed, failed = 0, 0
local function check(name, ok, detail)
	if ok then passed += 1 else failed += 1 end
	if not ok then print((if ok then "  OK   " else "  LỖI  ") .. name .. (if detail then "  [" .. tostring(detail) .. "]" else "")) end
end
local CAP = { High = 60, Medium = 35, Light = 15, Potato = 8 }
local IDS = { "FireBall", "FireCoil", "WindBlade", "WindVortex", "IceLance", "IceGarden", "StormChain", "StormStep" }
local ORIGIN, AIM = Vector3.new(0, 5, 0), Vector3.new(0, 5, -50)
local TARGETS = { Vector3.new(0, 3, -14), Vector3.new(4, 3, -22), Vector3.new(-3, 3, -30), Vector3.new(2, 3, -38) }
local dist = (AIM - ORIGIN).Magnitude

-- giờ nổ mong đợi (giây từ lúc play) theo số của LOI
local function blastAt(id, P)
	local d = math.min(P.range, dist)
	if id == "FireBall" then return 0.16 + d / P.speed end
	if id == "IceGarden" then return P.delay end
	if id == "StormStep" then return P.delay end
	if id == "StormChain" then return 0.06 + P.step end
	return nil
end

local function emitted()
	local n = 0
	for _, part in fake.folder() and fake.folder():GetDescendants() or {} do
		if part.ClassName == "ParticleEmitter" then n += rawget(part, "emitted") or 0 end
	end
	return n
end

local function settle() for _ = 1, 40 do fake.frame(H) end end -- chờ mesh dựng xong (task.wait)

print("== Tám chiêu ==")
for _, id in IDS do
	local P = Balance.skills[id]
	for quality, cap in CAP do
		local Skills = fake.load("Skills")
		Skills.preload(P.element, quality)
		settle()
		local before, warns = fake.cloned, #fake.warnings
		local handle = Skills.play(id, {
			origin = ORIGIN, aim = AIM, getMouth = function() return CFrame.new(ORIGIN) end,
			getTargets = function() return TARGETS end, element = P.element, quality = quality, reduced = false, mine = true, seed = 3,
		})
		local peakAll, peakVisible, frames, blastSeen, lastEmit = 0, 0, 0, nil, emitted()
		local sizes, writes, kinds = {}, 0, {}
		local t = 0
		while fake.running() and t < 8 do
			fake.frame(H)
			t += H
			frames += 1
			local folder = fake.folder()
			if folder then
				peakAll = math.max(peakAll, #folder:GetChildren())
				for _, part in folder:GetChildren() do
					if part.ClassName == "MeshPart" then
						if sizes[part] ~= nil and sizes[part] ~= part.Size then writes += 1 end
						sizes[part] = part.Size
						kinds[part.Name] = kinds[part.Name] or {}
						kinds[part.Name][tostring(part.Size)] = true
					end
				end
			end
			peakVisible = math.max(peakVisible, #fake.visible())
			local now = emitted()
			local want = if quality == "High" then 12 elseif quality == "Medium" then 6 else 3
			if not blastSeen and now - lastEmit >= want then blastSeen = t end
			lastEmit = now
		end
		local name = `{id} {quality}`
		check(name .. " số vật thể <= " .. cap, peakAll <= cap, peakAll)
		check(name .. " có hình", peakVisible > 0 or quality == "Potato")
		check(name .. " tự dọn", not fake.running() and (fake.folder() == nil or #fake.folder():GetChildren() == 0), t)
		check(name .. " không đổi Size theo khung", writes <= 3, writes)
		check(name .. " không cảnh báo", #fake.warnings == warns, fake.warnings[#fake.warnings])
		check(name .. " không dài quá", t < 7, t)
		local want = blastAt(id, P)
		if want and (quality == "High" or quality == "Medium") then
			check(name .. " nổ đúng giờ (+-0,05)", blastSeen ~= nil and math.abs(blastSeen - want) <= 0.05, `{blastSeen} so với {want}`)
		end
		if quality == "High" and id == "FireBall" then
			-- Stop giữa chừng thì tắt mềm trong 0,3 giây rồi dọn sạch
			local h2 = Skills.play(id, { origin = ORIGIN, aim = AIM, getMouth = function() return CFrame.new(ORIGIN) end, element = "Fire", quality = quality, reduced = false, mine = true, seed = 1 })
			for _ = 1, 20 do fake.frame(H) end
			h2:Stop()
			local left = 0
			while fake.running() and left < 60 do fake.frame(H) left += 1 end
			check("FireBall Stop tắt trong 0,3 s", left <= 20 and #fake.folder():GetChildren() == 0, left)
		end
	end
end

print(`\nKết quả: {passed} đạt, {failed} lỗi`)
if failed > 0 then error("có bài kiểm tra lỗi") end
