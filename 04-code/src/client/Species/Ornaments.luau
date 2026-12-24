--!strict
-- Ornaments: phụ kiện của rồng, đi theo xương và chuyển động bằng lò xo, dây mềm. Độ hiếm càng cao càng lộng lẫy:
--   Hiếm: dây lụa + chuông đồng. Sử thi: kiềng đồng + vòng sừng. Huyền thoại: thêm mào lơ lửng + dải lụa.
--   Thần thoại: quạt lớn sau đầu + dải lụa dài + bảo vật bay quanh (riêng rồng lớn nhường vòng ngoài cho Aura).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local Shared = ReplicatedStorage:WaitForChild("DBB")
local MeshLoader = require(Shared:WaitForChild("MeshLoader") :: any) :: any
local Fit = require(script.Parent.Fit)
local Palettes = require(script.Parent.Palettes)
local Recolor = require(script.Parent.Recolor)

local Ornaments = {}

local sin, cos, exp, clamp, pi = math.sin, math.cos, math.exp, math.clamp, math.pi
local LINKS = 8 -- số đốt của dải lụa
local FAR_HIDE, FAR_SHOW = 230, 210
local STEP = 1 / 60

type Stage = { crest: Vector3, crestScale: number, fanScale: number, bell: number, sash: number, wide: number, orbit: number, treasure: number, orbiters: number, sashes: number }
-- crest: tâm mào trong hệ mesh lúc đứng nghỉ. sash: chiều dài dải lụa (stud).
local STAGE: { [string]: Stage } = {
	Baby = { crest = Vector3.new(0, 2.50, -0.18), crestScale = 1.52, fanScale = 1.36, bell = 0.40, sash = 2.1, wide = 1, orbit = 1.9, treasure = 0.62, orbiters = 2, sashes = 2 },
	Youth = { crest = Vector3.new(0, 6.15, -1.95), crestScale = 2.45, fanScale = 2.25, bell = 0.66, sash = 4.6, wide = 1, orbit = 3.4, treasure = 1.05, orbiters = 3, sashes = 2 },
	Adult = { crest = Vector3.new(0, 14.5, -3.7), crestScale = 3.5, fanScale = 4.0, bell = 1.55, sash = 11, wide = 1, orbit = 0, treasure = 0, orbiters = 0, sashes = 4 },
}
local HALO = { Fire = "OrnHaloFire", Ice = "OrnHaloIce", Storm = "OrnHaloStorm", Wind = "OrnHaloWind" } :: { [string]: string }
local FAN = { Fire = "OrnFanFire", Ice = "OrnFanIce", Storm = "OrnFanStorm", Wind = "OrnFanWind" } :: { [string]: string }
local TREASURE = { Fire = "OrnLacBird", Ice = "OrnJade", Storm = "OrnAxe", Wind = "OrnBamboo" } :: { [string]: string }

--------------------------------------------------------------- dựng mesh theo cỡ
-- Không đổi Size của MeshPart có xương; thay vào đó nhân sẵn tỉ lệ vào dữ liệu rồi dựng, mỗi cỡ dựng một lần.
local scaled: { [string]: any } = {}
local function dataOf(name: string, k: number): any
	local key = `{name}@{math.floor(k * 1000 + 0.5)}`
	if scaled[key] then
		return scaled[key]
	end
	local source = (require :: any)(Shared:WaitForChild("MeshData"):WaitForChild(name))
	local mesh = table.clone(source.mesh)
	mesh.scale *= k
	local bones: { any }? = nil
	if source.bones then
		local list = {}
		for i, b in source.bones do
			list[i] = { name = b.name, parent = b.parent, pos = { b.pos[1] * k, b.pos[2] * k, b.pos[3] * k } }
		end
		bones = list
	end
	scaled[key] = { mesh = mesh, bones = bones }
	return scaled[key]
end

--------------------------------------------------------------- theo dõi một xương của rồng
type Tracker = { part: MeshPart, chain: { Bone }, base: { CFrame } }
local function track(part: MeshPart, name: string): Tracker?
	local bone = part:FindFirstChild(name, true)
	if not bone or not bone:IsA("Bone") then
		return nil
	end
	local chain: { Bone }, base: { CFrame } = {}, {}
	local at: Instance? = bone
	while at and at:IsA("Bone") do
		table.insert(chain, 1, at :: Bone)
		table.insert(base, 1, (at :: Bone).CFrame)
		at = at.Parent
	end
	return { part = part, chain = chain, base = base }
