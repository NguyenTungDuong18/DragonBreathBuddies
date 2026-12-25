--!strict
-- HatchScene: cảnh nở trứng. Với chính chủ là một đoạn phim ~9 giây (thanh đen điện ảnh, camera đổi góc theo từng nhịp nứt,
-- nín một nhịp, vỏ bung, rồng con chui ra rồi nhìn vào camera, thẻ tên). Người chơi khác chỉ thấy trứng nở, không bị chiếm camera.
-- Kết quả đã do server quyết định từ trước; đây chỉ là phần trình diễn nên bỏ qua lúc nào cũng được (trừ quả đầu tiên).
-- Mọi mốc chạy theo scene.t (cộng dt), độc lập FPS. Camera là hàm thuần của scene.t (xem shotAt).
-- Rời đi, chết, đổi rồng, bỏ qua, ấp quả mới giữa chừng: endCinematic trả camera, giao diện, nhân vật.
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")
local Workspace = game:GetService("Workspace")

local Remotes = require(ReplicatedStorage.DBB.Remotes)
local Species = require(ReplicatedStorage.DBB.Species)
local Types = require(ReplicatedStorage.DBB.Types)
local AudioBridge = require(script.Parent.AudioBridge)
local Bursts = require(script.Parent.Bursts)
local CinemaCamera = require(script.Parent.CinemaCamera)
local DragonCard = require(script.Parent.DragonCard)
local DragonFactory = require(script.Parent.DragonFactory)
local OptionalModules = require(script.Parent.OptionalModules)
local Palette = require(script.Parent.Palette)
local RideController = require(script.Parent.RideController)
local Settings = require(script.Parent.Settings)
local Strings = require(script.Parent.Strings)
local UiKit = require(script.Parent.UiKit)

local HatchScene = {}

type Key = { t: number, az: number, el: number, d: number, fy: number, fov: number }
type Timeline = {
	stir: number, crack: { number }, hold: number, open: number, card: number, cineEnd: number,
}
type Scene = {
	payload: Types.Hatched,
	mine: boolean,
	t: number,
	pose: CFrame, -- đáy trứng, quay mặt về phía chủ
	egg: any,
	baby: any,
	cracks: number,
	opened: boolean,
	carded: boolean,
	closed: boolean,
	line: Timeline,
	-- phần phim (chỉ chính chủ)
	cine: boolean, -- đang chiếm camera và giao diện
	cineGui: ScreenGui?,
	bars: { Frame }?,
	front: Vector3, -- hướng phẳng từ trứng ra phía camera
	keys: { Key },
	startCam: CFrame?,
	startFov: number,
	clear: number, -- 0..1: phần đường từ tâm ra camera không bị vật che
	shakes: { { at: number, amp: number } },
	flags: { [string]: boolean },
	dim: ColorCorrectionEffect?,
	frozen: { humanoid: Humanoid, speed: number, power: number, height: number }?,
	coreGuis: { [any]: boolean }?,
	hid: boolean,
	attrs: { element: any, stage: any },
	silent: boolean, -- đang chạy bù các mốc bị bỏ qua: không phát tiếng
	skipping: boolean,
	startAim: Vector3,
	babyReady: boolean,
	babyAt: number?, -- scene.t lúc rồng con bắt đầu cử động
}

local player = Players.LocalPlayer
-- Mốc thời gian (giây). Bản đầy đủ ~9,4 giây; bản "Giảm hiệu ứng" ngắn và camera đứng yên.
local FULL: Timeline = { stir = 0.7, crack = { 1.5, 2.7, 3.8 }, hold = 4.4, open = 5.2, card = 8.2, cineEnd = 9.0 }
local SHORT: Timeline = { stir = 0.25, crack = { 0.7, 1.4, 2.1 }, hold = 2.4, open = 2.6, card = 4.2, cineEnd = 5.0 }
-- Đã xem rồi và chọn bỏ qua: vỏ bung gần như ngay, thẻ tên hiện liền, không chiếm camera
local QUICK: Timeline = { stir = 0.05, crack = { 0.15, 0.35, 0.55 }, hold = 0.6, open = 0.8, card = 1.2, cineEnd = 1.2 }
local BABY_LEAD = 0.35 -- rồng con bắt đầu cựa trong vỏ trước lúc bung chừng này (hoạt ảnh Hatch cuộn mình 0,35 giây đầu)
local BARS_IN, BARS_OUT, RELEASE = 0.7, 0.55, 0.9
local OTHERS_LEAVE = 8 -- rồng con của người khác đứng thêm chút rồi thôi
local MINE_LEAVE = 25
local SEE_DISTANCE = 160
local FAR_FROM_EGG = 30 -- chính chủ đi xa hơn mức này thì nhả camera
local TOP_RANK = 4
local EYE_HEIGHT = 2.1 -- tâm quả trứng so với đáy
local SHAKE_TIME = 0.28 -- rung camera tối đa 0,3 giây
local DIM_RARITY = { Legendary = true, Mythic = true }

local screen: ScreenGui
local folder: Folder
local scenes: { Scene } = {}
local card: Frame? = nil
local skipButton: TextButton
local cineGui: ScreenGui
local eggView: any = nil
local hatchFx: any = nil
local preloaded: { [string]: boolean } = {}
local lastFocus: Vector3? = nil

local sin, cos, rad, clamp, exp = math.sin, math.cos, math.rad, math.clamp, math.exp

local function smooth(a: number, b: number, x: number): number
	local u = clamp((x - a) / (b - a), 0, 1)
	return u * u * (3 - 2 * u)
