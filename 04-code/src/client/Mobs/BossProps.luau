--!strict
-- Đồ đi cùng đòn của Mộc Tinh. Mỗi hàm trả handle { Stop, Update(dt), done }; người gọi chạy Update mỗi khung tới khi done.
--  rootRun(from, to, seconds, parent): rễ chạy nhấp nhô dưới đất tới `to`, trồi lên ĐÚNG lúc hết `seconds` (hitAt)
--  bind(getCFrame, seconds, parent): rễ quấn quanh chân người
--  thornRing(center, radius, gaps, seconds, opts): sóng gai lan đều từ tâm ra `radius` trong `seconds`, chừa khe. Góc khe và
--    bề dày theo đúng CombatRules.ringHit: độ, so với hướng yaw, vùng trúng là từ mép ngoài vào trong `width`.
-- Cách dùng gọn: BossProps.onAct(act, now, from, parent) khi nhận MobAct, BossProps.step(dt) mỗi khung.
-- Có thể yield lúc dựng lần đầu, nên gọi trong task.spawn. BossProps.preload() dựng sẵn.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local Shared = ReplicatedStorage:WaitForChild("DBB")
local MeshLoader = require(Shared:WaitForChild("MeshLoader") :: any) :: any
local BossAnimator = require(script.Parent.BossAnimator)

local BossProps = {}
export type Handle = { Stop: (any) -> (), Update: (any, dt: number) -> (), done: boolean }
export type Gap = { angle: number, width: number }

local V3, CF = Vector3.new, CFrame.new
local sin, cos, rad, clamp, min, max, floor, pi = math.sin, math.cos, math.rad, math.clamp, math.min, math.max, math.floor, math.pi
local HIDDEN = CF(0, -5000, 0)
local ROOT_POOL, THORN_POOL = 10, 200 -- giữ lại để đòn sau khỏi dựng
local HOLD, SINK = 0.55, 0.35 -- rễ đứng lại rồi rút xuống

local function smooth(x: number): number
	x = clamp(x, 0, 1)
	return x * x * (3 - 2 * x)
end
local function outq(x: number): number
	return 1 - (1 - clamp(x, 0, 1)) ^ 3
end

---------------------------------------------------------------------- kho dùng lại
local rootPool: { any } = {}
local thornPool: { MeshPart } = {}
local thornMaster: MeshPart? = nil

local function takeRoot(parent: Instance): any
	local mob = table.remove(rootPool)
	if mob then
		mob.model.Parent = parent
		return mob
	end
	return BossAnimator.new("ReTroi", parent, "Light")
end
local function giveRoot(mob: any)
	mob:SetShape(nil)
	if #rootPool < ROOT_POOL then
		mob.model.Parent = nil
		table.insert(rootPool, mob)
	else
		mob:Destroy()
	end
end
local function takeThorn(parent: Instance): MeshPart
	local part = table.remove(thornPool)
	if not part then
		if not thornMaster then
			local data = (require :: any)(Shared:WaitForChild("MeshData"):WaitForChild("BossThorn"))
			thornMaster = MeshLoader.create(data, "mesh", nil)
		end
		part = (thornMaster :: MeshPart):Clone()
	end
	local thorn = part :: MeshPart
	thorn:PivotTo(HIDDEN)
	thorn.Parent = parent
	return thorn
end
local function giveThorns(list: { MeshPart })
	for _, part in list do
		if #thornPool < THORN_POOL then
			part.Parent = nil
			table.insert(thornPool, part)
		else
			part:Destroy()
		end
	end
	table.clear(list)
end

function BossProps.preload(parent: Instance)
	giveRoot(takeRoot(parent))
	giveThorns({ takeThorn(parent) })
end