end
local function worldOf(t: Tracker): CFrame
	local cf = t.part.CFrame
	for i, bone in t.chain do
		cf = cf * t.base[i] * bone.Transform
	end
	return cf
end

type Item = { step: (dt: number, now: number, speed: number) -> (), heavy: boolean? }

local function place(part: MeshPart, cf: CFrame)
	part:PivotTo(cf)
end
local function bonesOf(part: MeshPart): { [string]: Bone }
	local out: { [string]: Bone } = {}
	for _, item in part:GetDescendants() do
		if item:IsA("Bone") then
			out[item.Name] = item :: Bone
		end
	end
	return out
end

-- Dải lụa: chuỗi hạt verlet, bay lượn như dải lụa tiên nữ rồi uốn mesh theo
local function sash(part: MeshPart, length: number, anchor: () -> CFrame, out: Vector3, seed: number, floorOf: () -> number): Item
	local bones = bonesOf(part)
	local seg = length / LINKS
	local p: { Vector3 }, old: { Vector3 } = {}, {}
	local list: { Bone } = {}
	for i = 1, LINKS do
		list[i] = bones["R" .. i]
	end
	local placed, acc = false, 0
	local function reset(a: CFrame)
		for i = 1, LINKS + 1 do
			p[i] = a.Position + a:VectorToWorldSpace(out) * seg * (i - 1)
			old[i] = p[i]
		end
	end
	return {
		heavy = true,
		step = function(dt: number, now: number, speed: number)
			local a = anchor()
			if not placed or (a.Position - p[1]).Magnitude > length * 1.5 then
				placed = true
				reset(a)
			end
			acc = math.min(acc + dt, 3 * STEP)
			local floor = floorOf()
			local flow, side = a:VectorToWorldSpace(out), a.RightVector
			while acc >= STEP do
				acc -= STEP
				local moving = clamp(speed / 20, 0, 1)
				for i = 2, LINKS + 1 do
					local f = (i - 1) / LINKS
					-- gió giữ dải lụa bồng bềnh phía sau: sóng lớn chạy từ gốc ra ngọn, thêm nếp nhỏ
					local w1 = sin(now * 2.3 - f * 5.6 + seed) * (0.25 + 0.95 * f)
					local w2 = sin(now * 1.5 - f * 3.2 + seed * 1.7) * (0.2 + 1.0 * f)
					local flutter = sin(now * 9 - f * 9 + seed) * 0.30 * moving
					local force = (flow * (4.2 - 2.2 * f + 3 * moving) + Vector3.yAxis * (w1 * 6 - 3.4 * f + flutter * 5) + side * (w2 * 4.2 + flutter * 3)) * (length * 0.62)
					local v = (p[i] - old[i]) * 0.93
					old[i] = p[i]
					local n = p[i] + v + force * STEP * STEP
					if n.Y < floor then
						n = Vector3.new(n.X, floor + (floor - n.Y) * 0.1, n.Z)
					end
					p[i] = n
				end
				p[1] = a.Position
				for _ = 1, 3 do
					for i = 1, LINKS do
						local d = p[i + 1] - p[i]
						local m = d.Magnitude
						if m > 1e-5 then
							local fix = d * ((m - seg) / m)
							if i == 1 then
								p[2] -= fix
							else
								p[i] += fix * 0.5
								p[i + 1] -= fix * 0.5
							end
						end
					end
				end
			end
			p[1] = a.Position
			local up = if out.X < 0 then -side else side -- bản lụa đứng, nhìn ngang thấy trọn mặt
			local previous: CFrame? = nil
			for i = 1, LINKS do
				local d = p[i + 1] - p[i]
				d = if d.Magnitude > 1e-5 then d.Unit else flow
				local x = up:Cross(d)
				x = if x.Magnitude > 1e-3 then x.Unit else side
				up = d:Cross(x)
				local frame = CFrame.fromMatrix(Vector3.zero, x, up, d)
				if previous then
					local bone = list[i]
					if bone then
						bone.Transform = previous:ToObjectSpace(frame)
					end
				else
					place(part, frame + p[1])
				end
				previous = frame
			end
		end,
	}
