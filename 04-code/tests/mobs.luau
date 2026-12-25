-- tools/lune run tests/mobs.luau : kiểm tra 4 quái Rừng tre bằng MobAnimator thật trong Roblox giả (lune).
-- Kiểm: tam giác và xương, trọng số, mọi trạng thái không lỗi/NaN, Act chạm đúng lúc hết `seconds`, mượt, Hurt đúng hướng và cộng dồn,
-- Frozen đứng cứng, Purify tan trong 1,2 giây, Spawn trồi từ đất, 200 lần tạo-hủy không tăng vật thể, không đổi Size, Flash, hiệu năng.
local fs = require("@lune/fs")
local roblox = require("@lune/roblox")
local luau = require("@lune/luau")
local process = require("@lune/process")
local R = process.cwd .. "src/"
local CF, V3, Instance = roblox.CFrame, roblox.Vector3, roblox.Instance
roblox.implementMethod("ParticleEmitter", "Emit", function() end)
local passed, failed = 0, 0
local function check(name: string, ok: boolean, detail: any?)
	if ok then passed += 1 else failed += 1 end
	if not ok or detail then print((if ok then "  OK   " else "  LỖI  ") .. name .. (if detail ~= nil then "  [" .. tostring(detail) .. "]" else "")) end
end

-- ---- Roblox giả: người chơi giảm hiệu ứng, camera ở xa
local attrs = { ReducedEffects = false }
local player = { GetAttribute = function(_, k: string) return attrs[k] end }
local mock = { GetService = function(_, name: string) return if name == "Players" then { LocalPlayer = player } else {} end }
local ws = { CurrentCamera = nil :: any }
local mod = luau.load(luau.compile(fs.readFile(R .. "client/Mobs/MobAnimator.luau")), {
	environment = { task = require("@lune/task"), game = mock, workspace = ws, require = function(x: any) return x end, CFrame = CF, Vector3 = V3, Color3 = roblox.Color3, Enum = roblox.Enum, Instance = Instance, NumberRange = roblox.NumberRange, NumberSequence = roblox.NumberSequence, NumberSequenceKeypoint = roblox.NumberSequenceKeypoint, ColorSequence = roblox.ColorSequence, Vector2 = roblox.Vector2, warn = warn, print = print },
	injectGlobals = true, debugName = "anim",
})()
local T = mod._test
local KINDS = mod.KINDS
local serde = require("@lune/serde")
local LIMIT = { MangTinh = { 7000, 2300 }, CuMoc = { 7000, 2300 }, TreGay = { 7000, 2300 }, TreTramDot = { 12000, 3900 } }
-- nới trần ngày 25/12: Dương chê quái "con nít", nhìn từ 40 stud không đọc ra hình, nên phóng to 1,2-1,9 lần (META.scale)
local HEIGHT = { MangTinh = { 7, 8.5 }, CuMoc = { 8, 9.5 }, TreGay = { 9, 10 }, TreTramDot = { 17, 19 } }
local data = {}
for _, k in KINDS do
	data[k] = luau.load(luau.compile(fs.readFile(R .. "shared/MeshData/Mob" .. k .. ".luau")), { debugName = k })()
end

-- ---- MeshLoader giả: MeshPart có cây Bone như thật
local loader = {
	create = function(d: any, _part: string)
		local mp = Instance.new("MeshPart")
		mp.Size = V3.new(2, 2, 2)
		local made: { any } = {}
		for i, b in d.bones do
			local bone = Instance.new("Bone")
			bone.Name = b.name
			bone.Parent = if b.parent > 0 then made[b.parent] else mp
			made[i] = bone
		end
		return mp
	end,
}
local veilPlayer = {}
local veil = luau.load(luau.compile(fs.readFile(R .. "client/Mobs/Veil.luau")), {
	environment = { game = { GetService = function() return veilPlayer end }, CFrame = CF, Vector3 = V3 }, injectGlobals = true, debugName = "veil",
})()
T.setDeps({ veil = veil, loader = loader, data = { WaitForChild = function(_, n: string) return data[string.sub(n, 4)] end } }, function(part: any, cf: any) part.CFrame = cf end)
local function holder(): any
	local f = Instance.new("Folder")
	return f
end
local function count(i: any): number
	return #i:GetDescendants()
end

-- ---- base64 để kiểm trọng số
local B64 = {}
for i = 1, 64 do B64[string.byte("ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/", i)] = i - 1 end
local function decode(s: string): { number }
	local out, acc, bits = {}, 0, 0
	for i = 1, #s do
		local v = B64[string.byte(s, i)]
		if v then
			acc = acc * 64 + v
			bits += 6
			if bits >= 8 then
				bits -= 8
				local p = 2 ^ bits
				table.insert(out, math.floor(acc / p) % 256)
				acc = acc % p
			end
		end
	end
	return out
