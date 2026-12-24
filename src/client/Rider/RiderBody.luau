--!strict
-- RiderBody: đưa dáng của RiderPose vào khớp thật của một nhân vật, và vẽ dải cương.
-- Animator của Roblox ghi Transform mỗi khung giữa PreAnimation và PreSimulation, nên ta ghi đè ở PreSimulation: không cần tắt Animate.
-- Khớp có thể là Motor6D (cũ) hoặc AnimationConstraint (nhân vật mới); cả hai đều có Transform với cùng ý nghĩa.
-- Không bao giờ sửa C0 hay Attachment nên xuống rồng là nhân vật trở lại nguyên vẹn.
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local RiderPose = require(script.Parent.RiderPose)

local RiderBody = {}

type Joint = { item: any, name: string, home: Vector3, turn: CFrame } -- home: chỗ khớp trên phần cha, turn: hướng sẵn của khớp
export type RiderBody = {
	character: Model,
	root: BasePart,
	rig: RiderPose.Rig,
	body: RiderPose.Body,
	joints: { Joint },
	write: { [any]: CFrame },
	weight: number, -- 1 = hoàn toàn theo ta, 0 = trả lại Animate
	lastRoot: Vector3?,
	speed: Vector3,
	reins: { beam: Beam, hand: Attachment, neck: Attachment, holder: BasePart }?,
}

local R6: { [string]: string } = {
	Torso = "Torso", Head = "Head", ["Left Arm"] = "LA", ["Right Arm"] = "RA", ["Left Leg"] = "LL", ["Right Leg"] = "RL",
}
local active: { [RiderBody]: boolean } = {}
local connected = false

local function ends(item: Instance): (BasePart?, BasePart?, CFrame, CFrame)
	if item:IsA("Motor6D") then
		return item.Part0, item.Part1, item.C0, item.C1
	elseif item:IsA("AnimationConstraint") then
		local a, b = item.Attachment0, item.Attachment1
		if a and b and a.Parent and b.Parent and a.Parent:IsA("BasePart") and b.Parent:IsA("BasePart") then
			return a.Parent :: BasePart, b.Parent :: BasePart, a.CFrame, b.CFrame
		end
	end
	return nil, nil, CFrame.identity, CFrame.identity
end

local function flush()
	for rider in active do
		for item, cf in rider.write do
			if rider.weight >= 0.999 then
				item.Transform = cf
			else
				item.Transform = (item.Transform :: CFrame):Lerp(cf, rider.weight)
			end
		end
	end
end

local function connect()
	if connected then
		return
	end
	connected = true
	-- Ngoài Roblox (bài kiểm tra) không có sự kiện này; khi đó dáng vẫn được tính, chỉ không ghi ra
	pcall(function()
		RunService.PreSimulation:Connect(flush)
	end)
end

-- nil nếu nhân vật chưa đủ khớp (đang tải); gọi lại ở khung hình sau
function RiderBody.bind(character: Model): RiderBody?
	local root = character:FindFirstChild("HumanoidRootPart")
	if not root or not root:IsA("BasePart") then
		return nil
	end
	local r6 = character:FindFirstChild("Torso") ~= nil and character:FindFirstChild("UpperTorso") == nil
	local joints: { Joint } = {}
	local home: { [string]: Vector3 } = {} -- khớp con trên phần cha
	local own: { [string]: Vector3 } = {} -- cùng khớp đó trên phần con
	local size: { [string]: Vector3 } = {}
	for _, item in character:GetDescendants() do
		local ok, part0, part1, c0, c1 = pcall(ends, item)
		if ok and part0 and part1 then
			local name = if r6 then R6[part1.Name] else (if RiderPose.PARENT[part1.Name] then part1.Name else nil)
			if name and not home[name] and part1.Parent == character then
				home[name], own[name], size[name] = c0.Position, c1.Position, part1.Size
				table.insert(joints, { item = item, name = name, home = c0.Position, turn = c0.Rotation })
			end
		end
	end
	local rig: RiderPose.Rig
	if r6 then
		if not home.Torso then
			return nil
		end
		rig = RiderPose.defaultRig()
		rig.r15 = false
	else
		local rest: { [string]: CFrame } = {}
		for _, name in RiderPose.JOINTS do
			local parent = RiderPose.PARENT[name]
			if not home[name] then
				return nil
			end
			rest[name] = CFrame.new(home[name] - (own[parent] or Vector3.zero))
		end
		rig = RiderPose.measure(rest, own.LeftFoot.Y + size.LeftFoot.Y / 2, own.LeftHand.Y + size.LeftHand.Y / 2, true)
	end
	local rider: RiderBody = {
		character = character,
		root = root,
		rig = rig,
		body = RiderPose.newBody(rig),
		joints = joints,
		write = {},
		weight = 1,
		lastRoot = nil,
		speed = Vector3.zero,
		reins = nil,
	}
	-- bắt đầu từ đúng dáng nhân vật đang có
	local current: { [string]: CFrame } = {}
	if not r6 then
		for _, joint in joints do
			local ok, transform = pcall(function()
				return joint.item.Transform
			end)
			if ok and typeof(transform) == "CFrame" then
				local cf = transform :: CFrame
				current[joint.name] = joint.turn * cf * joint.turn:Inverse()
			end
		end
	end
	RiderPose.seed(rider.body, root.CFrame, current)
	connect()
	active[rider] = true
	return rider
