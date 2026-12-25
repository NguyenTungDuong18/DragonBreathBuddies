--!strict
-- Feedback: cảm giác trúng đòn. Số sát thương gộp nhịp, khựng 0,05 giây, rung camera theo hướng (có trần),
-- viền đỏ ở mép màn hình, rung tay cầm, tiếng. Mọi thứ tôn trọng Settings và Giảm hiệu ứng.
local HapticService = game:GetService("HapticService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local AudioBridge = require(script.Parent.Parent.AudioBridge)
local DragonController = require(script.Parent.Parent.DragonController)
local OptionalModules = require(script.Parent.Parent.OptionalModules)
local Palette = require(script.Parent.Parent.Palette)
local MobView = require(script.Parent.MobView)
local Net = require(script.Parent.Net)
local Rules = require(script.Parent.Rules)

local Feedback = {}

local player = Players.LocalPlayer
local myKey = Net.myKey()
local hitFx: any = nil
local gui: ScreenGui
local numbersLayer: Frame
local edges: { [string]: Frame } = {}
local clock = 0

---------------------------------------------------------------- số sát thương
type Floating = {
	label: TextLabel,
	scale: UIScale,
	slot: string,
	world: Vector3,
	id: string,
	lane: number, -- cột ngang, để các số của một con không đè nhau
	age: number,
	number: Rules.Number,
}
local active: { Floating } = {}
local byMob: { [string]: Floating } = {} -- khóa = id quái + loại đòn, để số cháy không cắt ngang số phun
local labelPool: { { label: TextLabel, scale: UIScale } } = {}
local LIFE = 0.7
local MERGE_WINDOW = 0.35
local BURN_WINDOW = 0.75

local function takeLabel(): (TextLabel, UIScale)
	local item = table.remove(labelPool)
	if item then
		item.label.Visible = true
		return item.label, item.scale
	end
	local label = Instance.new("TextLabel")
	label.AnchorPoint = Vector2.new(0.5, 0.5)
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromOffset(160, 60)
	label.Font = Enum.Font.GothamBlack
	local stroke = Instance.new("UIStroke") -- viền đậm: đọc được trên cỏ, trên lửa
	stroke.Thickness = 3
	stroke.Parent = label
	label.Parent = numbersLayer
	local scale = Instance.new("UIScale")
	scale.Parent = label
	return label, scale
end

local function putBack(f: Floating)
	f.label.Visible = false
	table.insert(labelPool, { label = f.label, scale = f.scale })
	if byMob[f.slot] == f then
		byMob[f.slot] = nil
	end
end

local function numberColor(kind: string, element: string?): (Color3, Color3)
	local colors = Palette.of(element)
	if kind == "Fusion" then
		return Palette.Gold, Palette.Brown
	elseif kind == "Skill" then
		return colors.light, colors.ink
	elseif kind == "Burn" then
		return colors.mid, colors.ink
	end
	return Palette.Cream, colors.ink
end

local function numberText(amount: number): string
	return tostring(math.max(1, math.floor(amount + 0.5)))
end

local function popText(world: Vector3, text: string, size: number, color: Color3, stroke: Color3): Floating
	local label, scale = takeLabel()
	label.Text = text
	label.TextSize = size * Net.setting("textScale", 1)
	label.TextColor3 = color
	label.TextTransparency = 0
	local line = label:FindFirstChildOfClass("UIStroke") :: UIStroke
	line.Color = stroke
	line.Transparency = 0
	local f: Floating = { label = label, scale = scale, slot = "", id = "", lane = 0, world = world, age = 0, number = { amount = 0, at = 0, strong = false, kind = "" } }
	table.insert(active, f)
	return f
end

local function showNumber(id: string, world: Vector3, amount: number, strong: boolean, kind: string, element: string?)
	if Net.setting("damageNumbers", true) == false or (kind == "Burn" and amount < 1.5) then
		return -- vết cháy 1 máu ở cấp thấp chỉ thêm rối
	end
	local now = os.clock()
	local slot = id .. kind
	local old = byMob[slot]
	local merged, did = Rules.mergeNumber(if old then old.number else nil, now, amount, strong, kind, if kind == "Burn" then BURN_WINDOW else MERGE_WINDOW)
	if old and did then
		old.number = merged
		old.age = math.min(old.age, 0.12) -- nảy lại một nhịp
		old.label.Text = numberText(merged.amount)
		old.label.TextSize = Rules.numberSize(merged.strong, kind, merged.amount) * Net.setting("textScale", 1)
		return
	end
	if #active >= (if Net.potato() then 6 else 16) then
		if kind == "Burn" then
			return
		end
		local oldest = table.remove(active, 1)
		if oldest then
			putBack(oldest)
		end
	end
	local color, stroke = numberColor(kind, element)
	local f = popText(world, numberText(merged.amount), Rules.numberSize(strong, kind, amount), color, stroke)
	local used: { [number]: boolean } = {}
	for _, other in active do
		if other ~= f and (other.id == id or (other.world - world).Magnitude < 5) then -- cả quái đứng sát bên
			used[other.lane] = true
		end
	end
	f.slot, f.id, f.number, f.lane = slot, id, merged, Rules.numberLane(used)
	byMob[slot] = f
end

local function stepNumbers(dt: number)
	local camera = Workspace.CurrentCamera
	local size = if camera then math.clamp(camera.ViewportSize.Y / 720, 0.8, 1.6) else 1
	for i = #active, 1, -1 do
		local f = active[i]
		f.age += dt
		if f.age >= LIFE or not camera then
			table.remove(active, i)
			putBack(f)
			continue
		end
		local u = f.age / LIFE
		local rise = 1 - (1 - u) * (1 - u) -- bay lên chậm dần
		local screen, onScreen = camera:WorldToViewportPoint(f.world)
		f.label.Visible = onScreen
		f.label.Position = UDim2.fromOffset(screen.X + f.lane * 58 * size, screen.Y - (26 + rise * 52 + math.abs(f.lane) * 10) * size)
		-- nảy: 0,7 -> 1,2 -> 1 trong 0,15 giây đầu
		local pop = if f.age < 0.06 then 0.7 + f.age / 0.06 * 0.5 elseif f.age < 0.15 then 1.2 - (f.age - 0.06) / 0.09 * 0.2 else 1
		f.scale.Scale = pop * size
		local fade = math.clamp((u - 0.65) / 0.35, 0, 1)
		f.label.TextTransparency = fade
		local line = f.label:FindFirstChildOfClass("UIStroke") :: UIStroke
		line.Transparency = fade
	end
end

---------------------------------------------------------------- khựng và rung camera
local stopState: Rules.HitstopState = { last = -10, windowStart = 0, spent = 0 }
local trauma = 0
local shakeDir = Vector3.zero

local function shakeScale(): number
	if Net.reduced() then
		return 0
	end
	local setting = Net.setting("cameraShake", true)
	if setting == false then
		return 0
	elseif type(setting) == "number" then
		return math.clamp(setting, 0, 1)
	end
	return 1
end

-- Rung dọc theo hướng đòn. amount 0..1 (đòn nhẹ 0,15, nặng 0,35, hạ quái 0,45)
function Feedback.shake(direction: Vector3, amount: number)
	if shakeScale() <= 0 then
		return
	end
	trauma = Rules.shakeAdd(trauma, amount)
	shakeDir = if direction.Magnitude > 1e-3 then direction.Unit else shakeDir
end

local function applyShake()
	if trauma <= 0 then
		return
	end
	local camera = Workspace.CurrentCamera
	if not camera then
		return
	end
	local amp = Rules.shakeAmplitude(trauma) * shakeScale()
	local t = os.clock() * 55
	local along = camera.CFrame:VectorToObjectSpace(shakeDir) * math.sin(t) -- giật dọc hướng đòn
	local noise = Vector3.new(math.noise(t * 0.3, 1, 0), math.noise(2, t * 0.3, 0), 0) * 0.35
	camera.CFrame = camera.CFrame * CFrame.new((along + noise) * amp)
end

-- Khựng: trả về số giây khựng thật sự được cho phép (0 nếu tắt hoặc chưa tới lượt)
local function hitstop(id: string?): number
	if Net.reduced() then
		return 0
	end
	local seconds = Rules.hitstop(stopState, os.clock(), Rules.HITSTOP)
	if seconds > 0 then
		if player:GetAttribute("Mounted") ~= true then
			DragonController.freeze(myKey, seconds) -- đang bay nhanh mà đứng hình thì rồng tụt lại sau người
		end
		if id then
			MobView.freeze(id, seconds)
		end
	end
	return seconds
end

---------------------------------------------------------------- rung tay cầm
local rumbleUntil = 0
local rumbleOn = false

function Feedback.rumble(strength: number, seconds: number)
	if Net.setting("haptics", true) == false then
		return
	end
	pcall(function()
		local pad = Enum.UserInputType.Gamepad1
		if HapticService:IsVibrationSupported(pad) and HapticService:IsMotorSupported(pad, Enum.VibrationMotor.Small) then
			HapticService:SetMotor(pad, Enum.VibrationMotor.Small, math.clamp(strength, 0, 1))
			rumbleUntil, rumbleOn = os.clock() + seconds, true
		end
	end)
end

local function stepRumble()
	if rumbleOn and os.clock() >= rumbleUntil then
		rumbleOn = false
		pcall(HapticService.SetMotor, HapticService, Enum.UserInputType.Gamepad1, Enum.VibrationMotor.Small, 0)
	end
end

---------------------------------------------------------------- viền đỏ
local edgeAlpha: { [string]: number } = { top = 0, bottom = 0, left = 0, right = 0 }
local pulse: { [string]: number } = { top = 0, bottom = 0, left = 0, right = 0 }
local pulseHistory: { number } = {}
local BAND = 0.14 -- bề rộng viền so với màn hình

local function makeEdges()
	local sides: { [string]: { any } } = {
		top = { UDim2.fromScale(1, BAND), UDim2.fromScale(0, 0), 90 },
		bottom = { UDim2.fromScale(1, BAND), UDim2.fromScale(0, 1 - BAND), 270 },
		left = { UDim2.fromScale(BAND * 0.6, 1), UDim2.fromScale(0, 0), 0 },
		right = { UDim2.fromScale(BAND * 0.6, 1), UDim2.fromScale(1 - BAND * 0.6, 0), 180 },
	}
	for name, spec in sides do
		local frame = Instance.new("Frame")
		frame.Name = name
		frame.Size = spec[1] :: UDim2
		frame.Position = spec[2] :: UDim2
		frame.BackgroundColor3 = Color3.fromRGB(205, 45, 50)
		frame.BackgroundTransparency = 1
		frame.BorderSizePixel = 0
		local gradient = Instance.new("UIGradient")
		gradient.Rotation = spec[3] :: number
		gradient.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(1, 1) })
		gradient.Parent = frame
		frame.Parent = gui
		edges[name] = frame
	end