end

print("== Ảnh da đã tải ==")
do
	-- mẫu phải có mã và ảnh tải được mới dùng; không thì trả nil, quái giữ màu đỉnh. Không bao giờ ghi vào mẫu (game không có quyền)
	local fetched, asked = "Success", {}
	local kit = luau.load(luau.compile(fs.readFile(R .. "client/Mobs/MobSkin.luau")), {
		environment = {
			Enum = { AssetFetchStatus = { Success = "Success" } },
			Instance = { new = function(class: string) return { ClassName = class } end },
			game = { GetService = function() return { PreloadAsync = function(_, list: any, done: any)
				for _, item in list do table.insert(asked, item.ClassName .. item.Image) done(item.Image, fetched) end
			end } end },
		}, injectGlobals = true, debugName = "skin2",
	})()
	-- đọc hay ghi ColorMap là lỗi, như script thật trong game (đo 25/12: "cannot read 'ColorMap' (lacking capability Plugin)")
	local function template(maps: string?): any
		local deny = function(_, key) error("lacking capability Plugin: " .. key) end
		return setmetatable({ GetAttribute = function(_, name: string) return if name == "Maps" then maps else nil end }, { __index = deny, __newindex = deny })
	end
	check("thiếu mẫu, mẫu chưa có mã: chưa dùng ảnh đã tải", kit.uploaded(nil) == nil and kit.uploaded(template(nil)) == nil and kit.uploaded(template("")) == nil)
	local full = template("rbxassetid://1 rbxassetid://2")
	check("đủ hai mã: nạp trước qua ImageLabel rồi trả mẫu", kit.uploaded(full) == full and table.concat(asked, " ") == "ImageLabelrbxassetid://1 ImageLabelrbxassetid://2", table.concat(asked, " "))
	fetched = "Failure"
	check("ảnh không tải được: không dùng", kit.uploaded(full) == nil)
	local missing = ""
	for _, k in KINDS do
		local path = R .. "client/World/Skins/" .. data[k].meta.skin .. ".model.json"
		local item = if fs.isFile(path) then serde.decode("json", fs.readFile(path)) else nil
		if not item or item.attributes.Maps ~= item.properties.ColorMap .. " " .. item.properties.EmissiveMaskContent then missing ..= " " .. data[k].meta.skin end
	end
	check("có mẫu ảnh cho bốn loài, mã trong thuộc tính khớp mã của ảnh", missing == "", missing)
end

