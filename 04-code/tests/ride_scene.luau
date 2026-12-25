-- Diễn thử một màn cưỡi hoàn chỉnh bằng module thật: nhân vật vật lý, rồng, người. Dùng chung cho kiểm thử và dựng ảnh.
local lib = require("./ride_lib")
local CF, V3 = lib.CFrame, lib.Vector3
local Pose, Style, Choreo = lib.rider("RiderPose"), lib.rider("RideStyle"), lib.rider("MountChoreo")
local Scene = {}
Scene.__index = Scene
function Scene.new(o)
	local d = lib.dragon(o.kind, o.element or "Fire")
	local rig = Pose.defaultRig()
	local self = setmetatable({ kind = o.kind, d = d, dragon = d.dragon, rig = rig, body = Pose.newBody(rig), t = 0, events = {}, velocity = V3.zero, accel = V3.zero, pose = o.dragonAt or CF.new(7.5, 0, 1.2), root = o.root or CF.new(0, 3, 0), flying = false }, Scene)
	d.inner.seed, d.inner.wave, d.inner.stride = 3, 1, 0.3 -- pha nhịp thở, sóng thân, bước chân cố định để so sánh giữa các lần chạy
	self.dragon:SetTarget(self.pose)
	self.dragon:SetState("Idle")
	for _ = 1, 60 do d.advance(1 / 60) end
	self.seat = self.pose:PointToObjectSpace(self.dragon:GetSeat().Position) + Style.offset(o.kind, rig)
	self.style = Style.new(rig)
	Pose.seed(self.body, self.root)
	return self
end
function Scene:mount(o)
	o = o or {}
	self.choreo = Choreo.start({ kind = self.kind, rig = self.rig, style = self.style, root = self.root, velocity = o.velocity or V3.zero, dragon = self.pose, seat = self.seat,
		floor = if o.air then nil else 0, ground = function() return 0 end, reduced = o.reduced == true, late = o.late == true, quick = o.quick == true })
	self.mounted, self.blend = true, 0
	return self.choreo
end
function Scene:dismount()
	self.mounted, self.choreo = false, nil
	self.leave = Choreo.dismount(self.kind, -1, false)
	local push, fall = Choreo.hop(self.kind, -1)
	local _, yaw = self.root:ToOrientation()
	self.root = CF.new(self.root.Position) * CF.Angles(0, yaw, 0)
	self.push, self.fall = CF.Angles(0, yaw, 0):VectorToWorldSpace(push), fall
end
-- input: { velocity, breath, flying }
function Scene:step(dt, input)
	input = input or {}
	self.t += dt
	local state
	if self.leave then
		if self.root.Position.Y > 3 or self.push.Y > 0 then
			-- tích phân đúng như RideController.stepHop, chạm đất thì dừng ở đúng điểm chạm trong khung hình (không theo khung)
			local p0 = self.root.Position
			local p1 = p0 + self.push * dt - V3.new(0, 0.5 * self.fall * dt * dt, 0)
			self.push -= V3.new(0, self.fall * dt, 0)
			if self.push.Y < 0 then -- đáp mềm như RideController.stepHop
				local vy0 = self.push.Y + self.fall * dt
				local vy = math.max(self.push.Y, -math.sqrt(2 * 150 * math.max(p1.Y - 3, 0) + 64))
				p1 = V3.new(p1.X, p0.Y + (vy0 + vy) / 2 * dt, p1.Z)
				local slow = if p1.Y - 3 < 2 then math.exp(-dt * 8 * (1 - math.max(p1.Y - 3, 0) / 2)) else 1
				self.push = V3.new(self.push.X * slow, vy, self.push.Z * slow)
			end
			if p1.Y < 3 and self.push.Y <= 0 then
				local f = math.clamp((p0.Y - 3) / math.max(p0.Y - p1.Y, 1e-6), 0, 1)
				p1 = p0:Lerp(p1, f)
				p1 = V3.new(p1.X, 3, p1.Z)
			end
			self.root += p1 - p0
		end
		state = "Idle"
		self.dragon:SetState(state)
		self.d.advance(dt)
		local goal = Choreo.stepDismount(self.leave, self.root, self.rig, self.root.Position.Y < 3.2, dt)
		Pose.step(self.body, goal, dt)
		return goal
	end
	local choreo = self.choreo
	local plan = choreo and Choreo.plan(choreo, dt)
	if choreo and choreo.done then
		if choreo.time < choreo.length then self.style.glide = 0.4 end -- như DragonController.finishChoreo
		self.choreo, choreo, plan = nil, nil, nil
		self.dragon:SetRidden(true)
		self.blend = 0 -- như DragonController.finishChoreo
		self.extra = self.t + (if self.kind == "Adult" then 0.9 else 0.45)
	end
	self.plan = plan
	if plan and plan.pose then
		self.pose, state = plan.pose, plan.state
		self.root = plan.root
		self.dragon:SetRidden(plan.ridden)
	else
		local want = input.velocity or V3.zero
		local old = self.velocity
		self.velocity = old:Lerp(want, 1 - math.exp(-4 * dt))
		self.accel = self.accel:Lerp((self.velocity - old) / dt, 1 - math.exp(-10 * dt))
		local yaw = select(2, self.root:ToOrientation())
		if self.velocity.Magnitude > 2 then
			local f = math.atan2(-self.velocity.X, -self.velocity.Z)
			yaw += ((f - yaw + math.pi) % (2 * math.pi) - math.pi) * (1 - math.exp(-5 * dt))
		end
		self.root = CF.new(self.root.Position + self.velocity * dt) * CF.Angles(0, yaw, 0)
		local flying = input.flying == true
		local seat = if flying then self.seat - self.dragon.rootRest else self.seat
		local goal = self.root * CF.new(-seat)
		self.blend = math.min(1, self.blend + dt / 0.5)
		self.pose = if self.blend < 1 then self.pose:Lerp(goal, self.blend * self.blend * (3 - 2 * self.blend)) else goal
		self.dragon:SetFlight(self.velocity, 0)
		local speed = self.velocity.Magnitude
		state = if flying then (if speed > 32 then "FlyFast" elseif speed > 5 then "Fly" else "Hover") else (if speed > 2 then "Run" else "Idle")
		if self.extra and self.t < self.extra and state == "Idle" then state = if self.kind == "Adult" then "Roar" else "Happy" end
	end
	self.dragon:SetBreathing(input.breath ~= nil)
	self.dragon:SetAim(input.breath)
	self.dragon:SetState(state)
	self.state = state
	self.dragon:SetTarget(self.pose)
	if plan and plan.prev then
		-- trạng thái đổi giữa khung hình: animator chạy phần đầu bằng trạng thái cũ (y như DragonController)
		self.dragon:SetState(plan.prev)
		self.d.advance(plan.lead)
		self.dragon:SetState(state)
		self.d.advance(dt - plan.lead)
	else
		self.d.advance(dt)
	end
	local goal
	if choreo then
		goal = Choreo.act(choreo, self.dragon, self.root)
		for _, e in choreo.events do table.insert(self.events, { t = self.t, kind = e.kind }) end
		table.clear(choreo.events)
	else
		goal = Style.step(self.style, { kind = self.kind, dragon = self.dragon, dt = dt, velocity = self.velocity, accel = self.accel, flying = input.flying == true, breathing = input.breath ~= nil, aim = input.breath, calm = false })
	end
	Pose.step(self.body, goal, dt)
	return goal
end
Scene.lib, Scene.Pose, Scene.Style, Scene.Choreo = lib, Pose, Style, Choreo
return Scene