end

function HatchScene.init(gui: ScreenGui)
	screen = gui
	folder = Instance.new("Folder")
	folder.Name = "DBBHatch"
	folder.Parent = Workspace
	-- giao diện riêng của cảnh phim: nằm trên mọi thứ, vẫn hiện khi giao diện chính đã ẩn
	cineGui = Instance.new("ScreenGui")
	cineGui.Name = "DBBHatchUi"
	cineGui.ResetOnSpawn = false
	cineGui.IgnoreGuiInset = true
	cineGui.DisplayOrder = 30
	cineGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	cineGui.Parent = gui.Parent
	skipButton = UiKit.button(cineGui, Strings.get("Skip"), 20, UDim2.fromOffset(130, 52), UDim2.new(1, -20, 1, -20), Palette.Cream, Palette.Brown)
	skipButton.Name = "NutBoQua"
	skipButton.AnchorPoint = Vector2.new(1, 1)
	skipButton.ZIndex = 10
	skipButton.Visible = false
	skipButton.Activated:Connect(function()
		for _, scene in scenes do
			if scene.mine and not scene.closed and scene.t < scene.line.card then
				HatchScene.skip(scene)
			end
		end
	end)
end

-- Có yield
function HatchScene.load(root: Instance)
	eggView = OptionalModules.load(root:FindFirstChild("Species"), "EggView", "new")
	hatchFx = OptionalModules.load(root:FindFirstChild("Vfx"), "HatchFx", "burst")
end

local function options(): { quality: string, reduced: boolean }
	return { quality = Settings.quality(), reduced = Settings.reduced() }
end

local function fx(name: string, ...: any)
	if hatchFx and type(hatchFx[name]) == "function" then
		local ok, err = pcall(hatchFx[name], ...)
		if not ok then
			warn(`[DBB] HatchFx.{name} lỗi: {err}`)
		end
	end
end

-- Dựng sẵn mọi mesh của cảnh nở khi người chơi đang ngắm bảng trứng, để lúc nở không bị khựng:
-- hiệu ứng, quả trứng và thân rồng bé (MeshLoader nhớ mesh đã dựng)
function HatchScene.preload(element: string)
	task.spawn(function()
		fx("preload", element)
		if preloaded[element] then
			return
		end
		preloaded[element] = true
		if eggView and type(eggView.preload) == "function" then
			local ok, err = pcall(eggView.preload, element)
			if not ok then
				warn(`[DBB] Không dựng sẵn được trứng {element}: {err}`)
			end
		end
		local ok, baby = pcall(DragonFactory.new :: any, element, "Baby", Instance.new("Folder"), Settings.quality(), nil)
		if ok and baby then
			pcall(baby.Destroy, baby)
		end
	end)
end

-- Trứng tạm bằng khối tròn, có đủ hàm của EggView
local function simpleEgg(element: string): any
	local colors = Palette.of(element)
	local shell = Bursts.block("TrungTam", Vector3.new(2.6, 3.4, 2.6), colors.light)
	shell.Anchored = true
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Sphere
	mesh.Parent = shell
	shell.Parent = folder
	local egg = { base = CFrame.identity, shake = 0, clock = 0 }
	function egg.SetPose(self: any, cf: CFrame)
		self.base = cf
	end
	function egg.SetCrack(_: any, step: number)
		shell.Color = colors.light:Lerp(colors.core, step / 3)
	end
	function egg.Wobble(self: any, strength: number)
		self.shake = strength
	end
	function egg.Glow(_: any, color: Color3, amount: number)
		shell.Color = colors.light:Lerp(color, amount * 0.7)
	end
	function egg.Open(_: any)
		shell.Transparency = 1
	end
	function egg.Update(self: any, dt: number)
		self.clock += dt
		self.shake *= math.exp(-3 * dt)
		shell.CFrame = self.base * CFrame.Angles(0, 0, math.sin(self.clock * 22) * 0.25 * self.shake) * CFrame.new(0, 1.7, 0)
	end
	function egg.Destroy(_: any)
		shell:Destroy()
	end
	return egg
end

local function eggCall(scene: Scene, method: string, ...: any)
	local egg = scene.egg
	if egg and type(egg[method]) == "function" then
		local ok, err = pcall(egg[method], egg, ...)
		if not ok then
			warn(`[DBB] EggView.{method} lỗi, dùng trứng tạm: {err}`)
			pcall(egg.Destroy, egg)
			scene.egg = if scene.opened then nil else simpleEgg(scene.payload.element)
			if scene.egg then
				scene.egg:SetPose(scene.pose)
			end
		end
	end
end

local function removeBaby(scene: Scene)
	if scene.baby then
		pcall(scene.baby.Destroy, scene.baby)
		scene.baby = nil
	end
end

local function cue(scene: Scene, name: string)
	if not scene.silent then
		AudioBridge.cue(name, scene.pose * CFrame.new(0, EYE_HEIGHT, 0))
	end
end