print("== Mô hình ==")
for _, k in KINDS do
	local d = data[k]
	local lim = LIMIT[k]
	check(k .. " tam giác thân <= " .. lim[1], d.mesh.triangles <= lim[1], d.mesh.triangles)
	check(k .. " bản gọn <= " .. lim[2], d.lite.triangles <= lim[2], d.lite.triangles)
	check(k .. " có ít nhất 10 xương", #d.bones >= 10, #d.bones)
	for _, part in { "mesh", "lite" } do
		local p = d[part]
		local bi, bw = decode(p.bi), decode(p.bw)
		local bad, over = 0, 0
		for v = 0, p.vertices - 1 do
			local sum, used = 0, 0
			for j = 1, 4 do
				local w = bw[v * 4 + j]
				sum += w
				if w > 0 then
					used += 1
					if bi[v * 4 + j] >= #d.bones then bad += 1 end
				end
			end
			if sum < 250 or sum > 260 then bad += 1 end
			if used > 4 then over += 1 end
		end
		check(k .. " " .. part .. ": trọng số đủ, xương hợp lệ, tối đa 4 xương mỗi đỉnh", bad == 0 and over == 0, `{bad} đỉnh hỏng`)
	end
	local h = d.meta.height
	check(k .. " cao hợp lý", h >= HEIGHT[k][1] and h <= HEIGHT[k][2], h)
	check(k .. " có mắt và đủ mốc bám", #d.meta.eyes == 2 and d.meta.anchors.Head and d.meta.anchors.Mouth and d.meta.anchors.Center and d.meta.anchors.Foot)
end

local H = 1 / 60
local function newMob(k: string, parent: any, quality: string?, variant: number?): any
	local m = mod.new(k, parent, quality or "High", variant)
	m:SetPose(CF.new(0, 0, 0))
	return m
end
local function poseOK(m: any): (boolean, string)
	for i, p in m.T do
		for _, c in { p:GetComponents() } do
			if c ~= c or math.abs(c) > 60 then return false, m.names[i] end
		end
	end
	for _, e in m.eyes do
		local pos = e.part.CFrame.Position
		if pos.X ~= pos.X or pos.Y ~= pos.Y or math.abs(pos.Y) > 4000 then return false, "mắt" end
	end
	return true, ""
end

print("== Trạng thái, không lỗi, không NaN ==")
local STATES = { "Spawn", "Idle", "Walk", "Windup", "Attack", "Stagger", "Purify", "Frozen" }
for _, k in KINDS do
	local worst = ""
	local ok = true
	for _, dt in { 1 / 240, 1 / 60, 1 / 30, 0.1, 0.5 } do
		for _, state in STATES do
			local root = holder()
			local m = newMob(k, root)
			m:SetSpeed(5)
			m:SetState(state)
			if state == "Windup" then m:Act("Strike", 0.7) end
			for i = 1, math.floor(3 / math.min(dt, 0.1)) do
				if i == 20 then m:Hurt(V3.new(1, 0, 0), 1) end
				if i == 30 then m:Flash() end
				m:Update(dt)
				local good, where = poseOK(m)
				if not good then ok, worst = false, `{state} dt {dt} {where}` break end
			end
			m:Destroy()
		end
	end
	check(k .. " mọi trạng thái, mọi nhịp khung: tư thế hữu hạn", ok, worst)
end

print("== Act: chạm đúng lúc hết seconds ==")
for _, k in KINDS do
	for _, D in { 0.3, 0.8, 1.6 } do
		local m = T.newState(k, data[k].bones, data[k].meta)
		m.placed = true
		local fired = -1
		m.onContact = function() fired = m.act.a end
		m:Act("Strike", D)
		local before, at, t = -1, -1, 0
		for _ = 1, math.ceil((D + 0.5) / H) do
			T.advance(m, H)
			t += H
			if m.st >= 0.999 and at < 0 then at = t end
			if t < D - H * 1.5 then before = math.max(before, m.st) end
		end
		check(`{k} D={D}: st đạt 1 trong một khung quanh {D}`, at > 0 and math.abs(at - D) <= H * 1.01, at)
		check(`{k} D={D}: chưa bung hết trước đó một khung rưỡi`, before < 0.99, before)
		check(`{k} D={D}: onContact bắn đúng một lần quanh {D}`, fired >= D and fired <= D + H * 1.01, fired)
	end
end

local function angle(a: any, b: any): number
	return math.acos(math.clamp((a.RightVector:Dot(b.RightVector) + a.UpVector:Dot(b.UpVector) + a.LookVector:Dot(b.LookVector) - 1) / 2, -1, 1))
end
print("== Đòn với tới thật: cú bổ nhào, roi vươn, đuôi quét ==")
do
	-- vị trí xương xa nhất theo tiêu chí f trong 0,35 giây sau lúc trúng
	local function best(k: string, bone: string, f: (any) -> number): number
		local m = T.newState(k, data[k].bones, data[k].meta)
		m.p0, m.ph = 1, 1
		m:Act("Attack", 0.8)
		local top = -math.huge
		for i = 1, 69 do
			T.advance(m, H)
			if i >= 48 then top = math.max(top, f(T.world(m, m.I[bone]).Position)) end
		end
		return top
	end
	local low = -best("CuMoc", "Body", function(p) return -p.Y end)
	check("CuMoc: thân từ độ cao bay 5 cắm xuống ngang rồng bé (dưới 4 stud)", low + 5 < 4, low + 5)
	local whip = best("TreGay", "ArmR3", function(p) return -p.Z end)
	local other = best("TreGay", "ArmL3", function(p) return -p.Z end)
	check("TreGay: tay quất vươn trước ít nhất 5 stud", math.max(whip, other) > 5, math.max(whip, other))
	local tail = best("TreTramDot", "Tail10", function(p) return math.sqrt(p.X * p.X + p.Z * p.Z) end)
	-- bàn chân (tính từ xương đầu gối) không được chìm xuống đất lúc gồng
	local sink = 0
	local g = T.newState("TreGay", data.TreGay.bones, data.TreGay.meta)
	g:Act("Attack", 0.9)
	for _ = 1, 110 do
		T.advance(g, H)
		for _, leg in { "LegL2", "LegR2" } do sink = math.min(sink, (T.world(g, g.I[leg]) * V3.new(0, -1.75, 0.6)).Y) end
	end
	check("TreGay: chân không chìm xuống đất khi ra đòn", sink > -0.1, sink)
	check("TreTramDot: chóp đuôi quét ra ngoài 8 stud", tail > 8, tail)
end

print("== Mượt: lúc thường xương xoay <= 0,4 rad mỗi khung, lúc bung hay bị đánh <= 0,6 ==")
for _, k in KINDS do
	local m = T.newState(k, data[k].bones, data[k].meta)
	m.placed = true
	T.advance(m, H) -- khung đầu đi từ dáng rỗng, không tính
	local last = table.clone(m.T)
	local worstA, worstT, at = 0, 0, ""
	local calmA, calmAt = 0, ""

	local script = { { 0.2, "Windup" }, { 3.0, "Idle" }, { 3.2, "Walk" }, { 6, "Stagger" }, { 7, "Idle" }, { 8, "Frozen" }, { 9, "Idle" } }
	local si = 1
	for i = 1, 60 * 11 do
		local t = i * H
		if si <= #script and t >= script[si][1] then m:SetState(script[si][2]); if script[si][2] == "Walk" then m:SetSpeed(6) end; si += 1 end
		if i == 12 then m:Act("Strike", 0.9) end
		if i == 240 or i == 279 then m:Act("Slam", 0.6) end -- lần hai chồng ngay lúc vừa bung xong
		if i == 330 then m:Hurt(V3.new(0, 0, 1), 1) end
		if i == 342 then m:Hurt(V3.new(0, 0, 1), 0.8) end
		T.advance(m, H)
		local busy = m.leanMag > 0.02 or m.from ~= nil or (m.act and m.act.a > m.act.D - 0.2 and m.act.a < m.act.D + 0.95)
		for j, p in m.T do
			local ang = angle(last[j], p)
			if not busy and ang > calmA then calmA, calmAt = ang, m.names[j] .. string.format(" %.2fs %s", t, m.state) end
			local dist = (last[j].Position - p.Position).Magnitude
			if ang > worstA then worstA, at = ang, m.names[j] .. string.format(" %.2fs %s", t, m.state) end
			worstT = math.max(worstT, dist)
		end
		last = table.clone(m.T)
	end
	check(k .. " lúc thường xoay mỗi khung <= 0,4 rad", calmA <= 0.4, string.format("%.3f ở %s", calmA, calmAt))
	check(k .. " xoay mỗi khung <= 0,6 rad", worstA <= 0.6, string.format("%.3f ở %s", worstA, at))
	check(k .. " dịch mỗi khung <= 1,5 stud", worstT <= 1.5, worstT)
end

print("== Hurt: giật theo hướng thật, hai cú cộng dồn ==")
for _, k in KINDS do
	-- so với con song sinh không bị đánh, để nhịp thở không lẫn vào
	local function peak(hits: number, gap: number, dir: Vector3): Vector3
		local pair = {}
		for i = 1, 2 do
			pair[i] = T.newState(k, data[k].bones, data[k].meta)
			pair[i].p0, pair[i].ph = 1, 1
			T.advance(pair[i], H)
		end
		local m, twin = pair[1], pair[2]
		local every = math.max(1, math.floor(gap / H))
		local best = V3.zero
		for i = 1, 60 do
			if (i - 1) % every == 0 and (i - 1) / every < hits then m:Hurt(dir, 0.7) end
			T.advance(m, H)
			T.advance(twin, H)
			local p = T.world(m, m.I.Head).Position - T.world(twin, twin.I.Head).Position
			if p.Magnitude > best.Magnitude then best = p end
		end
		return best
	end
	local fwd = peak(1, 0.1, V3.new(0, 0, -1))
	local back = peak(1, 0.1, V3.new(0, 0, 1))
	local right = peak(1, 0.1, V3.new(1, 0, 0))
	check(k .. " đòn từ sau đẩy đầu về trước (-Z)", fwd.Z < -0.02 and back.Z > 0.02, string.format("%.3f / %.3f", fwd.Z, back.Z))
	check(k .. " đòn từ trái đẩy đầu sang +X", right.X > 0.02, right.X)
	local double = peak(2, 0.1, V3.new(0, 0, -1))
	check(k .. " hai cú liên tiếp mạnh hơn một cú", double.Magnitude > fwd.Magnitude * 1.1, string.format("%.3f > %.3f", double.Magnitude, fwd.Magnitude))
	local m = T.newState(k, data[k].bones, data[k].meta)
	m:Hurt(V3.new(0, 0, -1), 1)
	T.advance(m, 0.1)
	check(k .. " Hurt phản hồi trong 0,1 giây", m.leanMag > 0.05, m.leanMag)
end

print("== Frozen, Stagger, Spawn, Purify ==")
for _, k in KINDS do
	local root = holder()
	local m = newMob(k, root)
	m:SetSpeed(5)
	m:SetState("Walk")
	for _ = 1, 60 do m:Update(H) end
	m:SetState("Frozen")
	for _ = 1, 30 do m:Update(H) end
	local a = table.clone(m.T)
	m:Update(H)
	local still, shake = 0, 0
	for j, p in m.T do
		still = math.max(still, math.acos(math.clamp(a[j].LookVector:Dot(p.LookVector), -1, 1)))
	end
	for _ = 1, 20 do
		m:Update(H)
		shake = math.max(shake, (m.T[1].Position - a[1].Position).Magnitude)
	end
	check(k .. " Frozen: đứng cứng (xoay mỗi khung < 0,02 rad)", still < 0.02, still)
	check(k .. " Frozen: có thân tô băng", m.parts[1].part.Color ~= roblox.Color3.new(1, 1, 1))
	m:SetState("Idle")
	m:Update(H)
	check(k .. " hết Frozen thì hết tô băng", m.parts[1].part.Color == roblox.Color3.new(1, 1, 1))
	m:Destroy()

	local s = newMob(k, holder())
	s:SetState("Spawn")
	s:Update(H)
	local pivot0 = T.pivot(s).Position.Y
	for _ = 1, 70 do s:Update(H) end
	check(k .. " Spawn: bắt đầu chìm dưới đất, kết thúc ngang đất", pivot0 < -s.height * 0.8 and math.abs(T.pivot(s).Position.Y) < 0.01, string.format("%.2f -> %.2f", pivot0, T.pivot(s).Position.Y))
	s:Destroy()

	local p = newMob(k, holder())
	p:SetState("Purify")
	local t, hid = 0, -1
	local shell = p.parts[2].part
	local rose = p.motes
	local body = p.parts[1].part
	for i = 1, 90 do
		p:Update(H)
		t += H
		if i == 60 then hid = body.Transparency end
	end
	check(k .. " Purify: thân còn rõ ở 1,0 giây, tan hết ở 1,2 giây", hid < 0.6 and body.Transparency > 0.99 and shell.Transparency > 0.99, string.format("%.2f / %.2f / %.2f", hid, body.Transparency, shell.Transparency))
	check(k .. " Purify: có nguồn đom đóm", rose ~= nil)
	check(k .. " Purify: mắt chuyển ấm và mờ", p.eyes[1].part.Transparency > 0.9)
	p:Act("Strike", 0.5)
	check(k .. " Purify: không nhận đòn mới", p.act == nil)
	-- MobView cất con vừa tan vào kho rồi lấy ra cho con mới mọc
	p:SetState("Idle")
	p:SetState("Spawn")
	for _ = 1, 70 do p:Update(H) end
	check(k .. " lấy lại từ kho sau khi tan: hiện đủ thân và mắt, vỏ gọn về màu cũ", body.Transparency == 0 and p.eyes[1].part.Transparency < 0.6 and shell.Color == body.Color, body.Transparency)
	p:Destroy()
end

print("== Biến thể màu ==")
for _, k in KINDS do
	local colors = {}
	for v = 0, mod.VARIANTS do
		local m = newMob(k, holder(), "Light", v)
		colors[v] = m.parts[1].part.Color
		m:SetState("Frozen")
		m:Update(H)
		m:SetState("Idle")
		m:Update(H)
		check(`{k} biến thể {v}: tan băng thì về đúng màu cũ`, m.parts[1].part.Color == colors[v])
		m:Destroy()
	end
	check(k .. " có 2 biến thể khác màu gốc và khác nhau", mod.VARIANTS == 2 and colors[0] ~= colors[1] and colors[1] ~= colors[2] and colors[0] ~= colors[2])
end

print("== Dọn dẹp, vật thể, Size, Flash ==")
do
	local root = holder()
	local before = count(root)
	for i = 1, 200 do
		local m = newMob(KINDS[i % 4 + 1], root, if i % 3 == 0 then "Light" else "High", i % 3)
		m:SetState("Walk")
		m:Act("Strike", 0.3)
		for _ = 1, 3 do m:Update(H) end
		m:Flash()
		m:Hurt(V3.new(1, 0, 0), 0.5)
		m:Update(H)
		m:Destroy()
	end
	check("200 lần tạo-hủy: không tăng vật thể", count(root) == before, count(root) - before)
	check("200 lần tạo-hủy: Highlight được trả lại", T.highlights() == 0, T.highlights())
	local m = newMob("TreGay", root)
	m:Destroy()
	m:Update(H)
	check("Update/Destroy sau khi hủy không lỗi", true)
	for _, k in KINDS do
		local mob = newMob(k, root)
		mob:Flash() -- tạo Highlight một lần ở đây
		mob:Update(H)
		local sizes, n0 = {}, count(root)
		for _, d in root:GetDescendants() do
			if d:IsA("MeshPart") then sizes[d] = d.Size end
		end
		mob:Act("Strike", 0.5)
		for i = 1, 600 do
			if i == 100 then mob:SetState("Purify") end
			if i % 30 == 0 then mob:Flash() end
			if i % 45 == 0 then mob:Hurt(V3.new(0, 0, 1), 1) end
			mob:Update(H)
		end
		local same = true
		for part, s in sizes do
			if part.Size ~= s then same = false end
		end
		-- 25/12: hộp đom đóm chỉ dựng khi con quái bị hạ lần đầu (hộp + nguồn hạt = 2), để con sống nhẹ bớt một khối
		check(k .. " 600 khung: không đổi Size MeshPart, chỉ thêm hộp đom đóm một lần", same and count(root) - n0 == 2, count(root) - n0)
		mob:Destroy()
	end
	-- Flash theo lực: nhịp phun chỉ ửng nhẹ và tắt sớm hơn; hết Highlight thì nhịp nhẹ không được dùng Neon
	local crowd = {}
	for i = 1, 21 do crowd[i] = newMob("MangTinh", root) end
	local first = crowd[1]
	first:Flash()
	check("Flash không tham số = mạnh 1", math.abs(first.highlight.FillTransparency - 0.15) < 1e-3 and math.abs(first.flashT - 0.08) < 1e-6)
	first:Flash(0.3)
	check("Flash 0,3: trong hơn và ngắn hơn", math.abs(first.highlight.FillTransparency - 0.745) < 1e-3 and math.abs(first.flashT - 0.0576) < 1e-6)
	for i = 2, 20 do crowd[i]:Flash(0.3) end
	local last, neon = crowd[21], roblox.Enum.Material.Neon
	last:Flash(0.3)
	check("Hết Highlight: nhịp nhẹ không dùng Neon", last.highlight == nil and last.parts[1].part.Material ~= neon)
	last:Flash(1)
	check("Hết Highlight: đòn nặng dùng Neon", last.parts[1].part.Material == neon)
	for _ = 1, 10 do last:Update(H) end
	check("Neon tắt sau khi chớp xong", last.parts[1].part.Material ~= neon)
	for _, m in crowd do m:Destroy() end
	-- Flash: giảm hiệu ứng thì tối đa 3 lần mỗi giây
	attrs.ReducedEffects = true
	local mob = newMob("MangTinh", root)
	for _ = 1, 10 do mob:Flash() end
	check("Flash khi giảm hiệu ứng: tối đa 3 lần/giây", mob.flashCount == 3, mob.flashCount)
	attrs.ReducedEffects = false
	mob:Destroy()
end

print("== Vết sáng: không ghi EmissiveStrength khi thở, gồng, trúng đòn ==")
do
	-- mỗi lần ghi là Roblox dựng lại cụm mesh có xương (FastCluster::updateGeometry, đo trong Studio 25/12)
	local writes = 0
	local fake = {
		get = function() return setmetatable({}, { __newindex = function(_, key: string) if string.find(key, "Emissive") then writes += 1 end end }) end,
	}
	T.setDeps({ veil = veil, loader = loader, skin = fake, data = { WaitForChild = function(_, n: string) return data[string.sub(n, 4)] end, FindFirstChild = function() return nil end } })
	local root = holder()
	local m = newMob("MangTinh", root)
	writes = 0
	for i = 1, 300 do
		if i == 60 or i == 180 then m:Act("Attack", 0.6) end
		if i % 50 == 0 then m:Hurt(V3.new(0, 0, 1), 1) end
		m:Update(H)
	end
	check("5 giây thở, hai đòn, sáu lần trúng: 0 lần ghi", writes == 0, writes)
	m:SetState("Purify")
	for _ = 1, 80 do m:Update(H) end
	check("tan: chỉ ghi một lượt (độ sáng và màu)", writes == 2, writes)
	m:Destroy()
	T.setDeps({ veil = veil, loader = loader, data = { WaitForChild = function(_, n: string) return data[string.sub(n, 4)] end } })
end

print("== Chờ ảnh da: thân mang màu đỉnh, không gắn ảnh chưa về ==")
do
	-- lỗi 25/12: ColorMap chưa tải xong thì cả con hiện thành khối nhạt gần như trắng
	local waiting: any, used: any = nil, nil
	local fake = { get = function() waiting = coroutine.running() return coroutine.yield() end }
	local plain = { create = function(d: any, part: string) if part == "mesh" then used = d end return loader.create(d, part) end }
	T.setDeps({ veil = veil, loader = plain, skin = fake, data = { WaitForChild = function(_, n: string) return data[string.sub(n, 4)] end, FindFirstChild = function() return nil end } })
	local root = holder()
	local m = newMob("MangTinh", root)
	m:Update(H)
	check("ảnh chưa về: con quái đã dựng, chưa có SurfaceAppearance, mesh còn nguyên màu đỉnh", waiting ~= nil and m.parts[1].skin == nil and used == data.MangTinh)
	local seen: any = {}
	local look = setmetatable({}, { __newindex = function(_, key, value) seen[key] = value end })
	coroutine.resume(waiting, look)
	check("ảnh về: gắn vào thân, nhuộm theo màu đang có", m.parts[1].skin == look and seen.Parent == m.parts[1].part and seen.Color == m.parts[1].part.Color)
	m:Destroy()
	local late = newMob("MangTinh", root)
	late:Destroy()
	table.clear(seen)
	coroutine.resume(waiting, look)
	check("ảnh về sau khi quái đã hủy: không gắn", next(seen) == nil)
	T.setDeps({ veil = veil, loader = loader, data = { WaitForChild = function(_, n: string) return data[string.sub(n, 4)] end } })
end

print("== Bóng đổ: chỉ khối đơn giản, tắt khi xa ==")
do
	-- 25/12: 27 quái ở Suối tốn khoảng 0,9 triệu tam giác bóng vì thân và bản gọn đều đổ bóng
	local root, kept = holder(), ws.CurrentCamera
	for _, k in KINDS do
		local m = newMob(k, root)
		local casters, blocks = 0, 0
		for _, x in root:GetDescendants() do
			if x:IsA("BasePart") then
				blocks += 1
				if x.CastShadow then casters += 1 end
			end
		end
		local want = if k == "TreTramDot" then 2 else 1
		check(k .. ` chỉ {want} khối đổ bóng, không phải thân; cả con {want + 4} khối`, casters == want and m.shades[1].part.CastShadow and blocks == want + 4, `{casters} / {blocks}`)
		ws.CurrentCamera = { CFrame = CF.new(0, 7, 30) }
		m:Update(H)
		local near = m.shades[1].part.Transparency
		ws.CurrentCamera = { CFrame = CF.new(0, 7, 70) }
		m:Update(H)
		check(k .. " cách 30 stud có bóng, 70 stud không", near == 0 and m.shades[1].part.Transparency == 1)
		m:Destroy()
	end
	ws.CurrentCamera = kept
end

print("== Cách 30 stud: tính tư thế hai khung một lần, vị trí vẫn dời mỗi khung ==")
do
	local root, kept = holder(), ws.CurrentCamera
	local function moves(z: number, act: boolean): (number, number)
		local m = newMob("MangTinh", root)
		ws.CurrentCamera = { CFrame = CF.new(0, 7, z) }
		m:SetState("Walk")
		for _ = 1, 4 do m:Update(H) end
		local posed, slid = 0, 0
		if act then m:Act("Attack", 0.6) end
		for i = 1, 20 do
			local t0, p0 = m.t, m.parts[1].part.CFrame.Position
			m:SetPose(CF.new(0, 0, i * 0.1))
			m:Update(H)
			if m.t ~= t0 then posed += 1 end
			if m.parts[1].part.CFrame.Position ~= p0 then slid += 1 end
		end
		m:Destroy()
		return posed, slid
	end
	local p1, s1 = moves(20, false)
	local p2, s2 = moves(45, false)
	local p3 = moves(45, true)
	check("gần: đủ 20 khung", p1 == 20 and s1 == 20, p1)
	check("xa: 10 khung tính, 20 khung dời", p2 == 10 and s2 == 20, `{p2} / {s2}`)
	check("xa mà đang ra đòn: đủ 20 khung", p3 == 20, p3)
	ws.CurrentCamera = kept
end

print("== Đang mờ vì che người chơi mà bị hạ: vỏ tím không bung trước camera ==")
do
	local root, kept = holder(), ws.CurrentCamera
	local m = newMob("MangTinh", root)
	veilPlayer.LocalPlayer = { Character = { FindFirstChild = function() return { Position = V3.new(0, 3, 8) } end } }
	ws.CurrentCamera = { CFrame = CF.lookAt(V3.new(0, 6, -5), V3.new(0, 3, 8)) }
	for _ = 1, 40 do m:Update(H) end
	m:SetState("Purify")
	local clear, near = 1, false
	for _ = 1, 20 do
		m:Update(H)
		clear = math.min(clear, m.parts[1].part.Transparency)
		near = near or (m.parts[2].part.CFrame.Position - m.cf.Position).Magnitude < 20
	end
	check("thân vẫn mờ, vỏ vẫn cất", clear > 0.7 and not near, clear)
	m:Destroy()
	veilPlayer.LocalPlayer, ws.CurrentCamera = nil, kept
end

print("== Hiệu năng: 16 con mỗi khung ==")
do
	local root = holder()
	local mobs = {}
	for i = 1, 16 do
		local m = newMob(KINDS[i % 4 + 1], root)
		m:SetPose(CF.new(i * 5, 0, 0) * CF.Angles(0, i, 0))
		m:SetSpeed(4)
		m:SetState(if i % 3 == 0 then "Windup" else "Walk")
		table.insert(mobs, m)
	end
	for i = 1, 60 do for _, m in mobs do m:Update(H) end end
	local frames, t0 = 300, os.clock()
	for i = 1, frames do
		if i % 40 == 0 then for _, m in mobs do m:Act("Strike", 0.4); m:Hurt(V3.new(1, 0, 0), 0.6) end end
		for _, m in mobs do m:Update(H) end
	end
	local ms = (os.clock() - t0) / frames * 1000
	-- CFrame của lune chậm hơn Roblox nhiều lần và máy có lúc nghẽn: đo giá một phép nhân ngay lúc này rồi quy ra.
	-- Mốc quy đổi: 1,5 ms với phép nhân 0,15 us. Đo thật trong Studio (25/12): trung bình 0,65-1,0 ms, xấu nhất 2,3 ms.
	local a = CF.Angles(0.1, 0.2, 0.3)
	local t1 = os.clock()
	for _ = 1, 100000 do local _ = a * a end
	local mul = (os.clock() - t1) * 10
	check("16 con: dưới 1,5 ms mỗi khung (quy đổi)", ms * 0.15 / mul < 1.5, string.format("%.2f ms quy đổi, %.2f ms thô", ms * 0.15 / mul, ms))
	for _, m in mobs do m:Destroy() end
	check("hủy hết: không còn vật thể", count(root) == 0, count(root))
end

-- ---- Tre Trăm Đốt chen giữa camera và người: mờ đi, viền và mắt giấu sau camera; thoáng thì hiện lại; loài nhỏ cũng vậy
do
	local root = holder()
	local hero = { Position = V3.new(0, 3, 8) }
	veilPlayer.LocalPlayer = { Character = { FindFirstChild = function() return hero end } }
	local kept = ws.CurrentCamera
	local function run(kind: string, eye: any): (any, any)
		local m = newMob(kind, root)
		m:SetPose(CF.new())
		m:SetState("Idle")
		for _ = 1, 120 do m:Update(H) end -- mọc xong
		ws.CurrentCamera = { CFrame = CF.lookAt(eye, hero.Position) }
		for _ = 1, 30 do m:Update(H) end
		local body, lite, behind = nil, nil, true
		for _, item in m.parts do if item.lite then lite = item.part else body = item.part end end
		for _, e in m.eyes do behind = behind and e.part.CFrame.Position:Dot(ws.CurrentCamera.CFrame.LookVector) < -40 end
		return m, { clear = body.Transparency, hidden = behind and lite.CFrame.Position:Dot(ws.CurrentCamera.CFrame.LookVector) < -40 }
	end
	local m, look = run("TreTramDot", V3.new(0, 7, -5))
	check("Tre Trăm Đốt che camera: thân mờ 75%, mắt giấu sau camera", math.abs(look.clear - 0.75) < 0.01 and look.hidden, look.clear)
	ws.CurrentCamera = { CFrame = CF.lookAt(V3.new(0, 7, 20), hero.Position) }
	for _ = 1, 90 do m:Update(H) end
	local solid = true
	for _, item in m.parts do solid = solid and item.part.Transparency == 0 and (item.part.CFrame.Position.Magnitude < 3) == not item.lite end
	check("hết che: hiện lại thân, bản gọn vẫn cất", solid)
	-- xa trên 62 stud đổi sang bản gọn, lại gần dưới 56 mới đổi về; máy nhẹ chỉ có bản gọn
	local function shown(mob: any): string
		local names = {}
		for _, item in mob.parts do
			if (item.part.CFrame.Position - mob.cf.Position).Magnitude < 20 then table.insert(names, item.part.Name) end
		end
		return table.concat(names, "+")
	end
	for _, step in { { 40, "body" }, { 60, "body" }, { 70, "lite" }, { 58, "lite" }, { 50, "body" } } do
		ws.CurrentCamera = { CFrame = CF.lookAt(V3.new(0, 7, step[1]), V3.zero) }
		m:Update(H)
		check(`cách {step[1]} stud thấy đúng một bản: {step[2]}`, shown(m) == step[2], shown(m))
	end
	local cheap = newMob("MangTinh", root, "Light")
	cheap:Update(H)
	check("mức Nhẹ: chỉ dựng bản gọn, vẫn hiện khi ở gần", #cheap.parts == 1 and shown(cheap) == "lite", shown(cheap))
	cheap:Destroy()
	local small, plain = run("TreGay", V3.new(0, 7, -5))
	-- đổi 25/12 theo điều phối: quái đã to gấp rưỡi, vài con vây sau lưng là che kín người chơi nên phải mờ
	check("quái nhỏ che đường nhìn: mờ", math.abs(plain.clear - 0.75) < 0.01, plain.clear)
	ws.CurrentCamera = { CFrame = CF.lookAt(V3.new(0, 7, 24), hero.Position) }
	for _ = 1, 90 do small:Update(H) end
	check("quái nhỏ đứng trước mặt người chơi: không mờ", small.parts[1].part.Transparency == 0)
	m:Destroy()
	small:Destroy()
	veilPlayer.LocalPlayer, ws.CurrentCamera = nil, kept
end

print(string.format("\nĐạt %d, lỗi %d", passed, failed))
if failed > 0 then process.exit(1) end
