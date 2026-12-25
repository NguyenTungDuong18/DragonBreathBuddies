--!strict
-- MobTemp: quái tạm khi Mobs/MobAnimator (QUAI) hay Mobs/BossAnimator (BOSS) chưa có hoặc lỗi.
-- Cùng giao diện với MobAnimator để MobView không cần biết đây là bản tạm. Không đổi Size theo khung hình.
local Palette = require(script.Parent.Parent.Palette)

local MobTemp = {}
MobTemp.__index = MobTemp

local KIND_SIZE: { [string]: { number } } = { -- bán kính, cao
	MangTinh = { 1.6, 3 },
	CuMoc = { 2.2, 4 },
	TreGay = { 2, 5 },
	TreTramDot = { 2.6, 6 },
	MocTinh = { 8, 16 },
	GocTreMa = { 1.8, 3 },
	ReTroi = { 2, 3 },
}
local KIND_COLOR: { [string]: Color3 } = {
	MangTinh = Palette.Elements.Wind.mid,
	CuMoc = Color3.fromRGB(150, 110, 70),
	TreGay = Color3.fromRGB(110, 160, 70),
	TreTramDot = Color3.fromRGB(70, 140, 80),
	MocTinh = Color3.fromRGB(140, 100, 60),
	GocTreMa = Color3.fromRGB(120, 90, 140),
	ReTroi = Color3.fromRGB(120, 80, 50),
}

export type Mob = typeof(setmetatable({} :: { model: Model, body: Part, height: number, radius: number, pose: CFrame, kick: Vector3, flashUntil: number, color: Color3 }, MobTemp))

function MobTemp.new(kind: string, parent: Instance): Mob
	local size = KIND_SIZE[kind] or KIND_SIZE.MangTinh
	local model = Instance.new("Model")
	model.Name = "QuaiTam_" .. kind
	local body = Instance.new("Part")
	body.Shape = Enum.PartType.Ball
	body.Size = Vector3.one * size[1] * 2
	body.Color = KIND_COLOR[kind] or KIND_COLOR.MangTinh
	body.Material = Enum.Material.SmoothPlastic
	body.Anchored = true
	body.CanCollide = false
	body.CanQuery = false
	body.CanTouch = false
	body.Parent = model
	model.PrimaryPart = body
	model.Parent = parent
	return setmetatable({ model = model, body = body, height = size[2], radius = size[1], pose = CFrame.identity, kick = Vector3.zero, flashUntil = 0, color = body.Color }, MobTemp)
end

function MobTemp.SetPose(self: Mob, cf: CFrame)
	self.pose = cf
	self.body.CFrame = cf * CFrame.new(self.kick + Vector3.new(0, self.radius, 0))
end

function MobTemp.SetState(self: Mob, state: string)
	self.body.Transparency = if state == "Purify" then 0.6 else 0
end

function MobTemp.SetHpRatio(_self: Mob, _ratio: number) end
function MobTemp.SetShield(_self: Mob, _on: boolean) end
function MobTemp.SetSpeed(_self: Mob, _speed: number) end
function MobTemp.Act(_self: Mob, _act: string, _seconds: number) end

function MobTemp.Hurt(self: Mob, direction: Vector3, strength: number)
	self.kick = direction * strength * 0.8
end

function MobTemp.Flash(self: Mob)
	self.body.Color = Color3.new(1, 1, 1)
	self.flashUntil = os.clock() + 0.08
end

function MobTemp.GetAnchor(self: Mob, name: string): CFrame
	local up = if name == "Head" then self.height elseif name == "Foot" then 0 else self.height * 0.5
	return self.pose * CFrame.new(0, up, 0)
end

function MobTemp.Update(self: Mob, dt: number)
	self.kick = self.kick:Lerp(Vector3.zero, 1 - math.exp(-12 * dt))
	if self.flashUntil > 0 and os.clock() >= self.flashUntil then
		self.flashUntil = 0
		self.body.Color = self.color
	end
	self.body.CFrame = self.pose * CFrame.new(self.kick + Vector3.new(0, self.radius, 0))
end

function MobTemp.Destroy(self: Mob)
	self.model:Destroy()
end

return MobTemp