---------------------------------------------------------------------- rễ chạy
function BossProps.rootRun(from: Vector3, to: Vector3, seconds: number, parent: Instance): Handle
	local flat = V3(to.X - from.X, 0, to.Z - from.Z)
	local length = flat.Magnitude
	local dir = if length > 0.1 then flat.Unit else V3(0, 0, -1)
	local mob = takeRoot(parent)
	local thorns: { MeshPart } = {}
	for i = 1, 4 do -- vuốt gai trồi cùng rễ quanh điểm trúng
		thorns[i] = takeThorn(parent)
	end
	local t, dust, burst = 0, 0, false
	local startCF = CFrame.lookAt(from, from + dir)
	local endCF = CF(to) * startCF.Rotation
	local dive = 0.16 -- trước khi trồi: chui hẳn xuống
	local run = max(seconds - dive, 0.05)
	-- thân rễ luồn theo đường: đốt nào cũng ở trên một sóng đứng yên so với mặt đất, nên thấy rễ "bơi" qua đất
	local head = 0
	local function crawl(i: number, count: number): Vector3
		local s = head - (count - i) * 1.15
		local under = if s < 0.5 then -2.5 else 0
		local down = smooth((t - run + 0.1) / dive) * 4
		return V3(sin(s * 0.33) * 0.9, sin(s * 0.5) * 2.1 - 0.4 + under - down, -s)
	end
	local function claw(i: number, count: number, now: number, _s: number): Vector3
		local u = (i - 1) / (count - 1)
		local up = outq((t - seconds + 0.05) / 0.13) * (1 - smooth((t - seconds - HOLD) / SINK))
		local bend = 2.6 * u * u * (1 + 0.12 * sin(now * 9))
		return V3(sin(u * 5 + now * 3) * 0.5 * u, -13.5 * (1 - up) + u * 9.5 - bend * 0.5, -bend * u)
	end
	local self: any = { done = false }
	function self.Stop()
		if not self.done then
			self.done = true
			giveRoot(mob)
			giveThorns(thorns)
		end
	end
	function self.Update(_: any, dt: number)
		if self.done then
			return
		end
		t += dt
		if t < seconds - 0.05 then
			head = (length + 1) * min(t / run, 1)
			mob:SetShape(crawl)
			mob:SetPose(startCF)
			dust -= dt
			if dust <= 0 then
				dust = 0.09
				mob:Dust(from + dir * min(head, length), 0.12)
			end
		else
			mob:SetShape(claw)
			mob:SetPose(endCF)
			local up = outq((t - seconds + 0.05) / 0.12) * (1 - smooth((t - seconds - HOLD) / SINK))
			for i, part in thorns do
				local a = i * pi / 2 + 0.6
				part:PivotTo(CF(to + V3(sin(a) * 2, -2.6 - 5 * (1 - up), cos(a) * 2)) * CFrame.Angles(0, a, 0) * CFrame.Angles(0.35, 0, 0))
			end
			if not burst then
				burst = true
				mob:Dust(to, 0.35)
			end
		end
		mob:Update(dt)
		if t > seconds + HOLD + SINK then
			self.Stop()
		end
	end
	return self
end

---------------------------------------------------------------------- rễ quấn chân
function BossProps.bind(getCFrame: () -> CFrame?, seconds: number, parent: Instance): Handle
	local mob = takeRoot(parent)
	local t = 0
	local function coil(i: number, count: number, now: number, _s: number): Vector3
		local u = (i - 1) / (count - 1)
		local on = outq(t / 0.18) * (1 - smooth((t - seconds) / 0.3))
		local a = u * 2.2 * 2 * pi * on + sin(now * 7) * 0.05
		local r = 1.75 - 0.25 * u + sin(now * 11 + u * 6) * 0.05
		return V3(cos(a) * r, -5.5 * (1 - on) + u * 4.6 * on - 0.3, sin(a) * r)
	end
	mob:SetShape(coil)
	local self: any = { done = false }
	function self.Stop()
		if not self.done then
			self.done = true
			giveRoot(mob)
		end
	end
	function self.Update(_: any, dt: number)
		if self.done then
			return
		end
		t += dt
		local cf = getCFrame()
		if not cf or t > seconds + 0.3 then
			self.Stop()
			return
		end
		mob:SetPose(cf)
		mob:Update(dt)
	end
	return self
end

---------------------------------------------------------------------- vòng gai
type Slot = { x: number, z: number, angle: number, every: number, tilt: CFrame }
local SPACING = 4.6 -- khoảng cách hai gai ở vành ngoài cùng

