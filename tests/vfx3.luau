-- tools/lune run tests/vfx3.luau : kiểm tra hào quang, vệt bay, tiến hóa, lên rồng, trứng nở bằng MODULE THẬT trong Roblox giả.
-- Kiểm: đúng giao diện, không số hỏng (Roblox giả báo lỗi khi gán NaN), đủ mesh, không giật, không đứng im, đúng ngân sách, dọn sạch, không tạo Instance mỗi khung.
local fake = require("../art/vfx/fakeblox")
local Fake = require("../art/vfx/fakedragon")
local CFrame, Vector3 = fake.roblox.CFrame, fake.roblox.Vector3
local META = fake.load("Common").META
local H = 1 / 60
local passed, failed = 0, 0
local function check(name, ok, detail)
	if ok then passed += 1 else failed += 1 end
	if not ok or detail then print((if ok then "  OK   " else "  LỖI  ") .. name .. (if detail then "  [" .. tostring(detail) .. "]" else "")) end
end
local function total()
	local n = 0
	for _, v in fake.created do n += v end
	return n + fake.cloned
end
local ELEMENTS, QUALITIES = { "Fire", "Wind", "Ice", "Storm" }, { "High", "Medium", "Light" }
local LIMIT = { High = 16, Medium = 10, Light = 4 }
local BUDGET = { High = 7000, Medium = 4000, Light = 1500 } -- ngân sách tam giác của cả hào quang
local HEAD = 7.3 -- bề rộng đầu + bờm của rồng Trưởng thành (stud), đo từ DragonAdult*

local function plan(t)
	if t < 1.5 then return 0, false, false elseif t < 2.8 then return 0, false, true elseif t < 4.3 then return 22, false, false elseif t < 5.3 then return 34, true, false else return 56, true, false end
end
-- vị trí thế giới của các xương (hoặc tâm) một mảnh
local function pointsOf(part)
	local root, list = part:FindFirstChild("root"), {}
	if not root then return { part.CFrame.Position } end
	for _, bone in root._children do
		local info = META[part.Name]
		local k = tonumber(bone.Name:sub(2)) * 3
		table.insert(list, part.CFrame * (Vector3.new(info.rest[k - 2], info.rest[k - 1], info.rest[k]) + bone.Transform.Position))
	end
	return list
end