end

-- Bị trúng: mép phía kẻ đánh đậm hơn. Tối đa 3 nhịp mỗi giây.
function Feedback.hurtEdge(fromWorld: Vector3?)
	local camera = Workspace.CurrentCamera
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	local weights: { [string]: number } = { top = 0.35, bottom = 0.35, left = 0.35, right = 0.35 }
	if fromWorld and camera and root and root:IsA("BasePart") then
		local v = camera.CFrame:VectorToObjectSpace(fromWorld - root.Position)
		if v.Magnitude > 1e-3 then
			v = v.Unit
			weights.right = 0.35 + 0.65 * math.max(v.X, 0)
			weights.left = 0.35 + 0.65 * math.max(-v.X, 0)
			weights.top = 0.35 + 0.65 * math.max(-v.Z, 0)
			weights.bottom = 0.35 + 0.65 * math.max(v.Z, 0)
		end
	end
	if not Rules.rateAllowed(pulseHistory, os.clock(), Rules.FLASH_PER_SECOND) then
		return
	end
	local peak = if Net.reduced() then 0.25 else 0.5
	for side, w in weights do
		pulse[side] = math.max(pulse[side], peak * w)
	end
end

local function stepEdges(dt: number, hpRatio: number)
	if Net.setting("hideHud", false) == true then
		for _, frame in edges do
			frame.BackgroundTransparency = 1
		end
		return
	end
	local low = Rules.lowHealthAlpha(hpRatio, clock, Net.reduced())
	for side, frame in edges do
		pulse[side] = math.max(0, pulse[side] - dt / 0.35 * 0.5)
		local target = math.max(low, pulse[side])
		if math.abs(target - edgeAlpha[side]) > 0.004 then
			edgeAlpha[side] = target
			frame.BackgroundTransparency = 1 - target
		end
	end