----------------------------------------------------------------- phim: camera
-- Khoá camera: az (độ, 0 = ngay phía trước trứng, dương = sang phải), el (độ), d (stud), fy (cao so với đáy trứng), fov.
-- Tay vịn Hermite qua các khoá: vận tốc liên tục nên không có điểm gấp, các cú đổi góc là đoạn khoá nằm sát nhau.
local function fullKeys(line: Timeline): { Key }
	local c1, c2, c3, hold, open = line.crack[1], line.crack[2], line.crack[3], line.hold, line.open
	return {
		{ t = 1.1, az = 14, el = 26, d = 17.0, fy = 2.4, fov = 52 }, -- toàn cảnh từ trên cao nhìn xuống ổ
		{ t = c1 - 0.15, az = 18, el = 24, d = 16.0, fy = 2.4, fov = 51 },
		{ t = c1 + 0.45, az = -52, el = 16, d = 11.0, fy = 2.3, fov = 46 }, -- nứt 1: thấp, lệch trái
		{ t = c2 - 0.1, az = -58, el = 15, d = 10.4, fy = 2.3, fov = 45 },
		{ t = c2 + 0.45, az = 48, el = 20, d = 10.0, fy = 2.4, fov = 45 }, -- nứt 2: vòng sang phải, cao hơn
		{ t = c3 - 0.1, az = 52, el = 22, d = 9.4, fy = 2.4, fov = 44 },
		{ t = c3 + 0.5, az = -8, el = 11, d = 8.6, fy = 2.3, fov = 42 }, -- nứt 3: sát, thấp, chính diện
		{ t = hold, az = -6, el = 11, d = 8.0, fy = 2.3, fov = 41 },
		{ t = open - 0.02, az = -4, el = 12, d = 6.9, fy = 2.3, fov = 39 }, -- nín: tiến chậm vào
		{ t = open + 0.3, az = -70, el = 24, d = 12.5, fy = 1.5, fov = 52 }, -- bung: giật lùi ra và nhìn từ trên xuống, bắt đầu vòng nửa vòng
		{ t = open + 1.6, az = -42, el = 21, d = 11.5, fy = 1.7, fov = 50 },
		{ t = open + 2.9, az = 10, el = 15, d = 9.6, fy = 1.9, fov = 48 },
		{ t = line.card + 0.3, az = 56, el = 12, d = 8.6, fy = 1.9, fov = 46 },
		{ t = line.cineEnd, az = 62, el = 11, d = 8.4, fy = 1.9, fov = 46 },
	}
end

local function shortKeys(line: Timeline): { Key }
	return {
		{ t = 0.5, az = 20, el = 12, d = 9.5, fy = 2.0, fov = 52 },
		{ t = line.cineEnd, az = 20, el = 12, d = 9.5, fy = 2.0, fov = 52 },
	}
end

-- Mặt phẳng phẳng của hướng
local function flatOf(v: Vector3): Vector3
	local f = Vector3.new(v.X, 0, v.Z)
	return if f.Magnitude > 0.05 then f.Unit else Vector3.zAxis
end

-- Giá trị Hermite C1 giữa hai khoá, vận tốc đầu/cuối lấy theo hiệu hai khoá kề (Catmull-Rom không đều)
local function hermite(p0: number, p1: number, p2: number, p3: number, t0: number, t1: number, t2: number, t3: number, u: number): number
	local span = t2 - t1
	local m1 = (p2 - p0) / math.max(t2 - t0, 1e-3) * span
	local m2 = (p3 - p1) / math.max(t3 - t1, 1e-3) * span
	local u2, u3 = u * u, u * u * u
	return (2 * u3 - 3 * u2 + 1) * p1 + (u3 - 2 * u2 + u) * m1 + (-2 * u3 + 3 * u2) * p2 + (u3 - u2) * m2
end

local function sampleKeys(keys: { Key }, t: number): (number, number, number, number, number)
	local n = #keys
	if t <= keys[1].t then
		local k = keys[1]
		return k.az, k.el, k.d, k.fy, k.fov
	elseif t >= keys[n].t then
		local k = keys[n]
		return k.az, k.el, k.d, k.fy, k.fov
	end
	local i = 1
	while keys[i + 1].t < t do
		i += 1
	end
	local k0, k1, k2, k3 = keys[math.max(1, i - 1)], keys[i], keys[i + 1], keys[math.min(n, i + 2)]
	local u = (t - k1.t) / (k2.t - k1.t)
	local function h(field: string): number
		return hermite((k0 :: any)[field], (k1 :: any)[field], (k2 :: any)[field], (k3 :: any)[field], k0.t, k1.t, k2.t, k3.t, u)
	end
	return h("az"), h("el"), h("d"), h("fy"), h("fov")
end

-- Góc nhìn của khung (đáy trứng = scene.pose.Position). Trả về vị trí mắt, điểm ngắm, fov.
function HatchScene.shotAt(scene: Scene, t: number): (Vector3, Vector3, number)
	local az, el, d, fy, fov = sampleKeys(scene.keys, t)
	local focus = scene.pose.Position + Vector3.new(0, fy, 0)
	local around = CFrame.Angles(0, -rad(az), 0):VectorToWorldSpace(scene.front)
	local eye = focus + around * (d * cos(rad(el))) + Vector3.new(0, d * sin(rad(el)), 0)
	return eye, focus, fov
end

local function rayParams(scene: Scene): RaycastParams
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local ignore: { Instance } = { folder }
	local vfx = Workspace:FindFirstChild("DBB_Vfx")
	if vfx then
		table.insert(ignore, vfx)
	end
	for _, who in Players:GetPlayers() do
		if who.Character then
			table.insert(ignore, who.Character)
		end
	end
	params.FilterDescendantsInstances = ignore
	return params
end

-- Khoảng trống (stud) từ điểm ngắm theo hướng dir, tối đa far; không có Raycast thì coi như trống hết
local function freeRoom(scene: Scene, from: Vector3, dir: Vector3, far: number): number
	local ok, hit = pcall(function()
		return Workspace:Raycast(from, dir * far, rayParams(scene))
	end)
	if ok and hit then
		return ((hit :: any).Position - from).Magnitude
	end
	return far