print("== Hào quang ==")
for _, element in ELEMENTS do
	for _, quality in QUALITIES do
		for _, rarity in if quality == "Light" then { "Common", "Mythic" } else { "Common", "Legendary", "Mythic" } do
			local Aura = fake.load("Aura")
			local dragon = Fake.new()
			local cf, position = CFrame.new(), Vector3.zero
			dragon:step(H, 0, false, false, cf)
			local aura = Aura.attach(dragon, element, { quality = quality, reduced = false, rarity = rarity, mine = true })
			local most, tris, jump, still, seen, jumpAt = 0, 0, 0, 0, 0, ""
			local before, older, base = {}, {}, nil
			local sizes, sizeWrites, sizeAt, used = {}, 0, "", {}
			for i = 1, 60 * 7 do
				local t = i * H
				local speed, flying, breathing = plan(t)
				if i == 130 or i == 250 then aura:Pulse() end -- gầm
				position += Vector3.new(0, 0, -dragon.speed * H)
				cf = CFrame.new(position.X, if flying then 9 * math.min(1, t - 4.3) else 0, position.Z)
				dragon:step(H, speed, flying, breathing, cf)
				fake.camera.CFrame = CFrame.lookAt(cf.Position + Vector3.new(-30, 10, 16), cf.Position)
				if i == 100 then base = total() end
				fake.frame(H)
				aura:Update(H, { speed = dragon.speed, flying = flying, breathing = breathing, distance = 35 })
				local parts = fake.visible()
				-- Size: CẤM đổi theo khung. Sau 1 giây khởi động, mọi mảnh (kể cả đang ẩn) phải giữ nguyên cỡ tự nhiên
				for _, part in fake.folder():GetChildren() do
					if part.ClassName == "MeshPart" then
						local want, size = META[part.Name].size, part.Size
						local before = sizes[part]
						if i > 60 and ((before ~= nil and before ~= size) or (before == nil and (size.X ~= want[1] or size.Y ~= want[2] or size.Z ~= want[3]))) then
							sizeWrites += 1
							sizeAt = part.Name
						end
						sizes[part] = size
						used[part.Name] = true
					end
				end
				local n, now = 0, {}
				for _, part in parts do
					n += META[part.Name].tris
					local pts = pointsOf(part)
					now[part] = pts
					local q, o = before[part], older[part]
					if q and o and i > 40 then
						-- trong hệ của rồng: bỏ phần đang di chuyển đều
						local acc, move = 0, 0
						for k, p in pts do
							acc = math.max(acc, (p - q[k] * 2 + o[k]).Magnitude)
							move = math.max(move, (p - q[k]).Magnitude)
						end
						seen += 1
						if move < 0.002 then still += 1 end
						-- mảnh được tái sinh khi đã gần như vô hình (độ trong > 0,8) thì cho phép nhảy
						if (part.Transparency or 0) < 0.8 and acc > jump then jump, jumpAt = acc, part.Name .. string.format(" t=%.2f", t) end
					end
				end
				older, before = before, now
				most, tris = math.max(most, #parts), math.max(tris, n)
			end
			local spare = total() - base
			aura:Pulse()
			aura:Update(H, { speed = 0, flying = false, breathing = false, distance = 35 })
			aura:SetVisible(false)
			for _ = 1, 90 do aura:Update(H, { speed = 0, flying = false, breathing = false, distance = 35 }) end
			local hidden = #fake.visible()
			aura:Destroy()
			local left = #fake.folder():GetChildren()
			local name = `{element} {quality} {rarity}`
			check(name .. " số mảnh", most <= LIMIT[quality], `{most} mảnh`)
			check(name .. " ngân sách tam giác", tris <= BUDGET[quality], `{tris} tam giác, tối đa {BUDGET[quality]}`)
			check(name .. " không đổi Size sau 1 giây", sizeWrites == 0, `{sizeWrites} lần, mảnh cuối {sizeAt}`)
			for mesh in used do
				if not mesh:find("^VfxAu") then check(name .. " mesh linh khí không viền", false, mesh) end
			end
			check(name .. " mượt", jump < 1.6, if jump >= 1.6 then string.format("%.2f stud/khung² ở %s", jump, jumpAt) else nil)
			check(name .. " không mảnh nào đứng im", still <= seen * 0.12, if still > seen * 0.12 then `{still}/{seen}` else nil)
			check(name .. " không tạo Instance mỗi khung", spare <= 60, if spare > 60 then spare else nil)
			check(name .. " ẩn và dọn sạch", hidden == 0 and left == 0, if hidden + left > 0 then `{hidden} hiện, {left} còn` else nil)
		end
	end
end

print("== Khoảng cách ==")
do
	local dragon = Fake.new()
	dragon:step(H, 0, false, false, CFrame.new())
	local aura = fake.load("Aura").attach(dragon, "Fire", { quality = "High", reduced = false, mine = false })
	local function at(distance)
		for _ = 1, 40 do fake.frame(H) dragon:step(H, 0, false, false, CFrame.new()) aura:Update(H, { speed = 0, flying = false, breathing = false, distance = distance }) end
		return #fake.visible()
	end
	at(40)
	local a, b, c = at(130), at(260), at(40)
	check("xa 130: chỉ còn vầng", a == 1, a)
	check("xa 260: ẩn hẳn", b == 0, b)
	check("lại gần: hiện lại", c > 4, c)
	aura:Destroy()
	-- rồng tối giản và rồng lỗi
	local poor = { GetMouth = function() return CFrame.new(0, 4, -5) end, GetSeat = function() return CFrame.new(0, 5, 0) end }
	local weak = fake.load("Aura").attach(poor, "Wind", { quality = "High", reduced = true, mine = true })
	for _ = 1, 30 do fake.frame(H) weak:Update(H, { speed = 0, flying = false, breathing = false, distance = 40 }) end
	check("rồng thiếu GetSpine vẫn chạy", #fake.visible() > 3)
	poor.GetMouth = function() error("đã huỷ") end
	for _ = 1, 40 do weak:Update(H, { speed = 0, flying = false, breathing = false, distance = 40 }) end
	check("rồng bị huỷ: hào quang tự dọn", #fake.folder():GetChildren() == 0)
	weak:Destroy()
end

print("== Rồng thật của đội ADULT ==")
for _, element in ELEMENTS do
	local ok, result = pcall(function()
		local dragon = require("../art/vfx/realdragon").new(element)
		if not dragon then return "chưa có mesh, bỏ qua" end
		local cf = CFrame.new()
		dragon:step(H, 0, false, false, cf)
		local aura = fake.load("Aura").attach(dragon, element, { quality = "High", reduced = false, rarity = "Mythic", mine = true })
		local z, off, most = 0, 0, 0
		for i = 1, 360 do
			local speed, flying, breathing = plan(i * H * 1.1)
			z -= dragon.speed * H
			cf = CFrame.new(0, if flying then 9 else 0, z)
			dragon:step(H, speed, flying, breathing, cf)
			fake.frame(H)
			aura:Update(H, { speed = dragon.speed, flying = flying, breathing = breathing, distance = 40 })
			local head = dragon:GetAnchor("Head").Position
			for _, part in fake.visible() do
				if part.Name:find("Halo") then off = math.max(off, (part.CFrame.Position - head).Magnitude) end
			end
			most = math.max(most, #fake.visible())
		end
		aura:Destroy()
		assert(off < 6, "vầng rời đầu " .. off)
		assert(most <= 16, most)
		return most .. " mảnh"
	end)
	check(element .. " chạy với AdultAnimator", ok, result)
end

print("== 16 rồng cùng lúc ==")
do
	-- đo riêng phần toán (lune không có Transform thật nên không đo được phần ghi xương của Roblox)
	local AuraChoreo = fake.load("AuraChoreo")
	local list = {}
	local none = function() end
	for i = 1, 16 do
		local quality = if i == 1 then "High" elseif i <= 5 then "Medium" else "Light"
		local dragon = Fake.new()
		dragon:step(H, 10, false, false, CFrame.new(i * 20, 0, 0))
		local reader = fake.load("SpineReader").new(dragon, AuraChoreo.QUALITY[quality].samples, true)
		reader:read()
		list[i] = { AuraChoreo.new(ELEMENTS[i % 4 + 1], reader.body, META, function(_, y) return y end, { quality = quality, reduced = false, mine = i == 1, seed = i, rarity = "Mythic" }) }
	end
	local clock = os.clock()
	for _ = 1, 600 do
		for _, item in list do item[1].step(H, { speed = 10, flying = false, breathing = true, distance = 40 }, 0, 10, 40, { put = none, skin = none, rigid = none }) end
	end
	local ms = (os.clock() - clock) / 600 * 1000
	check("toán của 16 hào quang không phình (chạy trong Roblox giả, chậm hơn thật ~10 lần)", ms < 10, string.format("%.3f ms", ms))
end

-- Hào quang kiểu mới (linh khí): không viền mực, vầng mặt trống nhỏ gọn sau đầu, dải khí ôm thân giữ khoảng cách với da,
-- không vắt ngang mặt rồng hay tầm nhìn người cưỡi. Đo trực tiếp trên toạ độ xương mà AuraChoreo ghi ra.
print("== Linh khí ==")
do
	local Choreo = fake.load("Choreo")
	local AuraChoreo = fake.load("AuraChoreo")
	local BONES = Choreo.bones
	for _, element in ELEMENTS do
		for _, quality in { "High", "Medium", "Light" } do
			local dragon = Fake.new()
			dragon:step(H, 10, false, false, CFrame.new())
			local reader = fake.load("SpineReader").new(dragon, AuraChoreo.QUALITY[quality].samples, false)
			reader:read()
			local aura = AuraChoreo.new(element, reader.body, META, function(_, y) return y end, { quality = quality, reduced = false, mine = true, seed = 3, rarity = "Mythic" })
			local body = reader.body
			local calm, burstMax, count, worst, skinGap, mouthGap, sightGap, solid = 0, 0, 0, 0, 1e9, 1e9, 1e9, 0
			local seatP, headP, mouthP = dragon:GetSeat().Position, dragon:GetAnchor("Head").Position, dragon:GetMouth().Position
			local eye = seatP + Vector3.new(0, 1.6, 0)
			local sight = headP - eye
			local camHigh, riderCam = Vector3.new(-30, 10, 16), seatP + Vector3.new(0, 4, 10)
			local pose, checkSkin, spine, skinWho = "free", false, {}, ""
			local function vecOf(o) return Vector3.new(BONES[o + 1], BONES[o + 2], BONES[o + 3]) end
			local draw = {
				put = function() end,
				rigid = function() end,
				skin = function(slot, mesh, _, _, _, size, transparency, _, _, _, bones)
					count += 1
					if size ~= 1 or not mesh:find("^VfxAu") then solid += 1 end
					if transparency > 0.85 then return end
					local sigilPiece = slot == "sigil"
					if sigilPiece and mesh ~= "VfxAuDrums" then
						-- đường kính tối đa của mép (bán kính xương vòng ngoài / bán kính nghỉ x nửa bề rộng mesh)
						local rest = META[mesh].rest
						local c = vecOf(0)
						local k = 0
						for i = 10, 17 do
							local r0 = math.sqrt(rest[i * 3 - 2] ^ 2 + rest[i * 3 - 1] ^ 2)
							k = math.max(k, (vecOf((i - 1) * 12) - c).Magnitude / r0)
						end
						local diameter = META[mesh].size[1] * k
						if pose == "burst" then burstMax = math.max(burstMax, diameter) else calm = math.max(calm, diameter) end
					end
					for i = 1, bones do
						local p = vecOf((i - 1) * 12)
						if not sigilPiece and checkSkin then
							-- cách da: so với đường sống lưng mịn (bảng điểm dựng sẵn mỗi khung)
							local best = 1e9
							for k = 1, #spine - 3, 4 do
								local dx, dy, dz = p.X - spine[k], p.Y - spine[k + 1], p.Z - spine[k + 2]
								best = math.min(best, math.sqrt(dx * dx + dy * dy + dz * dz) - spine[k + 3])
							end
							if best < skinGap then skinGap, skinWho = best, slot end
						end
						if pose == "rider" then
							-- khoảng cách tới đường nhìn từ mắt người cưỡi tới đầu rồng
							local along = math.clamp((p - eye):Dot(sight) / sight:Dot(sight), 0, 1)
							sightGap = math.min(sightGap, (p - (eye + sight * along)).Magnitude)
							mouthGap = math.min(mouthGap, (p - mouthP).Magnitude)
						end
					end
				end,
			}
			for i = 1, 720 do
				local t = i / 60
				pose = if i > 480 then "rider" elseif i > 240 and i < 330 then "burst" else "free"
				if i == 241 then aura.pulse() end
				local cam = if pose == "rider" then riderCam else camHigh + Vector3.new(math.sin(t) * 12, 0, math.cos(t) * 12)
				dragon:step(H, if pose == "rider" then 30 else 8, false, i % 200 > 120, CFrame.new(0, 0, -i * 0.1))
				reader:read()
				checkSkin = i % 3 == 0
				if checkSkin then
					table.clear(spine)
					for u = 0, 1.25, 0.025 do
						local x, y, z, _, _, _, _, _, _, _, _, _, rad = AuraChoreo.at(body, u)
						table.insert(spine, x) table.insert(spine, y) table.insert(spine, z) table.insert(spine, rad)
					end
				end
				aura.step(H, { speed = 8, flying = false, breathing = i % 200 > 120 and pose ~= "burst", distance = 40 }, cam.X, cam.Y, cam.Z, draw)
			end
			local name = `{element} {quality}`
			check(name .. " cỡ vầng lúc thường <= 1,3 lần đầu+bờm", calm <= 1.3 * HEAD or calm == 0, string.format("%.1f stud (đầu %.1f)", calm, HEAD))
			check(name .. " cỡ vầng lúc rực <= 2 lần", burstMax <= 2.0 * HEAD, string.format("%.1f stud", burstMax))
			check(name .. " chỉ dùng mesh linh khí, cỡ cố định", solid == 0 and count > 600, `{solid} mảnh sai, {count} lần vẽ`)
			check(name .. " cách da", skinGap > 0.1, string.format("%.2f stud, mảnh %s", skinGap, skinWho))
			check(name .. " không vắt ngang tầm nhìn người cưỡi", sightGap > 1.2, string.format("%.2f stud", sightGap))
			check(name .. " không che mặt rồng", mouthGap > 2.5, string.format("%.2f stud", mouthGap))
		end
	end
end

print("== Vệt bay ==")
for _, element in ELEMENTS do
	local dragon = Fake.new()
	local trail = fake.load("FlightTrail").attach(dragon, element, { quality = "High", reduced = false, mine = true })
	local p, ground, air = Vector3.zero, 0, 0
	for i = 1, 240 do
		local flying = i > 80
		p += Vector3.new(0, 0, -dragon.speed * H)
		dragon:step(H, if flying then 45 else 10, flying, false, CFrame.new(p.X, 8, p.Z))
		fake.frame(H)
		trail:Update(H, { speed = dragon.speed, flying = flying, breathing = false, distance = 30 })
		if i == 80 then ground = #fake.visible() end
		air = #fake.visible()
	end
	trail:Destroy()
	check(element .. " chỉ hiện khi bay", ground == 0 and air == 3, `{ground} rồi {air}`)
end

print("== Khoảnh khắc ==")
local function moment(name, call, seconds, most, sizes)
	local before = #fake.warnings
	call()
	local peak, tris, flips, last = 0, 0, 0, 0
	local rayWas, starts = 0, {}
	local lastSize, changes, kinds, frames = {}, {}, {}, 0 -- đếm lần đổi Size của từng mảnh (cấm đổi từng khung hình)
	for i = 1, math.ceil((seconds + 0.4) * 60) do
		fake.frame(H)
		local n, ray = 0, 0
		local parts = fake.visible()
		for _, part in parts do
			n += META[part.Name].tris
			if part.Name == "VfxRays" or part.Name:sub(1, 7) == "VfxBeam" then ray = math.max(ray, part.Size.X) end
		end
		frames += 1
		for _, part in fake.folder():GetChildren() do
			local size = part.Size
			if lastSize[part] ~= nil and lastSize[part] ~= size then
				changes[part] = (changes[part] or 0) + 1
			end
			lastSize[part] = size
			kinds[part.Name] = kinds[part.Name] or {}
			kinds[part.Name][tostring(size)] = true
		end
		-- chớp = tia sáng bùng lên quá 40% cỡ trong 0,1 giây
		if ray > rayWas * 1.4 + 3 then table.insert(starts, i * H) end
		rayWas = ray
		peak, tris = math.max(peak, #parts), math.max(tris, n)
	end
	for i, t in starts do
		local count = 0
		for j = i, #starts do if starts[j] - t < 1 then count += 1 end end
		flips = math.max(flips, count)
	end
	check(name, #fake.visible() == 0 and #fake.folder():GetChildren() == 0 and #fake.warnings == before and peak > 0 and peak <= most and flips <= 3,
		`{peak} mảnh, {tris} tam giác, {flips} lần chớp`)
	if sizes then
		-- Lỗi 24/12: đổi Size mỗi khung hình làm game lag dần (mỗi cỡ là một bản mesh). Mỗi mảnh chỉ được đổi cỡ vài lần, ít cỡ khác nhau.
		local worstChanges, worstName, worstKinds, kindsName = 0, "", 0, ""
		for part, n in changes do
			if n > worstChanges then worstChanges, worstName = n, part.Name end
		end
		for mesh, set in kinds do
			local count = 0
			for _ in set do count += 1 end
			if count > worstKinds then worstKinds, kindsName = count, mesh end
		end
		check(name .. " không đổi Size từng khung", worstChanges <= sizes[1] and worstKinds <= sizes[2], `nhiều nhất {worstChanges} lần đổi ({worstName}), {worstKinds} cỡ ({kindsName}) trong {frames} khung`)
	end
end
for _, element in ELEMENTS do
	for _, quality in { "High", "Light" } do
		local opts = { quality = quality, reduced = quality == "Light" }
		if quality == "High" then
			for _, kind in { "YouthHop", "YouthSit", "AdultLeap", "AdultLand", "AdultRoar", "Dismount" } do
				fake.load("MountFx").preload(element)
				for _ = 1, 30 do fake.frame(H) end
				moment(`{kind} {element}`, function() fake.load("MountFx").play(kind, CFrame.new(0, 2, 0), element, opts) end, 1.6, 34)
			end
		end
		fake.load("Ascend").preload(element)
		for _ = 1, 30 do fake.frame(H) end
		moment(`Ascend {element} {quality}`, function()
			local result = fake.load("Ascend").play(function() return CFrame.new(3, 1, 2) end, element, opts)
			check("reveal", result.reveal == 3.1)
		end, 5.5, 44)
		moment(`HatchFx {element} {quality}`, function()
			local HatchFx = fake.load("HatchFx")
			HatchFx.preload(element)
			for _ = 1, 30 do fake.frame(H) end
			HatchFx.crack(CFrame.new(), element, "Mythic", 3, opts)
			HatchFx.burst(CFrame.new(), element, "Mythic", opts)
			HatchFx.pillar(Vector3.zero, "Mythic", opts)
		end, 7.2, 90, { 24, 44 })
	end
end
check("không cảnh báo nào", #fake.warnings == 0 or not fake.warnings[1]:find("lỗi"), fake.warnings[1])
check("vòng lặp ngắt khi rảnh", not fake.running())
print(`\nKết quả: {passed} đạt, {failed} lỗi`)
if failed > 0 then
	error("có bài kiểm tra lỗi")
end