end

--------------------------------------------------------------- mặc đồ cho một con rồng
export type Dress = { Update: (self: any, dt: number) -> (), Destroy: (self: any) -> () }
local EMPTY: Dress = { Update = function() end, Destroy = function() end }
Ornaments.EMPTY = EMPTY

local function build(dragon: any, element: string, rarity: string, stage: string, id: string): Dress
	local fit, size = Fit[stage] and Fit[stage][element], STAGE[stage]
	local species = Palettes.SPECIES[id]
	local model: Model? = dragon.model
	if not fit or not size or not species or not model then
		return EMPTY
	end
	local body = model.PrimaryPart :: any
	if not body then
		return EMPTY
	end
	local neck, head = track(body, fit.neckBone), track(body, "Head")
	if not neck or not head then
		return EMPTY
	end
	local player: any = Players.LocalPlayer
	local quality = player and player:GetAttribute("VfxQuality") or "High"
	local rank = table.find(Palettes.RARITIES, rarity) or 1
	local look = { key = "orn" .. id, recolor = Recolor.ornament(species.metal, species.silk, species.ink) }
	local folder = Instance.new("Folder")
	folder.Name = "Ornaments"
	local items: { Item } = {}
	local function add(name: string, k: number): MeshPart
		local part: MeshPart = MeshLoader.create(dataOf(name, k), "mesh", look)
		part.Name = name
		part.CastShadow = false
		part.Parent = folder
		return part
	end

	-- hệ tọa độ quanh cổ: trục Y dọc cổ, -Z ra trước ngực
	local axis: Vector3 = fit.neckAxis
	local front = Vector3.xAxis:Cross(axis).Unit
	front = if front.Z < 0 then front else -front
	local ring = CFrame.fromMatrix(fit.neck, Vector3.xAxis, axis, -front)
	local radius = (fit.neckX + fit.neckZ) * 0.5 * (if rank >= 3 then 1.04 else 1.06)
	local headCf, neckCf = CFrame.identity, CFrame.identity
	local function collar(): CFrame
		return neckCf * ring
	end

	if rank == 2 then
		local cord = add("OrnCord", radius)
		items[#items + 1] = { step = function() place(cord, collar()) end }
		-- chuông: con lắc thật, chạm ngực thì dội lại
		local bell = add("OrnBell", size.bell)
		local hang = CFrame.new(0, -0.16 * radius, -1.16 * radius)
		local long = size.bell * 0.75
		local pos, last, ready = Vector3.zero, Vector3.zero, false
		items[#items + 1] = {
			step = function(dt: number, _now: number, _speed: number)
				local c = collar()
				local top = (c * hang).Position
				if not ready or (pos - top).Magnitude > long * 4 then
					ready = true
					pos, last = top - Vector3.new(0, long, 0), top - Vector3.new(0, long, 0)
				end
				local n = clamp(math.ceil(dt / STEP), 1, 4)
				local h = dt / n
				for _ = 1, n do
					local v = (pos - last) * (1 - 2.2 * h)
					last = pos
					pos += v + Vector3.new(0, -34 * size.bell / 0.4, 0) * h * h
					local d = pos - top
					pos = top + d.Unit * long
					local inside = (pos - top):Dot(c.LookVector)
					if inside < 0.10 * long then
						pos += c.LookVector * (0.10 * long - inside)
					end
				end
				local down = (pos - top).Unit
				local x = down:Cross(c.LookVector)
				x = if x.Magnitude > 0.05 then x.Unit else c.RightVector
				place(bell, CFrame.fromMatrix(top, -x, -down))
			end,
		}
	elseif rank >= 3 then
		local band = add("OrnCollar", radius)
		items[#items + 1] = { step = function() place(band, collar()) end }
		local k = fit.hornR * 1.12
		for side = -1, 1, 2 do
			local part = add("OrnHornRing", k)
			local up = Vector3.new(fit.hornAxis.X * -side, fit.hornAxis.Y, fit.hornAxis.Z)
			local at = Vector3.new(fit.horn.X * -side, fit.horn.Y, fit.horn.Z)
			local x = up:Cross(Vector3.zAxis).Unit
			local seat = CFrame.fromMatrix(at + up * k * 0.5, x, up)
			items[#items + 1] = { step = function() place(part, headCf * seat) end }
		end
	end

	if rank >= 4 then
		-- mào lơ lửng sau đầu: bám đầu bằng lò xo nên luôn trễ một nhịp
		local mythic = rank >= 5
		local crest = add(if mythic then FAN[element] else HALO[element], if mythic then size.fanScale else size.crestScale)
		local bones = bonesOf(crest)
		local seat = CFrame.new(size.crest - fit.head - (if mythic then Vector3.new(0, 0.2 * size.fanScale, 0) else Vector3.zero)) * CFrame.Angles(math.rad(if stage == "Adult" then -16 else -9), 0, 0)
		local pos, vel, rot, ready = Vector3.zero, Vector3.zero, CFrame.identity, false
		local spread, spreadVel = 0, 0
		local spin = 0
		items[#items + 1] = {
			step = function(dt: number, now: number, speed: number)
				local goal = headCf * seat
				local at = goal.Position + goal.UpVector * sin(now * 1.7) * 0.045 * size.crestScale
				if not ready or (pos - at).Magnitude > size.crestScale * 3 then
					ready = true
					pos, vel, rot = at, Vector3.zero, goal.Rotation
				end
				local w = 17
				local e = exp(-w * dt)
				local d = pos - at
				local t = (vel + d * w) * dt
				pos = at + (d + t) * e
				vel = (vel - t * w) * e
				-- không để tụt quá xa khi rồng lao nhanh
				local lag = pos - at
				local far = size.crestScale * 0.30
				if lag.Magnitude > far then
					pos = at + lag.Unit * far
				end
				rot = rot:Lerp(goal.Rotation, 1 - exp(-10 * dt))
				-- quạt xòe khi mừng, gầm, phun; khép lại khi lướt nhanh hoặc ngủ
				local state = dragon.state
				local open = if state == "Sleep" or state == "Bow" then -0.42
					elseif state == "Roar" or state == "Happy" or state == "Breath" then 0.10
					elseif dragon.ridden then -0.34 -- có người cưỡi: khép bớt cho khỏi che tầm nhìn
					else -0.34 * clamp((speed - 12) / 30, 0, 1)
				local n = math.max(1, math.ceil(dt / 0.02))
				local h = dt / n
				for _ = 1, n do
					spreadVel += ((open - spread) * 90 - spreadVel * 9) * h
					spread += spreadVel * h
				end
				if mythic then
					for i = 1, 9 do
						local bone = bones["B" .. i]
						if bone then
							local from = bone.CFrame.Position
							local angle = math.atan2(from.X, from.Y)
							local wave = sin(now * 2.1 - math.abs(angle) * 1.6 + i * 0.2)
							bone.Transform = CFrame.Angles(0, 0, -angle * spread + sin(now * 1.3 + i) * 0.018)
								* CFrame.fromAxisAngle(Vector3.new(cos(angle), -sin(angle), 0), 0.07 * wave + spread * -0.5)
						end
					end
				elseif element == "Fire" then
					spin += dt * 0.35 -- vành nhật hoa quay chậm
				end
				place(crest, CFrame.new(pos) * rot * CFrame.Angles(0, 0, spin + sin(now * 0.9) * 0.03))
			end,
		}
	end

	if rank >= 4 and quality ~= "Light" then
		local count = if quality == "High" and rank >= 5 then size.sashes elseif stage == "Adult" and rank >= 5 then 4 else 2
		local feather = rank >= 5 and element == "Fire"
		local function floorOf(): number
			return (body.CFrame * body.PivotOffset).Position.Y + 0.05
		end
		for i = 1, count do
			local side = if i % 2 == 1 then -1 else 1
			local upper = i > 2
			local length = size.sash * (if upper then 0.74 else 1) * (if rank >= 5 then 1.12 else 1)
			local part = add((if feather then "OrnPlume" else "OrnRibbon") .. (if stage == "Adult" then "Slim" else ""), length)
			local seat = ring * CFrame.new(side * radius * (if upper then 0.62 else 1.02), radius * 0.10, radius * (if upper then 0.92 else 0.42))
			-- hướng bay lấy theo hệ thân (không theo cổ) để dải lụa luôn chảy về đuôi
			local out = Vector3.new(side * (if upper then 0.55 else 0.80), if upper then 0.62 else 0.30, 1).Unit
			items[#items + 1] = sash(part, length, function()
				return body.CFrame.Rotation + (neckCf * seat).Position
			end, out, i * 1.9, floorOf)
		end
	end

	if rank >= 5 and quality ~= "Light" and size.orbiters > 0 then
		local count = if quality == "High" then size.orbiters else 1
		local center: Vector3? = nil
		local turn = 0
		for i = 1, count do
			local part = add(TREASURE[element], size.treasure)
			local bones = bonesOf(part)
			local phase = i / count * 2 * pi
			items[#items + 1] = {
				step = function(dt: number, now: number, speed: number)
					local at = neckCf.Position
					if i == 1 then
						local c = center
						center = if c and (c - at).Magnitude < size.orbit * 3 then c:Lerp(at, 1 - exp(-6 * dt)) else at
						turn += dt * (0.85 + clamp(speed / 40, 0, 1) * 0.8)
					end
					local a = turn + phase
					local r = size.orbit * (1 + 0.10 * sin(now * 0.8 + i * 2))
					local y = size.orbit * (0.10 + 0.24 * sin(now * 1.25 + i * 2.4))
					local here = (center :: Vector3) + Vector3.new(cos(a) * r, y, sin(a) * r)
					if element == "Fire" then -- chim Lạc bay theo vòng, nghiêng cánh vào trong
						local flap = sin(now * 7.5 + i * 2)
						place(part, CFrame.lookAt(here, here + Vector3.new(-sin(a), 0.22 * cos(now * 1.25 + i * 2.4), cos(a))) * CFrame.Angles(0, 0, -0.30))
						local left: Bone?, right: Bone? = bones.WingL, bones.WingR
						if left and right then
							left.Transform = CFrame.Angles(0, 0, -(0.18 + 0.55 * flap))
							right.Transform = CFrame.Angles(0, 0, 0.18 + 0.55 * flap)
						end
					else
						local tilt = if element == "Storm" then 0.25 else 0.12
						place(part, CFrame.new(here) * CFrame.Angles(0, -a - pi / 2 + sin(now * 0.7 + i) * 0.5, 0) * CFrame.Angles(tilt * sin(now * 1.4 + i), 0, tilt * cos(now * 1.1 + i * 1.7)))
					end
				end,
			}
		end
	end

	folder.Parent = model
	local now, speed = math.random() * 20, 0
	local before: Vector3? = nil
	local hidden = false
	local frame, owed = 0, 0
	return {
		-- Gọi mỗi khung, SAU dragon:Update(dt)
		Update = function(_, dt: number)
			dt = clamp(dt, 0, 0.1)
			if dt <= 0 then
				return
			end
			local at = body.CFrame.Position
			local camera = Workspace.CurrentCamera
			local away = if camera then (camera.CFrame.Position - at).Magnitude else 0
			if hidden and away < FAR_SHOW then
				hidden = false
				folder.Parent = model
			elseif not hidden and away > FAR_HIDE then
				hidden = true
				folder.Parent = nil
			end
			if hidden then
				before = at
				return
			end
			now += dt
			local moved = if before then (at - before).Magnitude / dt else 0
			before = at
			speed += (math.min(moved, 80) - speed) * (1 - exp(-8 * dt))
			neckCf, headCf = worldOf(neck), worldOf(head)
			-- rồng ở xa: dải lụa tính cách khung cho nhẹ máy
			frame += 1
			owed += dt
			local rest = away > 70 and frame % 2 == 1
			for _, item in items do
				if not item.heavy then
					item.step(dt, now, speed)
				elseif not rest then
					item.step(owed, now, speed)
				end
			end
			if not rest then
				owed = 0
			end
		end,
		Destroy = function()
			table.clear(items)
			folder:Destroy()
		end,
	}
end

function Ornaments.dress(dragon: any, speciesId: string?, stage: string): Dress
	local element, rarity = string.match(speciesId or "", "^(%u%l+)(%u%l+)$")
	if not element or not rarity or rarity == "Common" or not Palettes.SPECIES[speciesId :: string] then
		return EMPTY
	end
	local ok, result = pcall(build, dragon, element, rarity, stage, speciesId :: string)
	if ok then
		return result :: Dress
	end
	warn(`[DBB] Ornaments {speciesId}: {result}`)
	return EMPTY
end

return Ornaments