end

-- Chọn phía đặt camera: ưu tiên phía xa chủ nhân, nhưng bỏ phía bị tổ, cột, đá chắn
local function chooseFront(scene: Scene, awayFromOwner: Vector3)
	local best, bestScore = awayFromOwner, -1
	local from = scene.pose.Position + Vector3.new(0, 3, 0)
	for i = 0, 7 do
		local turn = (if i % 2 == 1 then 1 else -1) * math.ceil(i / 2) * rad(45) -- 0, +45, -45, +90, -90, ...
		local dir = CFrame.Angles(0, turn, 0):VectorToWorldSpace(awayFromOwner)
		local room = clamp(freeRoom(scene, from, dir, 13) / 13, 0, 1)
		-- phía bị chắn dưới 6 stud thì loại hẳn; còn lại thích phía gần hướng "xa chủ" hơn
		local score = if room < 6 / 13 then 0 else room * (0.6 + 0.4 * cos(turn))
		if score > bestScore + 1e-6 then
			best, bestScore = dir, score
		end
	end
	scene.front = best
end

local function shakeAt(scene: Scene, t: number): Vector3
	local out = Vector3.zero
	for _, s in scene.shakes do
		local u = (t - s.at) / SHAKE_TIME
		if u > 0 and u < 1 then
			local k = (1 - u) ^ 2 * s.amp
			out += Vector3.new(sin(u * 61) * k, cos(u * 47 + 1) * k * 0.8, 0)
		end
	end
	return out
end

-- Khung camera mỗi khung hình (CinemaCamera gọi trong RenderStep). Camera chỉ phụ thuộc scene.t nên không lệ thuộc FPS.
local function cameraFrame(scene: Scene, dt: number): (CFrame?, number?)
	if scene.closed or not scene.cine then
		return nil, nil
	end
	local eye, focus, fov = HatchScene.shotAt(scene, scene.t)
	-- tránh bị vật che: tia từ điểm ngắm ra mắt; trúng gì thì kéo camera vào sát trước vật đó (vào nhanh, ra êm)
	local far = (eye - focus).Magnitude
	local room = math.min(1, clamp(freeRoom(scene, focus, (eye - focus) / math.max(far, 1e-3), far + 0.6) - 0.6, 1.5, math.max(far, 1.5)) / math.max(far, 1e-3)) -- mắt lướt sát điểm ngắm (far dưới 1,5) thì không chặn
	scene.clear = if room < scene.clear then room else scene.clear + (room - scene.clear) * (1 - exp(-6 * dt))
	eye = focus + (eye - focus) * math.min(scene.clear, 1)
	-- hướng ngắm trượt từ chỗ camera người chơi đang nhìn tới tâm trứng trong giây đầu, nên khung đầu không bị giật
	local aim = scene.startAim:Lerp(focus, smooth(0, 1.0, scene.t))
	local cf = CFrame.lookAt(eye, aim) * CFrame.new(shakeAt(scene, scene.t))
	return cf, fov
end

----------------------------------------------------------------- phim: giao diện, nhân vật, ánh sáng
local function setBars(scene: Scene, amount: number)
	local bars = scene.bars
	if bars then
		bars[1].Position = UDim2.new(0, 0, 0, 0)
		bars[1].Size = UDim2.new(1, 0, 0.12 * amount, 0)
		bars[2].AnchorPoint = Vector2.new(0, 1)
		bars[2].Position = UDim2.new(0, 0, 1, 0)
		bars[2].Size = UDim2.new(1, 0, 0.12 * amount, 0)
		bars[1].Visible, bars[2].Visible = amount > 0.01, amount > 0.01
	end
end

local function makeBars(scene: Scene)
	local bars: { Frame } = {}
	for i = 1, 2 do
		local bar = Instance.new("Frame")
		bar.Name = if i == 1 then "ThanhTren" else "ThanhDuoi"
		bar.BackgroundColor3 = Color3.new(0, 0, 0)
		bar.BorderSizePixel = 0
		bar.Size = UDim2.new(1, 0, 0, 0)
		bar.Active = false
		bar.ZIndex = 1
		bar.Parent = cineGui
		bars[i] = bar
	end
	scene.bars = bars
	setBars(scene, 0)
end

local function hideBars(scene: Scene)
	local bars = scene.bars
	if bars then
		for _, bar in bars do
			bar:Destroy()
		end
		scene.bars = nil
	end
end

-- Ẩn chat, danh sách người chơi của Roblox trong lúc chiếu; nhớ trạng thái cũ để trả lại đúng
local CORE = { Enum.CoreGuiType.Chat, Enum.CoreGuiType.PlayerList }
local function setCore(scene: Scene, hide: boolean)
	if hide then
		scene.coreGuis = {}
		for _, kind in CORE do
			local ok, was = pcall(function()
				return StarterGui:GetCoreGuiEnabled(kind)
			end)
			;(scene.coreGuis :: any)[kind] = ok and was == true
			pcall(function()
				StarterGui:SetCoreGuiEnabled(kind, false)
			end)
		end
	elseif scene.coreGuis then
		for kind, was in scene.coreGuis do
			if was then
				pcall(function()
					StarterGui:SetCoreGuiEnabled(kind :: any, true)
				end)
			end
		end
		scene.coreGuis = nil
	end
end