end

-- moving: nhân vật vật lý đang lướt riêng (màn leo lên) nên phải đoán trước chỗ của nó ở khung hình được vẽ
function RiderBody.step(rider: RiderBody, goal: RiderPose.Goal, dt: number, moving: boolean)
	local root, body = rider.root, rider.body
	local position = root.CFrame.Position
	local last = rider.lastRoot
	if last and dt > 0 then
		local v = (position - last) / dt
		-- lọc êm: vị trí máy khác tới theo từng gói nên vận tốc đo thô nhảy cóc
		rider.speed = rider.speed:Lerp(if v.Magnitude < 90 then v else Vector3.zero, 1 - math.exp(-14 * dt))
	end
	rider.lastRoot = position
	RiderPose.step(body, goal, dt)
	local base = root.CFrame
	if moving then
		base += rider.speed * math.min(dt, 1 / 30)
	end
	local frame = base:ToObjectSpace(body.frame)
	local final, rest = body.final, rider.rig.rest
	for _, joint in rider.joints do
		local name = joint.name
		local q: CFrame
		if rider.rig.r15 then
			q = final[name]
			if name == "LowerTorso" then
				local at = CFrame.new(joint.home)
				q = at:Inverse() * frame * at * q
			end
		else
			local chest = final.UpperTorso.Rotation
			if name == "Torso" then
				q = frame * rest.LowerTorso * final.LowerTorso * chest * CFrame.new(0, 1, 0)
			elseif name == "Head" then
				q = final.Head
			else
				q = RiderPose.r6(body, name :: RiderPose.Limb)
				if name == "LL" or name == "RL" then
					q = chest:Inverse() * q
				end
			end
		end
		rider.write[joint.item] = joint.turn:Inverse() * q * joint.turn
	end
end

---------------------------------------------------------------- dải cương lụa nối tay với gáy rồng
function RiderBody.setReins(rider: RiderBody, amount: number, neck: Vector3?, color: Color3)
	local reins = rider.reins
	if amount < 0.05 or not neck then
		if reins then
			reins.beam.Enabled = false
		end
		return
	end
	if not reins then
		local hand = rider.character:FindFirstChild("LeftHand") or rider.character:FindFirstChild("Left Arm")
		if not hand or not hand:IsA("BasePart") then
			return
		end
		local holder: BasePart = Instance.new("Part")
		holder.Name = "DayCuong"
		holder.Anchored, holder.CanCollide, holder.CanQuery, holder.CanTouch = true, false, false, false
		holder.Transparency = 1
		holder.Size = Vector3.one * 0.2
		local a, b = Instance.new("Attachment"), Instance.new("Attachment")
		a.Name = "DayCuong"
		a.Position = Vector3.new(0, -hand.Size.Y * 0.35, 0)
		b.CFrame = CFrame.Angles(0, 0, math.pi / 2) -- trục X hướng lên để dải lụa võng xuống
		a.Parent = hand
		b.Parent = holder
		local beam = Instance.new("Beam")
		beam.Attachment0, beam.Attachment1 = a, b
		beam.Color = ColorSequence.new(color)
		beam.Width0, beam.Width1 = 0.16, 0.22
		beam.Segments = 12
		beam.LightInfluence = 0.3
		beam.FaceCamera = true
		beam.Transparency = NumberSequence.new(0)
		beam.Parent = holder
		holder.Parent = Workspace.CurrentCamera or Workspace
		reins = { beam = beam, hand = a, neck = b, holder = holder }
		rider.reins = reins
	end
	if reins then
		reins.beam.Enabled = true
		reins.holder.CFrame = CFrame.new(neck)
		-- võng nhẹ và đung đưa
		local sag = 0.5 + 0.25 * math.sin(rider.body.time * 3.1)
		reins.beam.CurveSize0 = 0
		reins.beam.CurveSize1 = sag * 2
		reins.beam.Width0 = 0.16 * amount
	end
end

-- Trả nhân vật lại cho Animate ngay lập tức. Gọi được cả khi nhân vật đã bị hủy.
function RiderBody.release(rider: RiderBody)
	active[rider] = nil
	table.clear(rider.write)
	local reins = rider.reins
	if reins then
		rider.reins = nil
		reins.holder:Destroy()
		reins.hand:Destroy()
	end
	for _, joint in rider.joints do
		pcall(function()
			joint.item.Transform = CFrame.identity
		end)
	end
end

function RiderBody.alive(rider: RiderBody): boolean
	return rider.root:IsDescendantOf(Workspace) and rider.root.Parent == rider.character
end

return RiderBody