function BossProps.thornRing(center: Vector3, radius: number, gaps: { Gap }?, seconds: number, opts: { yaw: number?, width: number?, parent: Instance }): Handle
	local width, yaw = opts.width or 3, opts.yaw or 0
	local fx, fz = -sin(yaw), -cos(yaw)
	local count = max(8, floor(2 * pi * radius / SPACING / 4 + 0.5) * 4)
	local slots: { Slot } = {}
	for i = 0, count - 1 do
		local a = i / count * 360
		local open = false
		for _, gap in gaps or {} do
			if math.abs((a - gap.angle + 180) % 360 - 180) <= gap.width / 2 then
				open = true
				break
			end
		end
		if not open then
			local r = rad(a) -- cùng chiều với CombatRules.ringHit
			local x, z = fx * cos(r) - fz * sin(r), fz * cos(r) + fx * sin(r)
			local face = CFrame.lookAt(Vector3.zero, V3(x, 0, z))
			-- vành còn nhỏ thì chỉ mọc 1 trong 4, rồi 1 trong 2 gai để không chồng nhau
			table.insert(slots, { x = x, z = z, angle = a, every = if i % 4 == 0 then 4 elseif i % 2 == 0 then 2 else 1, tilt = face * CFrame.Angles(-0.28 - 0.12 * (i % 3), i * 2.1, 0) })
		end
	end
	-- mỗi khe góc có hai gai thay phiên: gai trước chưa rút hết thì gai sau đã trồi ở bậc kế
	local parts: { MeshPart }, frames: { CFrame } = {}, {}
	for k = 1, #slots * 2 do
		parts[k] = takeThorn(opts.parent)
		frames[k] = HIDDEN
	end
	local offset = if parts[1] then parts[1].PivotOffset:Inverse() else CFrame.identity
	local speed = radius / max(seconds, 0.05)
	local t = 0
	local self: any = { done = false }
	function self.Stop()
		if not self.done then
			self.done = true
			giveThorns(parts)
		end
	end
	function self.Update(_: any, dt: number)
		if self.done then
			return
		end
		t += dt
		local front = speed * t -- mép ngoài vùng trúng
		if front > radius + width * 2 then
			self.Stop()
			return
		end
		local bandNow = floor(front / width)
		for i, s in slots do
			for j = 0, 1 do
				local k = (i - 1) * 2 + j + 1
				local band = bandNow - ((bandNow - j) % 2) -- gai chẵn đứng ở bậc chẵn, gai lẻ ở bậc lẻ
				local r = (band + 0.5) * width
				local dense = r / radius
				local shown = r <= radius and r > width * 0.6 and (s.every == 4 or (s.every == 2 and dense > 0.25) or dense > 0.5)
				if shown then
					local x = (front - band * width) / width -- 0: mép ngoài vừa chạm; 1..2: đã đi qua
					local up = outq(x / 0.35) * (1 - smooth((x - 1) / 0.9))
					frames[k] = CF(center.X + s.x * r, center.Y - 7.5 * (1 - up), center.Z + s.z * r) * s.tilt * offset
				else
					frames[k] = HIDDEN
				end
			end
		end
		Workspace:BulkMoveTo(parts :: any, frames, Enum.BulkMoveMode.FireCFrameChanged)
	end
	return self
end

---------------------------------------------------------------------- nối với MobAct
local playing: { Handle } = {}

-- now: giờ server; from: chân boss. Đòn khác Ring/Roots/Root thì bỏ qua.
function BossProps.onAct(act: any, now: number, from: Vector3, parent: Instance)
	local clock = os.clock()
	if act.act == "Ring" then
		task.spawn(function()
			local ring = BossProps.thornRing(act.origin, act.range, act.points, act.hitAt - act.at, { yaw = act.yaw, width = act.radius, parent = parent })
			ring:Update(now - act.at + os.clock() - clock) -- bù trễ mạng và lúc dựng
			table.insert(playing, ring)
		end)
	elseif (act.act == "Roots" or act.act == "Root") and act.range > 0 then
		task.spawn(function()
			BossProps.preload(parent) -- dựng trước rồi mới tính giờ còn lại
			table.insert(playing, BossProps.rootRun(from, act.origin, math.max(act.hitAt - now - (os.clock() - clock), 0.1), parent))
		end)
	end
end

function BossProps.step(dt: number)
	for i = #playing, 1, -1 do
		playing[i]:Update(dt)
		if playing[i].done then
			table.remove(playing, i)
		end
	end
end

return BossProps