local function freeze(scene: Scene, on: boolean)
	if on then
		local character = player.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if humanoid then
			scene.frozen = { humanoid = humanoid, speed = humanoid.WalkSpeed, power = humanoid.JumpPower, height = humanoid.JumpHeight }
			humanoid.WalkSpeed = 0
			humanoid.JumpPower = 0
			humanoid.JumpHeight = 0
		end
	elseif scene.frozen then
		local f = scene.frozen
		scene.frozen = nil
		if f.humanoid.Parent then
			f.humanoid.WalkSpeed, f.humanoid.JumpPower, f.humanoid.JumpHeight = f.speed, f.power, f.height
		end
	end
end

local function setDim(scene: Scene, amount: number)
	if amount > 0.01 and not scene.dim then
		local effect = Instance.new("ColorCorrectionEffect")
		effect.Name = "DBBHatchDim"
		effect.Parent = Lighting
		scene.dim = effect
	end
	local effect = scene.dim
	if effect then
		effect.Brightness = -0.3 * amount
		effect.Contrast = 0.12 * amount
		effect.Saturation = -0.25 * amount
		effect.TintColor = Color3.new(1, 1, 1):Lerp(Color3.fromRGB(150, 160, 215), amount)
		if amount <= 0.01 then
			effect:Destroy()
			scene.dim = nil
		end
	end
end

-- Trả mọi thứ cảnh phim đã mượn: camera (trượt êm), giao diện, thanh đen, nhân vật, ánh sáng. Gọi nhiều lần không sao.
local function endCinematic(scene: Scene, instant: boolean?)
	if not scene.mine or not scene.hid and not scene.cine and not scene.dim and not scene.frozen then
		return
	end
	if scene.cine then
		scene.cine = false
		CinemaCamera.shotEnd(if instant then 0 else RELEASE, scene.startCam)
	end
	scene.hid = false
	screen.Enabled = true
	setCore(scene, false)
	freeze(scene, false)
	setDim(scene, 0)
	hideBars(scene)
end

local function finish(scene: Scene)
	if scene.closed then
		return
	end
	scene.closed = true
	endCinematic(scene, true)
	removeBaby(scene)
	eggCall(scene, "Destroy")
	scene.egg = nil
	if scene.mine then
		skipButton.Visible = false
		if card then
			card:Destroy()
			card = nil
		end
	end
end

local function choose(scene: Scene)
	AudioBridge.ui("Click")
	Remotes.get("SelectDragon"):FireServer(scene.payload.dragonId)
	finish(scene)
end

local function showCard(scene: Scene)
	local payload = scene.payload
	local info = Species.get(payload.species) :: Species.Info
	local frame = UiKit.frame(cineGui, UDim2.fromOffset(420, 172), UDim2.new(0.5, 0, 1, -16), Palette.Cream, 22)
	frame.Name = "TheNoTrung"
	frame.AnchorPoint = Vector2.new(0.5, 1)
	frame.Active = true
	frame.ZIndex = 10
	DragonCard.paint(UiKit.stroke(frame, Color3.new(1, 1, 1), 7), payload.rarity)
	card = frame
	local ribbon = UiKit.frame(frame, UDim2.fromOffset(190, 34), UDim2.new(0.5, -95, 0, -18), Color3.new(1, 1, 1), 12)
	DragonCard.paint(ribbon, payload.rarity)
	UiKit.stroke(ribbon, Palette.Brown, 3)
	UiKit.label(ribbon, Strings.get(payload.rarity), 20, Palette.Brown, UDim2.fromScale(1, 1), UDim2.new())
	UiKit.icon(frame, payload.element :: UiKit.Icon, 44, UDim2.fromOffset(18, 28))
	UiKit.label(frame, Strings.pick(info.name), 32, Palette.Brown, UDim2.new(1, -140, 0, 44), UDim2.fromOffset(70, 26))
	DragonCard.pips(frame, payload.rarity, 11, UDim2.new(0.5, 0, 0, 80))
	if payload.isNew then
		local tag = UiKit.frame(frame, UDim2.fromOffset(72, 32), UDim2.new(1, -78, 0, 12), Palette.Heart, 10)
		tag.Rotation = 8
		UiKit.label(tag, Strings.get("New"), 20, Palette.Cream, UDim2.fromScale(1, 1), UDim2.new())
	end
	if payload.isFirst then
		local go = UiKit.button(frame, Strings.get("FirstGo"), 24, UDim2.new(1, -40, 0, 56), UDim2.fromOffset(20, 100), Palette.Gold, Palette.Brown)
		go.Name = "DiThoi"
		go.Activated:Connect(function()
			choose(scene)
		end)
		return
	end
	local later = UiKit.button(frame, Strings.get("Later"), 20, UDim2.fromOffset(120, 56), UDim2.fromOffset(20, 100), Palette.Sand, Palette.Brown)
	later.Name = "DeSau"
	later.Activated:Connect(function()
		AudioBridge.ui("Close")
		finish(scene)
	end)
	local main = UiKit.button(frame, Strings.get("MakeMain"), 20, UDim2.fromOffset(248, 56), UDim2.fromOffset(152, 100), Palette.Gold, Palette.Brown)
	main.Name = "ChonChinh"
	main.Activated:Connect(function()
		choose(scene)
	end)
end

----------------------------------------------------------------- rồng con
local function babyPoint(scene: Scene): Vector3
	local local_ = if eggView and typeof(eggView.BABY_POINT) == "Vector3" then eggView.BABY_POINT else Vector3.new(0, 0.1, 0)
	return (scene.pose * CFrame.new(local_)).Position
end