end

---------------------------------------------------------------- sự kiện trúng đòn
local lastCue: { [string]: number } = {}
local foreseen: { [string]: number } = {} -- khóa = id quái + loại đòn: tới giờ này thì phản hồi đã (hoặc sắp) chạy nhờ đoán trước

local function cue(name: string, at: Vector3, gap: number)
	local now = os.clock()
	if now - (lastCue[name] or -10) >= gap then
		lastCue[name] = now
		AudioBridge.cue(name, CFrame.new(at))
	end
end

-- Gọi một hiệu ứng của HitFx; hỏng thì báo một lần rồi trận đánh vẫn chạy
local fxFailed: { [string]: boolean } = {}
local function fx(name: string, ...: any)
	local ok, err = pcall(hitFx[name], ...)
	if not ok and not fxFailed[name] then
		fxFailed[name] = true
		warn(`[DBB] HitFx.{name} lỗi: {err}`)
	end
end

local function myElement(): string
	return (player:GetAttribute("Element") :: string?) or "Fire"
end

-- Chỗ hiện tia và số: tâm quái; Mộc Tinh cao như ngọn đồi thì lấy mặt thân phía mình, ngang tầm mắt
local function hitPoint(info: MobView.Info, origin: Vector3): Vector3
	if not info.boss then
		return info.position
	end
	local flat = Vector3.new(origin.X - info.ground.X, 0, origin.Z - info.ground.Z)
	return info.ground + (if flat.Magnitude > 1 then flat.Unit * math.min(info.radius, flat.Magnitude * 0.7) else Vector3.zero) + Vector3.new(0, 7, 0)
