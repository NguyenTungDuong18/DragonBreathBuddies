-- Kiểm tra AudioController trong Roblox giả. Chạy: tools/lune run tests/audio.luau
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")
local WorldLayout = require("../src/shared/WorldLayout")
local Vector3, CFrame = roblox.Vector3, roblox.CFrame

local passed, failed = 0, 0
local function check(name, ok, detail)
	if ok then
		passed += 1
		print("  OK   " .. name)
	else
		failed += 1
		print("  LỖI  " .. name .. " -> " .. tostring(detail))
	end
end

local function build(ids, packs)
	local W = { clock = 0, queue = {}, played = {}, sounds = {}, plays = 0 }
	local function signal()
		local list = {}
		return { Connect = function(_, f)
			table.insert(list, f)
			return { Disconnect = function() end }
		end, Fire = function(_, ...)
			for _, f in list do
				f(...)
			end
		end }
	end
	local methods = {}
	local function new(class)
		local item = { ClassName = class, Name = class, attributes = {}, signals = {}, kids = {}, TimeLength = 1, IsLoaded = true, TimePosition = 0, Playing = false }
		if class == "Sound" then
			table.insert(W.sounds, item)
		end
		return setmetatable(item, { __index = methods, __newindex = function(t, k, v)
			rawset(t, k, v)
			if k == "Parent" and v then
				table.insert(v.kids, t)
			end
		end })
	end
	function methods:IsA(class)
		return self.ClassName == class or class == "BasePart" and self.ClassName == "Part"
	end
	function methods:FindFirstChild(name)
		for _, kid in self.kids do
			if kid.Name == name then
				return kid
			end
		end
		return nil
	end
	methods.WaitForChild = methods.FindFirstChild
	function methods:FindFirstChildWhichIsA(class)
		for _, kid in self.kids do
			if kid:IsA(class) then
				return kid
			end
		end
		return nil
	end
	function methods:GetAttribute(name)
		return self.attributes[name]
	end
	function methods:GetAttributeChangedSignal(name)
		self.signals[name] = self.signals[name] or signal()
		return self.signals[name]
	end
	function methods:SetAttribute(name, value)
		local changed = self.attributes[name] ~= value
		self.attributes[name] = value
		if changed and self.signals[name] then
			self.signals[name]:Fire()
		end
	end
	function methods:Destroy() end
	function methods:Play()
		self.Playing = true
		W.plays += 1
		table.insert(W.played, self.Name)
	end
	function methods:Pause()
		self.Playing = false
	end
	function methods:Stop()
		self.Playing = false
	end
	local services = {}
	local function service(name)
		if not services[name] then
			services[name] = new(name)
			services[name].Name = name
		end
		return services[name]
	end
	local Players, Input = service("Players"), service("UserInputService")
	Players.PlayerAdded = signal()
	Input.WindowFocused, Input.WindowFocusReleased = signal(), signal()
	local me = new("Player")
	me.UserId = 7
	Players.LocalPlayer = me
	function Players:GetPlayers()
		return { me }
	end
	function Players:GetPlayerByUserId(id)
		return if id == 7 then me else nil
	end
	local character = new("Model")
	local root = new("Part")
	root.Name = "HumanoidRootPart"
	root.CFrame = CFrame.new(0, 3, 0)
	root.Position = Vector3.new(0, 3, 0)
	root.AssemblyLinearVelocity = Vector3.zero
	root.Parent = character
	me.Character = character
	W.me, W.root = me, root
	service("Workspace").Terrain = new("Terrain")
	W.camera = { CFrame = CFrame.new(0, 5, 10) }
	service("Workspace").CurrentCamera = W.camera
	local crystal = new("Model")
	local pearl = new("Part")
	pearl.Position = Vector3.new(5, 2, 5)
	pearl.Parent = crystal
	crystal.attributes = { Health = 30, MaxHealth = 30, Alive = true }
	W.crystal = crystal
	local tags = service("CollectionService")
	function tags:GetTagged()
		return { crystal }
	end
	local added = signal()
	function tags:GetInstanceAddedSignal()
		return added
	end
	service("ContentProvider").PreloadAsync = function() end
	-- cây module
	local client, audio, shared = new("Folder"), new("Folder"), new("Folder")
	audio.Parent, shared.Name = client, "DBB"
	shared.Parent = service("ReplicatedStorage")
	local remotes = new("Folder")
	remotes.Name = "DBBRemotes"
	remotes.Parent = service("ReplicatedStorage")
	W.remotes = {}
	for _, name in { "BreathBegan", "BreathEnded", "FusionFired", "Reward", "Evolved", "Hatched" } do
		local remote = new("RemoteEvent")
		remote.Name = name
		remote.OnClientEvent = signal()
		remote.Parent = remotes
		W.remotes[name] = remote.OnClientEvent
	end
	W.ride = nil
	local loaded = {}
	local function module(name, parent, value)
		local item = new("ModuleScript")
		item.Name = name
		item.Parent = parent
		loaded[item] = value
		return item
	end
	module("WorldLayout", shared, WorldLayout)
	module("DragonController", client, { getMouth = function(key)
		return if key == "p7" then CFrame.new(1, 4, 0) else nil
	end })
	module("RideController", client, { info = function()
		return W.ride
	end })
	local env = {
		game = { GetService = function(_, name)
			return service(name)
		end },
		Instance = { new = new },
		Enum = roblox.Enum, Vector3 = Vector3, CFrame = CFrame, NumberRange = roblox.NumberRange,
		typeof = function(v)
			return if type(v) == "table" and rawget(v, "ClassName") then "Instance" else typeof(v)
		end,
		Random = { new = function()
			return { NextNumber = function(_, a, b)
				return (a or 0) + math.random() * ((b or 1) - (a or 0))
			end, NextInteger = function(_, a, b)
				return math.random(a, b)
			end }
		end },
		task = { spawn = function(f, ...)
			f(...)
		end, delay = function(s, f, ...)
			table.insert(W.queue, { at = W.clock + s, f = f, args = { ... } })
		end },
	}
	env.require = function(item)
		if not loaded[item] then
			local path = "src/client/Audio/" .. item.Name .. ".luau"
			local copy = table.clone(env)
			copy.script = item
			loaded[item] = luau.load(fs.readFile(path), { debugName = path, environment = copy })()
		end
		return loaded[item]
	end
	for _, name in { "AudioIds", "AudioPack", "Fallback", "SoundBook", "SoundPool", "Music", "AudioController" } do
		local item = module(name, audio, nil)
		-- "script.Parent.X" cần tra con theo tên
		rawset(audio, name, item)
	end
	table.clear(env.require(audio.AudioIds)) -- game đã có mã thật; bài thử tự chọn file nào có, file nào thiếu
	for key, value in ids or {} do
		env.require(audio.AudioIds)[key] = value
	end
	if packs then
		loaded[audio.AudioPack] = packs
	end
	W.env, W.audio = env, audio
	W.controller = env.require(audio.AudioController)
	W.music = env.require(audio.Music)
	W.book = env.require(audio.SoundBook)
	W.pool = env.require(audio.SoundPool)
	W.fallback = env.require(audio.Fallback)
	function W.advance(seconds)
		for _ = 1, math.ceil(seconds * 30) do
			W.clock += 1 / 30
			for i = #W.queue, 1, -1 do
				local item = W.queue[i]
				if W.clock >= item.at then
					table.remove(W.queue, i)
					item.f(table.unpack(item.args))
				end
			end
			for _, sound in W.sounds do
				if sound.Playing then
					sound.TimePosition += 1 / 30
				end
			end
			W.controller.step(1 / 30)
		end
	end
	function W.count(prefix)
		local n = 0
		for _, name in W.played do
			if string.find(name, "^" .. prefix) then
				n += 1
			end
		end
		return n
	end
	function W.active(prefix)
		local n = 0
		for _, sound in W.sounds do
			if sound.Playing and sound.Volume > 0.001 and string.find(sound.Name, "^" .. prefix) then
				n += 1
			end
		end
		return n
	end
	W.controller.init()
	return W