local function babyFace(scene: Scene, dir: Vector3)
	local baby = scene.baby
	if baby then
		local at = babyPoint(scene)
		baby:SetTarget(CFrame.lookAt(at, at + flatOf(dir)))
	end
end

local function addBaby(scene: Scene)
	local payload = scene.payload
	-- Dựng mesh có thể mất vài khung hình nên chạy riêng; dựng ngay từ đầu cảnh để lúc bung đã sẵn sàng
	task.spawn(function()
		local ok, baby = pcall(DragonFactory.new :: any, payload.element, "Baby", folder, Settings.quality(), payload.species)
		if not ok or not baby then
			return
		elseif scene.closed then
			pcall(baby.Destroy, baby)
			return
		end
		scene.baby = baby
		DragonFactory.setFade(baby, 1, false) -- nằm trong vỏ, chưa thấy
		babyFace(scene, scene.front)
		scene.babyReady = true
	end)
end

-- Rồng con bắt đầu cựa (hoạt ảnh Hatch: cuộn mình -> ngóc đầu -> giũ mình -> ngáp -> phù hơi -> bước ra) và hiện ra
local function startBaby(scene: Scene)
	local baby = scene.baby
	if not baby then
		return
	end
	local hasHatch = type(baby.weight) == "table" and baby.weight.Hatch ~= nil
	baby:SetState(if hasHatch then "Hatch" else "Happy")
	scene.babyAt = scene.t
end

local function showBaby(scene: Scene)
	if scene.baby then
		DragonFactory.setFade(scene.baby, 0, true)
	end
end

----------------------------------------------------------------- bắt đầu cảnh
local function otherSide(scene: Scene): Vector3
	local owner = Players:GetPlayerByUserId(scene.payload.userId)
	local root = owner and owner.Character and owner.Character:FindFirstChild("HumanoidRootPart")
	local toOwner = if root and root:IsA("BasePart") then root.Position - scene.payload.position else Vector3.zAxis
	return flatOf(-toOwner)
end

local function beginCinematic(scene: Scene)
	local camera = Workspace.CurrentCamera
	if not camera or RideController.isRiding() then
		return
	end
	scene.cine = true
	scene.startCam, scene.startFov = camera.CFrame, camera.FieldOfView
	-- chọn phía camera đứng: xa chủ nhân và còn trống
	chooseFront(scene, otherSide(scene))
	local reduced = Settings.reduced()
	scene.keys = if reduced then shortKeys(scene.line) else fullKeys(scene.line)
	-- khoá đầu (t = 0) là chính camera của người chơi, đổi sang toạ độ quanh trứng; góc az cuộn về cung ngắn nhất
	-- tới khoá kế tiếp để camera vòng quanh trứng chứ không cắt ngang qua trứng và chủ nhân
	local focus = scene.pose.Position + Vector3.new(0, EYE_HEIGHT, 0)
	local rel = camera.CFrame.Position - focus
	local r, f = flatOf(rel), scene.front
	local az0 = -math.deg(math.atan2(r.X * f.Z - r.Z * f.X, r:Dot(f)))
	local next1 = scene.keys[1]
	while az0 - next1.az > 180 do
		az0 -= 360
	end
	while az0 - next1.az < -180 do
		az0 += 360
	end
	local dist = math.max(rel.Magnitude, 2)
	table.insert(scene.keys, 1, { t = 0, az = az0, el = math.deg(math.asin(clamp(rel.Y / dist, -1, 1))), d = dist, fy = EYE_HEIGHT, fov = camera.FieldOfView })
	scene.startAim = camera.CFrame.Position + camera.CFrame.LookVector * dist
	scene.clear = 1
	CinemaCamera.shotBegin(function(dt: number): (CFrame?, number?)
		return cameraFrame(scene, dt)
	end)
	if not reduced then
		scene.shakes = {
			{ at = scene.line.crack[1], amp = 0.10 },
			{ at = scene.line.crack[2], amp = 0.14 },
			{ at = scene.line.crack[3], amp = 0.19 },
			{ at = scene.line.open, amp = 0.28 },
		}
		makeBars(scene)
		screen.Enabled = false
		scene.hid = true
		setCore(scene, true)
	end
	freeze(scene, true)
end

local function stillWatching(scene: Scene): (boolean, boolean) -- còn xem được không, nhân vật còn sống không
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not character or not humanoid or humanoid.Health <= 0 or not root or not root:IsA("BasePart") then
		return false, false
	end
	if (root.Position - scene.payload.position).Magnitude > FAR_FROM_EGG or RideController.isRiding() then
		return false, true
	end
	if player:GetAttribute("Element") ~= scene.attrs.element or player:GetAttribute("Stage") ~= scene.attrs.stage then
		return false, true -- đổi rồng giữa chừng
	end
	return true, true
end