end

-- Một nhịp trúng nhìn và nghe được: giật, chớp, tia theo hệ, tiếng; đòn nặng thêm khựng và rung.
local function impact(info: MobView.Info, origin: Vector3, kind: string, strong: boolean)
	local flat = Vector3.new(info.ground.X - origin.X, 0, info.ground.Z - origin.Z)
	local dir = if flat.Magnitude > 1e-3 then flat.Unit else Vector3.new(0, 0, -1)
	local heavy = strong or kind ~= "Breath"
	MobView.hurt(info.id, dir, if heavy then 0.9 else 0.3, heavy)
	if hitFx then
		fx("hit", myElement(), hitPoint(info, origin), -dir, kind, { quality = Net.quality(), reduced = Net.reduced(), strong = strong })
	end
	if heavy then
		cue(if strong then "HitStrong" else "HitSkill", info.position, 0.08)
		hitstop(info.id)
		Feedback.shake(dir, if kind == "Fusion" then 0.5 else 0.3)
		Feedback.rumble(0.5, 0.08)
	else
		cue("HitBreath", info.position, 0.12)
		Feedback.rumble(0.12, 0.05)
	end
end

-- Báo trước là sắp có nhịp đoán: Hits của server tới trong `seconds` giây chỉ hiện số, không giật lần hai
function Feedback.foresee(id: string, kind: string, seconds: number)
	foreseen[id .. kind] = os.clock() + seconds
end

-- Đoán trước: trúng đích thì phản hồi ngay, không đợi server. Số sát thương vẫn lấy từ server.
function Feedback.predictHit(id: string, origin: Vector3, kind: string)
	local info = MobView.get(id)
	if info and info.alive then
		impact(info, origin, kind, false)
	end
end