end

local function frames(w, seconds, each)
	for _ = 1, math.ceil(seconds * 30) do
		w.advance(1 / 30)
		each()
	end
end

local function sound(w, name)
	for _, s in w.sounds do
		if s.Name == name then
			return s
		end
	end
	return nil
end

print("== Chưa có mã âm thanh (tiếng có sẵn) ==")
local w = build()
w.advance(8)
check("có nhạc tự sinh khi chưa tải nhạc", w.count("NhacTam") >= 5, w.count("NhacTam"))
check("tiếng sóng nền đang chạy", w.active("SeaLoop") == 1, w.active("SeaLoop"))
local missing = {}
for name, entry in w.book.entries do
	if entry.group ~= "Music" and not string.find(name, "^BreathEnd") and not w.pool.sourceOf(if entry.variants > 1 then name .. "1" else name) then
		table.insert(missing, name)
	end
end
check("mọi tiếng đều có bản tạm", #missing == 0, table.concat(missing, ", "))
-- Mọi tên cue mới đều phát được (có bản tạm) và kêu đúng một lần
local CUE_SOUNDS = {
	MountRunStep = "MountRunStep", MountLeap = "MountLeap", MountFlip = "MountFlip", MountLand = "MountLand", DismountLand = "DismountLand",
	EggShake = "EggShake", EggCrack1 = "EggCrack1", EggCrack2 = "EggCrack2", EggCrack3 = "EggCrack3", EggBurst = "EggBurst",
	BabyPeek = "BabyPeek", BabyShake = "BabyShake",
	HatchReveal_Common = "HatchReveal_Common", HatchReveal_Rare = "HatchReveal_Rare", HatchReveal_Epic = "HatchReveal_Epic",
	HatchReveal_Legendary = "HatchReveal_Legendary", HatchReveal_Mythic = "HatchReveal_Mythic",
}
local cueMissing = {}
for cue, name in CUE_SOUNDS do
	local before = w.count(name)
	w.controller.cue(cue, CFrame.new(2, 2, 2))
	w.advance(0.2)
	if w.count(name) ~= before + 1 then
		table.insert(cueMissing, cue)
	end
end
check("mọi cue mới của Cưỡi và Trứng đều kêu đúng một lần", #cueMissing == 0, table.concat(cueMissing, ", "))
w.controller.cue("EggHold", CFrame.new(2, 2, 2))
w.advance(1)
check("EggHold: tiếng giữ chạy, EggBurst thì tắt", w.active("EggHold") == 1, w.active("EggHold"))
w.controller.cue("EggBurst", CFrame.new(2, 2, 2))
w.advance(1)
check("EggBurst thả tiếng giữ", w.active("EggHold") == 0, w.active("EggHold"))

w = build()
w.remotes.BreathBegan:Fire({ key = "p7", element = "Fire", targetId = "", at = 0, endsAt = 2 })
w.advance(0.5)
check("hơi thở: tiếng mở đầu và vòng lặp", w.count("BreathStartFire") == 1 and w.active("BreathLoopFire") == 1, w.active("BreathLoopFire"))
w.remotes.BreathEnded:Fire({ key = "p7", readyAt = 0 })
w.advance(0.5)
check("thả nút thì vòng lặp tắt", w.active("BreathLoopFire") == 0, w.active("BreathLoopFire"))
w.remotes.BreathBegan:Fire({ key = "p7", element = "Wind", targetId = "", at = 0, endsAt = 2 })
w.advance(3)
check("mất gói BreathEnded vẫn tự tắt", w.active("BreathLoopWind") == 0, w.active("BreathLoopWind"))
for _ = 1, 40 do
	w.remotes.BreathBegan:Fire({ key = "p7", element = "Ice", targetId = "", at = 0, endsAt = 2 })
	w.advance(0.05)
end
local made = 0
for _, s in w.sounds do
	made += if s.Name == "BreathLoopIce" then 1 else 0
end
check("gọi dồn dập không tạo quá số tiếng cho phép", made <= w.book.entries.BreathLoopIce.voices, made)
w.crystal:SetAttribute("Health", 27)
w.crystal:SetAttribute("Health", 15)
w.crystal:SetAttribute("Alive", false)
check("ngọc: trúng, nứt, vỡ", w.count("CrystalHit") == 1 and w.count("CrystalCrack") == 1 and w.count("CrystalBreak") == 1, "thiếu")

print("== Trứng nở: không kêu đôi ==")
w = build()
w.remotes.Hatched:Fire({ userId = 7, rarity = "Mythic", position = Vector3.new(0, 0, 10) })
w.advance(1)
check("trứng nở (cách cũ, chưa có cue): nhạc nền Hatch bắt đầu", w.music.sceneName() == "Hatch", tostring(w.music.sceneName()))
w.advance(6.4) -- mốc dự phòng khớp phim mới: bung vỏ ở giây 5,2, rồng con kêu ở 6,1
check("trứng nở cách cũ: ba vết nứt, vỡ vỏ, lộ diện, rồng con kêu", w.count("EggCrack") == 3 and w.count("EggBurst") == 1 and w.count("HatchReveal_Mythic") == 1 and w.count("BabyChirp") >= 1, w.count("EggCrack"))
check("hết cảnh thì nhạc Hatch dừng", w.music.sceneName() == nil, tostring(w.music.sceneName()))
-- Cutscene mới gọi cue giữa chừng: tiếng cũ đang xếp hàng phải bị bỏ, mỗi tiếng đúng một lần
w = build()
w.remotes.Hatched:Fire({ userId = 7, rarity = "Epic", position = Vector3.new(0, 0, 10) })
w.advance(0.3)
w.controller.cue("EggShake", CFrame.new(0, 2, 10))
w.advance(0.5)
w.controller.cue("EggCrack1", CFrame.new(0, 2, 10))
w.advance(0.8)
w.controller.cue("EggCrack2", CFrame.new(0, 2, 10))
w.advance(0.8)
w.controller.cue("EggCrack3", CFrame.new(0, 2, 10))
w.advance(0.8)
w.controller.cue("EggBurst", CFrame.new(0, 2, 10))
w.advance(0.4)
w.controller.cue("HatchReveal_Epic", CFrame.new(0, 2, 10))
w.advance(5)
check("có cue giữa chừng: không kêu đôi (nứt, vỡ, lộ diện)", w.count("EggCrack") == 3 and w.count("EggBurst") == 1 and w.count("HatchReveal_Epic") == 1 and w.count("EggShake") == 1, `{w.count("EggCrack")} {w.count("EggBurst")} {w.count("HatchReveal_Epic")} {w.count("EggShake")}`)
check("có cue: rồng con không bị gọi thêm bởi cách cũ", w.count("BabyChirp") == 0, w.count("BabyChirp"))
-- Đã từng nhận cue Egg*: lần nở sau Remote Hatched không tự đoán tiếng nữa
local shakes, cracks = w.count("EggShake"), w.count("EggCrack")
w.remotes.Hatched:Fire({ userId = 7, rarity = "Rare", position = Vector3.new(0, 0, 10) })
w.advance(5)
check("đã có đội Trứng gọi cue thì Remote Hatched không phát tiếng", w.count("EggShake") == shakes and w.count("EggCrack") == cracks and w.count("HatchReveal_Rare") == 0, w.count("EggCrack") - cracks)

print("== Tiếng theo ngữ cảnh ==")
w = build()
w.remotes.Evolved:Fire({ userId = 7, stage = "Adult" })
w.advance(1)
local _, _, duck = w.music.state()
check("nhạc hạ xuống lúc lên Trưởng thành", duck < 0.3, duck)
w.advance(4)
check("gầm sau khi thân mới hiện", w.count("AdultRoar") == 1, w.count("AdultRoar"))
w.me:SetAttribute("Stage", "Adult")
w.me:SetAttribute("Mounted", true)
w.advance(2.6)
check("tự đoán giờ khi chưa có ai gọi cue: đáp và gầm", w.count("AdultLand") == 1 and w.count("AdultRoar") == 2, w.count("AdultRoar"))
w.me:SetAttribute("Mounted", false)
w.controller.cue("AdultLand", CFrame.new(0, 0, 0))
w.me:SetAttribute("Mounted", true)
w.advance(3)
check("có cue thì không đoán nữa", w.count("AdultLand") == 2 and w.count("AdultRoar") == 2, w.count("AdultLand"))
w.controller.cue("MountRunStep", CFrame.new(0, 0, 0))
w.advance(0.3)
check("bước chân rồng lớn: tiếng bước và tiếng nặng", w.count("MountRunStep") == 1 and w.count("FootHeavy") == 1, w.count("FootHeavy"))
w.me:SetAttribute("Stage", "Youth")
w.controller.cue("MountRunStep", CFrame.new(0, 0, 0))
w.advance(0.3)
check("bước chân rồng Thiếu niên nhẹ hơn", w.count("FootYouth") == 1 and w.count("FootHeavy") == 1, w.count("FootYouth"))
w.controller.setSound(false)
local before = w.count("Ui") + w.count("Gold")
w.controller.ui("Click")
w.remotes.Reward:Fire({ gold = 10, hearts = 1, xp = 1 })
w.advance(1)
check("tắt âm thanh thì không phát nữa", w.count("Ui") + w.count("Gold") == before, "vẫn kêu")
w.controller.setSound(true)
w.remotes.Reward:Fire({ gold = 10, hearts = 1, xp = 1 })
w.advance(1)
check("bật lại thì kêu tiếp", w.count("Gold") == 2 and w.count("Heart") == 1, w.count("Gold"))
w.controller.play("GongKhongCo")
check("tên lạ không gây lỗi", true)
w.remotes.FusionFired:Fire({ position = Vector3.new(3000, 0, 0), scale = 1, keys = {}, recipe = "FireTornado" })
w.advance(1)
check("ngoài tầm nghe thì bỏ qua", w.count("StingFusion") == 0, w.count("StingFusion"))

print("== Biến thể, giới hạn số tiếng ==")
w = build()
local last, repeats, kinds, speeds = "", 0, {}, {}
for _ = 1, 40 do
	w.controller.play("AdultRoar", Vector3.new(0, 4, 5))
	local item = w.sounds[#w.sounds]
	for i = #w.played, #w.played do
		local name = w.played[i]
		if name == last then
			repeats += 1
		end
		last = name
		kinds[name] = true
	end
	speeds[item.PlaybackSpeed] = true
	w.advance(0.5)
end
local kindCount, speedCount = 0, 0
for _ in kinds do
	kindCount += 1
end
for _ in speeds do
	speedCount += 1
end
check("tiếng gầm có 4 biến thể, không lặp liền bản vừa kêu", kindCount == 4 and repeats == 0, `{kindCount} bản, {repeats} lần lặp liền`)
check("cao độ biến thiên nhẹ từng lần", speedCount > 5, speedCount)
local crowd = { "CrystalHit", "Gold", "MountRunStep", "FootHeavy", "FootYouth", "FootBaby", "BabyChirp", "BabyPeek", "BabyShake", "EggShake", "CaveDrip", "BirdCall", "LanternBell", "MountLeap", "MountFlip", "DismountLand", "AdultGrowl", "AdultBreathe", "BreathStartFire", "BreathStartIce", "BreathStartWind", "BreathStartStorm", "CrystalCrack" }
w.advance(2)
local plays = w.plays
for _, name in crowd do
	w.controller.play(name, Vector3.new(0, 3, 4))
end
local started = w.plays - plays
check("đang đông tiếng thì không quá giới hạn cùng lúc", started <= w.book.MAX_ACTIVE, started)
local plays2 = w.plays
w.controller.play("AdultRoar", Vector3.new(0, 4, 5))
w.controller.play("StingLevelUp")
w.controller.ui("Click")
check("khoảnh khắc lớn và giao diện vẫn kêu khi đông tiếng", w.plays - plays2 == 3, w.plays - plays2)

print("== Đã dán mã ==")
local IDS = {
	MusicPlazaNen = "101", MusicPlazaGiaiDieu = "102", MusicPlazaTrong = "103",
	MusicBayNen = "201", MusicBayGiaiDieu = "202", MusicBayTrong = "203",
	MusicFlightNen = "301", MusicFlightGiaiDieu = "302", MusicFlightTrong = "303",
	MusicCave = "401", MusicHatch = "501", MusicNight = "601",
	SfxPack = "701", LoopPack = "702", UiError = "666",
}
local PACKS = { CrystalBreak1 = { 10, 12, "Sfx" }, CrystalBreak2 = { 10, 12, "Sfx" }, CrystalBreak3 = { 10, 12, "Sfx" }, BreathLoopFire = { 20, 22, "Loop" }, UiError = { 1, 2, "Sfx" } }
w = build(IDS, PACKS)
w.advance(4)
check("quảng trường: chỉ nhạc quảng trường, nền và giai điệu", w.active("MusicPlazaNen") == 1 and w.active("MusicPlazaGiaiDieu") == 1 and w.active("MusicBay") == 0 and w.count("NhacTam") == 0, w.active("MusicBay"))
check("đứng yên: bộ gõ rút hết", w.active("MusicPlazaTrong") == 0, w.active("MusicPlazaTrong"))
check("đứng yên: giai điệu nhỏ hơn nền", sound(w, "MusicPlazaGiaiDieu").Volume < sound(w, "MusicPlazaNen").Volume, sound(w, "MusicPlazaGiaiDieu").Volume)
check("các lớp nhạc phát đồng bộ (lệch dưới 30 ms)", math.abs(sound(w, "MusicPlazaNen").TimePosition - sound(w, "MusicPlazaGiaiDieu").TimePosition) < 0.03, "")
check("nhạc lặp, riêng Hatch thì không", sound(w, "MusicPlazaNen").Looped == true, "")
w.controller.play("CrystalBreak")
local pack = w.sounds[#w.sounds]
check("tiếng trong gói phát đúng khúc, đúng gói", pack.SoundId == "rbxassetid://701" and pack.TimePosition == 10 and pack.PlaybackRegion.Max == 12, pack.SoundId)
w.remotes.BreathBegan:Fire({ key = "p7", element = "Fire", targetId = "", at = 0, endsAt = 2 })
w.advance(0.3)
local loopSound = sound(w, "BreathLoopFire")
check("tiếng lặp lấy từ gói vòng lặp", loopSound ~= nil and loopSound.SoundId == "rbxassetid://702" and loopSound.PlaybackRegion.Min == 20, loopSound and loopSound.SoundId)
w.controller.ui("Error")
check("mã riêng được ưu tiên hơn gói", w.sounds[#w.sounds].SoundId == "rbxassetid://666", w.sounds[#w.sounds].SoundId)

-- Chuyển lớp theo nhịp: cưỡi nhanh thì thêm trống, đúng vào phách
w = build(IDS, PACKS)
w.advance(6)
w.me:SetAttribute("Mounted", true)
w.ride = { flying = false, velocity = Vector3.new(12, 0, 0), yawRate = 0 }
local firstAt, onBeat = nil, nil
local trong = function()
	return sound(w, "MusicPlazaTrong")
end
for _ = 1, 90 do
	w.advance(1 / 30)
	local t = trong()
	if not firstAt and t and t.Volume > 0.001 then
		firstAt = w.clock
		local nen = sound(w, "MusicPlazaNen")
		local into = nen.TimePosition % 0.6
		onBeat = math.min(into, 0.6 - into)
	end
end
check("cưỡi nhanh: bộ gõ vào đúng phách", firstAt ~= nil and onBeat ~= nil and onBeat < 0.05, `{tostring(firstAt)} {tostring(onBeat)}`)
w.advance(4)
check("cưỡi nhanh: lớp bộ gõ ổn định ở 0,7", math.abs(w.music.levelOf("Plaza", "Trong") - 0.7) < 0.05, w.music.levelOf("Plaza", "Trong"))
check("cưỡi nhanh: ba lớp cùng phát, vẫn đồng bộ", w.active("MusicPlazaNen") == 1 and w.active("MusicPlazaGiaiDieu") == 1 and w.active("MusicPlazaTrong") == 1 and math.abs(sound(w, "MusicPlazaTrong").TimePosition - sound(w, "MusicPlazaNen").TimePosition) < 0.03, "")
local peak = 0
w.remotes.BreathBegan:Fire({ key = "p7", element = "Fire", targetId = "", at = 0, endsAt = 2 })
frames(w, 4, function()
	peak = math.max(peak, w.music.levelOf("Plaza", "Trong"))
end)
check("phun hơi: bộ gõ bùng lên", peak > 1.05, peak)
w.advance(4)
check("hết bùng thì trở lại mức cũ", math.abs(w.music.levelOf("Plaza", "Trong") - 0.7) < 0.05, w.music.levelOf("Plaza", "Trong"))
w.me:SetAttribute("Mounted", false)
w.ride = nil
w.advance(12)
check("đứng yên lâu: bộ gõ rút hết, giai điệu còn một nửa", w.music.levelOf("Plaza", "Trong") < 0.02 and math.abs(w.music.levelOf("Plaza", "GiaiDieu") - 0.45) < 0.05, `{w.music.levelOf("Plaza", "Trong")} {w.music.levelOf("Plaza", "GiaiDieu")}`)

w.root.Position = Vector3.new(200, 60, 50)
w.advance(4)
check("ra vịnh: đổi nhạc", w.active("MusicBayNen") == 1 and w.active("MusicPlazaNen") == 0, w.active("MusicPlazaNen"))
w.ride = { flying = true, velocity = Vector3.new(45, 0, 0), yawRate = 0 }
w.me:SetAttribute("Mounted", true)
w.advance(2)
local midBay, midFlight = sound(w, "MusicBayNen"), sound(w, "MusicFlightNen")
check("bay nhanh: lớp Cưỡi mây vào, cùng đồng hồ với Vịnh", midFlight ~= nil and math.abs(midBay.TimePosition - midFlight.TimePosition) < 0.03, midFlight and midBay.TimePosition - midFlight.TimePosition)
w.advance(4)
local name = w.music.state()
check("bay nhanh: cả ba lớp Cưỡi mây, Vịnh im", name == "Flight" and w.active("MusicFlightNen") == 1 and w.active("MusicFlightGiaiDieu") == 1 and w.active("MusicFlightTrong") == 1 and w.active("MusicBay") == 0, name)
check("tiếng gió khi bay: tầng nhẹ và tầng mạnh", w.active("FlightWindLo") == 1 and w.active("FlightWindHi") == 1, `{w.active("FlightWindLo")} {w.active("FlightWindHi")}`)
-- Cố tình làm lệch một lớp 250 ms: phải tự kéo về dưới 30 ms
sound(w, "MusicFlightGiaiDieu").TimePosition += 0.25
w.advance(1.6)
check("lớp bị lệch tự chỉnh về dưới 30 ms", math.abs(sound(w, "MusicFlightGiaiDieu").TimePosition - sound(w, "MusicFlightNen").TimePosition) < 0.03, sound(w, "MusicFlightGiaiDieu").TimePosition - sound(w, "MusicFlightNen").TimePosition)
w.ride = nil
w.me:SetAttribute("Mounted", false)
w.advance(8)
check("dừng bay: về nhạc vịnh, hết gió", (w.music.state()) == "Bay" and w.active("FlightWind") == 0 and w.active("MusicFlight") == 0, w.active("FlightWind"))
local flight = WorldLayout.Cave.flight[5]
w.root.Position = Vector3.new(flight.x, flight.y, flight.z)
w.camera.CFrame = CFrame.new(flight.x, flight.y, flight.z)
w.advance(12)
check("trong động: nhạc động, có giọt nước, hơi hang, sóng tắt", w.active("MusicCave") == 1 and w.count("CaveDrip") >= 1 and w.active("SeaLoop") == 0 and w.active("CaveAir") == 1, w.active("MusicCave"))
check("trong động: tiếng vang dài", w.pool.reverbLevel() > 0.9, w.pool.reverbLevel())
w.root.Position = Vector3.new(0, 3, 0)
w.camera.CFrame = CFrame.new(0, 5, 10)
w.advance(12)
check("ra ngoài: tiếng vang ngắn lại", w.pool.reverbLevel() < 0.1 and w.active("CaveAir") == 0, w.pool.reverbLevel())
w.controller.setMusic(false)
w.advance(4)
check("tắt nhạc", w.active("Music") == 0, w.active("Music"))

-- Chỉ tải một phần file: bài nào thiếu thì ở lại bài của vùng, không im lặng
local PARTIAL = { MusicPlazaNen = "101", MusicPlazaGiaiDieu = "102", MusicBayNen = "201", MusicBayGiaiDieu = "202" }
w = build(PARTIAL, {})
w.root.Position = Vector3.new(200, 60, 50)
w.advance(4)
w.ride = { flying = true, velocity = Vector3.new(45, 0, 0), yawRate = 0 }
w.me:SetAttribute("Mounted", true)
w.advance(6)
check("thiếu file Cưỡi mây: bay nhanh vẫn nghe nhạc Vịnh", (w.music.state()) == "Bay" and w.active("MusicBayNen") == 1, (w.music.state()))
w.controller.cue("EggShake", CFrame.new(0, 2, 10))
w.advance(4)
check("thiếu file Hatch: nhạc thường không bị tắt lặng", w.active("MusicBayNen") == 1, w.active("MusicBayNen"))

print("== Nhạc cảnh trứng nở, nhạc treo máy ==")
w = build(IDS, PACKS)
w.advance(3)
w.controller.cue("EggShake", CFrame.new(0, 2, 10))
w.advance(2.5)
local hatch = sound(w, "MusicHatch")
check("cue EggShake mở nhạc Hatch, phát một lần (không lặp)", w.music.sceneName() == "Hatch" and hatch ~= nil and hatch.Looped == false and hatch.Volume > 0.001, tostring(w.music.sceneName()))
check("nhạc Hatch bắt đầu từ đầu", hatch.TimePosition > 1.5 and hatch.TimePosition < 3.5, hatch.TimePosition)
check("nhạc thường nhường chỗ cho Hatch", w.music.weightOf("Plaza") < 0.3, w.music.weightOf("Plaza"))
w.controller.cue("HatchReveal_Epic", CFrame.new(0, 2, 10))
w.advance(6)
check("lộ diện: Hatch tàn, nhạc thường trở lại", w.music.sceneName() == nil and w.active("MusicHatch") == 0 and w.active("MusicPlazaNen") == 1, w.active("MusicHatch"))
local _, _, duckNow = w.music.state()
check("lộ diện: nhạc có hạ xuống rồi hồi lại", duckNow > 0.9, duckNow)
w = build(IDS, PACKS)
w.advance(70)
check("treo máy hơn một phút: nhạc đêm êm", (w.music.state()) == "Night" and w.active("MusicNight") == 1, (w.music.state()))
w.controller.ui("Click")
w.advance(8)
check("chạm vào thì về nhạc thường", (w.music.state()) == "Plaza" and w.active("MusicNight") == 0 and w.active("MusicPlazaNen") == 1, (w.music.state()))

print(`{passed} đạt, {failed} lỗi`)
if failed > 0 then
	error("Có bài kiểm tra không đạt")
end