function HatchScene.play(payload: Types.Hatched)
	local mine = payload.userId == player.UserId
	local camera = Workspace.CurrentCamera
	local far = not camera or (camera.CFrame.Position - payload.position).Magnitude > SEE_DISTANCE
	if not mine and far then
		-- Ở xa vẫn thấy cột sáng của rồng rất hiếm
		if Species.rank(payload.rarity) >= TOP_RANK then
			task.delay(FULL.open, function()
				fx("pillar", payload.position, payload.rarity, options())
			end)
		end
		return
	end
	if mine then
		for _, scene in scenes do
			if scene.mine then
				finish(scene) -- ấp liên tiếp: cảnh cũ nhường chỗ
			end
		end
	end
	local owner = Players:GetPlayerByUserId(payload.userId)
	local root = owner and owner.Character and owner.Character:FindFirstChild("HumanoidRootPart")
	local toOwner = if root and root:IsA("BasePart") then root.Position - payload.position else Vector3.zAxis
	local flat = flatOf(toOwner)
	local seen = mine and not payload.isFirst and Settings.get("skipSeenCutscenes") == true
	local line = if seen then QUICK elseif Settings.reduced() and mine then SHORT else FULL
	local scene: Scene = {
		payload = payload,
		mine = mine,
		t = 0,
		pose = CFrame.lookAt(payload.position, payload.position + flat),
		egg = nil,
		baby = nil,
		cracks = 0,
		opened = false,
		carded = false,
		closed = false,
		line = line,
		cine = false,
		front = -flat,
		keys = {},
		startFov = 70,
		clear = 1,
		shakes = {},
		flags = {},
		hid = false,
		attrs = { element = player:GetAttribute("Element"), stage = player:GetAttribute("Stage") },
		silent = false,
		skipping = false,
		startAim = Vector3.zero,
		babyReady = false,
	}
	if eggView then
		-- Không truyền độ hiếm: trứng nhìn từ ngoài phải giống nhau, màu chỉ lộ dần qua vết nứt
		local ok, egg = pcall(eggView.new, payload.element, nil, folder, Settings.quality())
		if ok then
			scene.egg = egg
		else
			warn("[DBB] EggView lỗi, dùng trứng tạm: " .. tostring(egg))
		end
	end
	scene.egg = scene.egg or simpleEgg(payload.element)
	eggCall(scene, "SetPose", scene.pose)
	table.insert(scenes, scene)
	HatchScene.preload(payload.element) -- thường đã dựng sẵn lúc mở bảng trứng; chưa thì dựng ngay, nhờ vậy nhịp nứt đầu tiên cũng đủ mảnh
	if mine then
		if line ~= QUICK then
			skipButton.Visible = not payload.isFirst
			beginCinematic(scene)
		end
	else
		scene.front = flat -- rồng con của người khác quay mặt về chủ
	end
	addBaby(scene)
end

-- Bỏ qua: nhảy tới mốc hiện thẻ. Các mốc bị bỏ lỡ chạy bù trong một khung hình (không phát tiếng), camera trượt về êm.
function HatchScene.skip(scene: Scene)
	if scene.closed or scene.t >= scene.line.card then
		return
	end
	scene.skipping = true
	endCinematic(scene)
	scene.t = scene.line.card
end

----------------------------------------------------------------- nhịp chạy
local function advance(scene: Scene, dt: number)
	local payload = scene.payload
	local line = scene.line
	local color = Species.rarityColor[payload.rarity]
	scene.t += dt
	local t = scene.t
	scene.silent = scene.skipping

	-- chính chủ bỏ đi, chết, đổi rồng: trả camera và giao diện ngay
	if scene.mine and (scene.cine or scene.hid or scene.frozen) then
		local watching, alive = stillWatching(scene)
		if not watching then
			endCinematic(scene)
			if not alive then
				finish(scene)
				return
			end
		end
	end

	if not scene.flags.stir and t >= line.stir then
		scene.flags.stir = true
		eggCall(scene, "Wobble", 0.3)
		cue(scene, "EggShake")
	end
	while scene.cracks < 3 and t >= line.crack[scene.cracks + 1] do
		scene.cracks += 1
		local step = scene.cracks
		eggCall(scene, "Wobble", 0.4 + step * 0.2)
		eggCall(scene, "SetCrack", step)
		eggCall(scene, "Glow", color, step / 3)
		fx("crack", scene.pose, payload.element, payload.rarity, step, options())
		cue(scene, "EggCrack" .. step)
	end
	for i = 1, 3 do -- tiếng lắc báo trước mỗi nhịp nứt
		local key = "shake" .. i
		if not scene.flags[key] and i > 1 and t >= line.crack[i] - 0.18 and not scene.silent then
			scene.flags[key] = true
			cue(scene, "EggShake")
		end
	end
	if scene.mine and DIM_RARITY[payload.rarity] and not Settings.reduced() and scene.cine then
		-- trời tối dần theo nhịp nứt, sáng trở lại ngay khi vỏ bung
		local dark = smooth(line.crack[1], line.hold, t) * (1 - smooth(line.open, line.open + 0.9, t))
		setDim(scene, dark)
	end
	if not scene.flags.hold and t >= line.hold then
		scene.flags.hold = true
		eggCall(scene, "Hold", true)
		eggCall(scene, "Glow", color, 1)
		cue(scene, "EggHold")
	end
	-- ánh độ hiếm gom vào trứng suốt lúc nín; vỏ trong HatchFx.burst bung đúng BURST_AT giây sau, khớp mốc open
	local gather = if hatchFx and type(hatchFx.BURST_AT) == "number" then hatchFx.BURST_AT else 0.6
	if hatchFx and not scene.flags.burstFx and t >= line.open - gather then
		scene.flags.burstFx = true
		fx("burst", scene.pose, payload.element, payload.rarity, options())
	end
	if not scene.flags.babyStart and t >= line.open - BABY_LEAD then
		scene.flags.babyStart = true
		startBaby(scene)
	end
	if not scene.opened and t >= line.open then
		eggCall(scene, "Hold", false)
		eggCall(scene, "Open", true) -- nửa vỏ dưới ở lại làm nôi
		scene.opened = true
		showBaby(scene)
		cue(scene, "EggBurst")
		cue(scene, "HatchReveal_" .. payload.rarity)
		if not hatchFx then
			Bursts.ring(payload.position + Vector3.new(0, 0.4, 0), color, 9, 0.7)
			Bursts.sparkle(payload.position + Vector3.new(0, 2, 0), color, if Settings.reduced() then 12 else 40, 24)
		end
		if Species.rank(payload.rarity) >= TOP_RANK then
			-- chính chủ đang xem phim: đẩy cột sáng ra sau lưng rồng con (phía đối diện camera) cho khỏi đè màu lên mặt
			local at = if scene.cine then payload.position - scene.front * 4 else payload.position
			fx("pillar", at, payload.rarity, options())
		end
	end
	if scene.opened then
		local since = t - line.open
		if not scene.flags.peek and since >= 0.3 then
			scene.flags.peek = true
			cue(scene, "BabyPeek")
		end
		if not scene.flags.babyShake and since >= 0.95 then
			scene.flags.babyShake = true
			cue(scene, "BabyShake")
		end
		-- nhìn quanh rồi quay mặt vào camera
		if scene.baby then
			local front = scene.front
			local turn = 0
			if since > 1.5 and since < 2.4 then
				turn = 0.7 * smooth(1.5, 1.9, since)
			elseif since >= 2.4 and since < 3.1 then
				turn = 0.7 - 1.3 * smooth(2.4, 2.9, since)
			elseif since >= 3.1 then
				turn = -0.6 * (1 - smooth(3.1, 3.6, since))
			end
			local dir = CFrame.Angles(0, turn, 0):VectorToWorldSpace(front)
			if scene.mine and scene.cine and since >= 3.1 then
				local eye = HatchScene.shotAt(scene, t)
				dir = flatOf(eye - babyPoint(scene))
			elseif scene.mine and not scene.cine and since >= 3.4 then
				dir = scene.pose.LookVector -- cảnh phim xong: rồng con quay mặt về chủ
			end
			babyFace(scene, dir)
		end
	end
	if scene.mine and scene.cine then
		setBars(scene, smooth(0, BARS_IN, t) * (1 - smooth(line.cineEnd - BARS_OUT, line.cineEnd, t)))
		if t >= line.cineEnd then
			endCinematic(scene)
		end
	end
	if scene.mine and not scene.carded and t >= line.card then
		scene.carded = true
		skipButton.Visible = false
		showCard(scene)
	end
	eggCall(scene, "Update", dt)
	scene.skipping = false
	if scene.baby then
		local ok = pcall(scene.baby.Update, scene.baby, dt + (if scene.silent then 4.3 else 0)) -- bỏ qua: tua rồng con tới cuối hoạt ảnh Hatch
		if not ok then
			removeBaby(scene)
		end
	end
	-- Trứng đầu tiên: hết giờ thì server tự cho rồng ra đi theo, khi đó cất rồng của cảnh này
	local followed = scene.mine and payload.isFirst and scene.opened and player:GetAttribute("Element") ~= nil
	if followed or t > line.open + (if scene.mine then MINE_LEAVE else OTHERS_LEAVE) then
		finish(scene)
	end