-- Hit từ server (đã gộp mỗi 0,1 giây). origin: miệng rồng của mình, để tính hướng giật
function Feedback.onHit(hit: Net.Hit, origin: Vector3)
	local info = MobView.get(hit.id)
	if not info then
		return
	end
	MobView.noteDamage(hit.id, hit.amount)
	showNumber(hit.id, hitPoint(info, origin) + Vector3.new(0, if info.boss then 1 else info.height * 0.35, 0), hit.amount, hit.strong, hit.kind, myElement())
	if hit.kind ~= "Burn" and (foreseen[hit.id .. hit.kind] or 0) < os.clock() then
		impact(info, origin, hit.kind, hit.strong) -- cháy âm ỉ thì chỉ hiện số
	end
end

-- Quái bị hạ (MobDown): tan thành đom đóm bay về người hạ
function Feedback.onKill(position: Vector3, height: number, byMe: boolean, toward: (() -> Vector3)?)
	if hitFx then
		fx("purify", position, height, { quality = Net.quality(), reduced = Net.reduced(), toward = toward })
	end
	AudioBridge.cue("MobPurify", CFrame.new(position))
	if byMe then
		hitstop(nil)
		Feedback.shake(Vector3.new(0, -1, 0), 0.25)
		Feedback.rumble(0.7, 0.12)
	end
end

function Feedback.onPlayerHit(payload: Net.PlayerHit)
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if not root or not root:IsA("BasePart") then
		return
	end
	local away = root.Position - payload.from
	Feedback.shake(away, 0.4)
	Feedback.hurtEdge(payload.from)
	Feedback.rumble(0.8, 0.15)
	cue("PlayerHurt", root.Position, 0.15)
end

-- Né sát thành công: một tiếng riêng, rung nhẹ, rồng khoái chí. Không khựng để người chơi phản công ngay.
function Feedback.perfectDodge()
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") then
		cue("DashPerfect", root.Position, 0.5)
		Feedback.rumble(0.3, 0.1)
		DragonController.cheer(myKey, 0.8)
		popText(root.Position + Vector3.new(0, 3, 0), Net.text("PerfectDodge", "Né đẹp!"), 26, Palette.of(myElement()).light, Palette.of(myElement()).ink)
	end
end

-- Lướt: vệt mờ từ chỗ cũ tới chỗ mới
function Feedback.dash(from: CFrame, to: CFrame)
	if hitFx and type(hitFx.dash) == "function" then
		fx("dash", from, to, myElement(), { quality = Net.quality(), reduced = Net.reduced() })
	end
	Feedback.shake(to.Position - from.Position, 0.1)
end

function Feedback.levelUp(key: string, element: string)
	if hitFx and type(hitFx.levelUp) == "function" then
		fx("levelUp", function(): CFrame
			return DragonController.getMouth(key) or CFrame.identity
		end, element, { quality = Net.quality(), reduced = Net.reduced() })
	end
end

function Feedback.loadVfx(root: Instance)
	hitFx = OptionalModules.load(root:FindFirstChild("Vfx"), "HitFx", "hit")
end

function Feedback.init(parent: Instance)
	gui = Instance.new("ScreenGui")
	gui.Name = "DBBFeel"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 5
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Parent = parent
	numbersLayer = Instance.new("Frame")
	numbersLayer.Name = "So"
	numbersLayer.BackgroundTransparency = 1
	numbersLayer.Size = UDim2.fromScale(1, 1)
	numbersLayer.ZIndex = 2
	numbersLayer.Parent = gui
	makeEdges()
	MobView.setImpact(function(position, strength)
		local camera = Workspace.CurrentCamera
		if camera then
			local near = math.clamp(1 - (camera.CFrame.Position - position).Magnitude / 140, 0, 1)
			Feedback.shake(Vector3.yAxis, strength * near * 0.7)
		end
	end)
	-- Rung camera phải chạy sau script camera của Roblox nên cần bước riêng (ngoại lệ duy nhất của vòng lặp client)
	RunService:BindToRenderStep("DBB_Shake", Enum.RenderPriority.Camera.Value + 1, applyShake)
end

function Feedback.step(dt: number, hpRatio: number)
	clock += dt
	trauma = Rules.shakeDecay(trauma, dt)
	stepNumbers(dt)
	stepEdges(dt, hpRatio)
	stepRumble()
	local now = os.clock()
	for slot, untilAt in foreseen do
		if untilAt < now then
			foreseen[slot] = nil
		end
	end
end

return Feedback