end

-- Rồng chính và rồng phụ của mình đứng gần trứng thì mờ đi trong lúc quay, khỏi lọt khung. DragonController chỉ ghi
-- LocalTransparencyModifier khi độ mờ của nó đổi, và chạy trước HatchScene.step, nên phần ghi đè ở đây giữ được; trả lại giá trị cũ khi hết phim.
local BYSTANDER_RANGE, BYSTANDER_FADE = 14, 0.92
local bystander = 0
local touched: { [BasePart]: number } = setmetatable({}, { __mode = "k" }) :: any
local function stepBystanders(dt: number)
	local focus: Vector3? = nil
	for _, scene in scenes do
		if scene.mine and scene.cine and not scene.closed then
			focus = scene.pose.Position
		end
	end
	bystander = clamp(bystander + (if focus then 1 else -1) * dt / 0.5, 0, 1)
	local dragons = Workspace:FindFirstChild("DBBDragons")
	local seen: { [BasePart]: boolean } = {}
	local at = focus or lastFocus
	if dragons and at and bystander > 0 then
		for _, model in dragons:GetChildren() do
			local ok, pivot = pcall(function()
				return (model :: Model):GetPivot().Position
			end)
			if model:IsA("Model") and ok and (pivot - at).Magnitude < BYSTANDER_RANGE then
				for _, part in model:GetChildren() do
					if part:IsA("BasePart") then
						if touched[part] == nil then
							touched[part] = part.LocalTransparencyModifier
						end
						seen[part] = true
						part.LocalTransparencyModifier = math.max(touched[part], BYSTANDER_FADE * smooth(0, 1, bystander))
					end
				end
			end
		end
	end
	for part, original in touched do
		if not seen[part] then
			if part.Parent then
				part.LocalTransparencyModifier = original
			end
			touched[part] = nil :: any
		end
	end
	if focus then
		lastFocus = focus
	elseif bystander <= 0 then
		lastFocus = nil
	end
end

-- Đang xem trứng của mình nở (Hud ẩn bớt nút)
function HatchScene.isPlaying(): boolean
	for _, scene in scenes do
		if scene.mine and not scene.closed then
			return true
		end
	end
	return false
end

function HatchScene.step(dt: number)
	stepBystanders(dt)
	for i = #scenes, 1, -1 do
		local scene = scenes[i]
		if not scene.closed then
			advance(scene, dt)
		end
		if scene.closed then
			table.remove(scenes, i)
		end
	end
end

return HatchScene
