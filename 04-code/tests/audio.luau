-- Kiểm tra AudioController trong Roblox giả. Chạy: tools/lune run tests/audio.luau
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")
local WorldLayout = require("../src/shared/WorldLayout")
local Skills = require("../src/shared/Balance/Skills")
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

-- old: mọi nhóm chọn B, tức nguồn cũ (gói, mã riêng, tiếng tạm); mặc định là A, công thức nhiều lớp
local function build(ids, packs, old)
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
	function methods:GetChildren()
		return table.clone(self.kids)
	end
	function methods:Play()
		W.lastPlayed = self
		if string.find(self.Name, "^Gold") then
			W.lastGold = self
		end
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
	service("Workspace").GetServerTimeNow = function()
		return W.clock
	end
	service("RunService").IsStudio = function()
		return true
	end
	W.warns = {}
	W.camera = { CFrame = CFrame.new(0, 5, 10) }
	service("Workspace").CurrentCamera = W.camera
	service("ContentProvider").PreloadAsync = function() end
	-- cây module
	local client, audio, shared = new("Folder"), new("Folder"), new("Folder")
	audio.Parent, shared.Name = client, "DBB"
	shared.Parent = service("ReplicatedStorage")
	local remotes = new("Folder")
	remotes.Name = "DBBRemotes"
	remotes.Parent = service("ReplicatedStorage")
	W.remotes = {}
	-- quái giả: Configuration trong DBBMobs
	local mobs = new("Folder")
	mobs.Name = "DBBMobs"
	mobs.Parent = service("ReplicatedStorage")
	function W.mob(id)
		return mobs:FindFirstChild(id)
	end
	function W.addMob(id, kind, x, z, extra)
		local mob = new("Configuration")
		mob.Name = id
		mob.attributes = { Kind = kind, X = x, Y = 1, Z = z, Hp = 100, HpMax = 100, State = "Idle" }
		for key, value in extra or {} do
			mob.attributes[key] = value
		end
		mob.Parent = mobs
		return mob
	end
	for _, name in { "BreathBegan", "BreathEnded", "Reward", "Evolved", "Hatched", "SkillFired", "Hits", "MobAct", "MobDown", "PlayerHit", "BossEvent", "FusionStarted", "LevelUp", "SkillDenied" } do
		local remote = new(if name == "Hits" then "UnreliableRemoteEvent" else "RemoteEvent")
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
	local balance = new("Folder")
	balance.Name = "Balance"
	balance.Parent = shared
	module("Skills", balance, Skills)
	W.settings = { values = {} }
	function W.settings.get(key)
		return W.settings.values[key]
	end
	module("Settings", client, W.settings)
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
		warn = function(text)
			table.insert(W.warns, text)
		end,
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
	for _, name in { "AudioIds", "Library", "Recipes", "AudioPack", "AudioPackFast", "AudioPackFight", "Fallback", "SoundBook", "SoundPool", "Music", "AudioController" } do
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
	W.recipes = env.require(audio.Recipes)
	W.library = env.require(audio.Library)
	function W.library_loud(id)
		for _, take in W.library do
			if id == "rbxassetid://" .. take.id then
				return take.loud
			end
		end
		return 0
	end
	W.fight = env.require(audio.AudioPackFight)
	W.packOld = env.require(audio.AudioPack)
	W.env.cleanup = nil
	for _, group in W.recipes.GROUPS do
		W.recipes.choose(group, if old then "B" else "A")
	end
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
local w = build(nil, nil, true)
w.advance(8)
check("có nhạc tự sinh khi chưa tải nhạc", w.count("NhacTam") >= 5, w.count("NhacTam"))
check("tiếng sóng nền đang chạy", w.active("SeaLoop") == 1, w.active("SeaLoop"))
local missing = {}
for name, entry in w.book.entries do
	local isFight = w.fight[name] ~= nil or w.fight[name .. "1"] ~= nil
	local isNew = string.find(name, "^Area") or table.find({ "OwlCall", "UiHover", "BreathReady", "BreathEmpty", "XpTick", "EvolveReveal", "FlightSwoosh" }, name) ~= nil -- cue Mốc 7B, chỉ có trong công thức
	if entry.group ~= "Music" and not isFight and not isNew and not string.find(name, "^BreathEnd") and not w.pool.sourceOf(if entry.variants > 1 then name .. "1" else name) then
		table.insert(missing, name)
	end
end
check("mọi tiếng cũ đều có bản tạm (tiếng chiến đấu mới không dùng tiếng có sẵn của Roblox)", #missing == 0, table.concat(missing, ", "))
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
w.advance(0.5)
local breathTop = sound(w, "BreathLoopWind").Volume -- so với lúc đầu: độ to tuyệt đối nay tùy mức cân của bản thu
w.advance(7.5)
check("giữ phun 8 giây: hơi vẫn kêu và đã lắng xuống", w.active("BreathLoopWind") == 1 and sound(w, "BreathLoopWind").Volume < breathTop * 0.7, sound(w, "BreathLoopWind").Volume)
w.me:SetAttribute("DownUntil", 99)
w.advance(0.5)
check("ngất lúc đang phun thì hơi tắt dù thiếu BreathEnded", w.active("BreathLoopWind") == 0, w.active("BreathLoopWind"))
w.me:SetAttribute("DownUntil", nil)
w.me:SetAttribute("Element", "Storm")
w.controller.cue("BreathOn", CFrame.new(0, 3, 0))
w.remotes.BreathBegan:Fire({ key = "p7", element = "Storm", at = 0 })
w.advance(0.5)
check("cue BreathOn: kêu ngay, Remote tới sau không mở lại", w.count("BreathStartStorm") == 1 and w.active("BreathLoopStorm") == 1, w.count("BreathStartStorm"))
w.controller.cue("BreathOff", CFrame.new(0, 3, 0))
w.advance(0.5)
check("cue BreathOff: tắt ngay", w.active("BreathLoopStorm") == 0, w.active("BreathLoopStorm"))
w = build()
for _ = 1, 40 do
	w.remotes.BreathBegan:Fire({ key = "p7", element = "Ice", targetId = "", at = 0, endsAt = 2 })
	w.advance(0.05)
end
local made = 0
for _, s in w.sounds do
	made += if s.Name == "BreathLoopIce" then 1 else 0
end
check("gọi dồn dập không tạo quá số tiếng cho phép", made <= w.book.entries.BreathLoopIce.voices, made)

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
local wrongName = {}
for name in w.pool.fallbackLog do
	if string.find(name, "^EggBurst%d") or string.find(name, "^HatchReveal_%a+%d") then
		table.insert(wrongName, name)
	end
end
check("hẹn giờ tiếng chỉ có một bản: không tra nhầm tên bản thứ 1", #wrongName == 0, table.concat(wrongName, ", "))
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
w.controller.play("MountLand", Vector3.new(3000, 0, 0))
check("ngoài tầm nghe thì bỏ qua", w.count("MountLand") == 0, w.count("MountLand"))

print("== Biến thể, giới hạn số tiếng ==")
w = build()
local last, repeats, kinds, speeds = "", 0, {}, {}
for _ = 1, 40 do
	w.controller.play("AdultRoar", Vector3.new(0, 4, 5))
	for _, item in w.sounds do
		if item.Name == "AdultRoar" and item.Playing and math.abs(item.TimePosition - item.PlaybackRegion.Min) < 0.02 then
			repeats += if item.SoundId == last then 1 else 0
			last = item.SoundId
			kinds[last] = true
			speeds[item.PlaybackSpeed] = true
			item.TimePosition += 0.5
		end
	end
	w.advance(8) -- đợi tiếng gầm dài kêu hết
end
local kindCount, speedCount = 0, 0
for _ in kinds do
	kindCount += 1
end
for _ in speeds do
	speedCount += 1
end
check("tiếng gầm đổi bản thu, không lặp liền bản vừa kêu", kindCount == #w.recipes.of("AdultRoar")[1].sources and repeats == 0, `{kindCount} bản, {repeats} lần lặp liền`)
check("cao độ biến thiên nhẹ từng lần", speedCount > 5, speedCount)
local crowd = { "Heart", "Gold", "MountRunStep", "FootHeavy", "FootYouth", "FootBaby", "BabyChirp", "BabyPeek", "BabyShake", "EggShake", "CaveDrip", "BirdCall", "LanternBell", "MountLeap", "MountFlip", "DismountLand", "AdultGrowl", "AdultBreathe", "BreathStartFire", "BreathStartIce", "BreathStartWind", "BreathStartStorm" }
w.advance(2)
local plays = w.plays
for _, name in crowd do
	w.controller.play(name, Vector3.new(0, 3, 4))
end
check("đang đông tiếng thì không quá giới hạn cùng lúc", w.pool.activeCount() <= w.book.MAX_ACTIVE and w.plays > plays, w.pool.activeCount())
local plays2 = w.plays
w.controller.play("AdultRoar", Vector3.new(0, 4, 5))
w.controller.play("LevelUp")
w.controller.ui("Click")
check("khoảnh khắc lớn và giao diện vẫn kêu khi đông tiếng", w.plays - plays2 >= 3, w.plays - plays2)

print("== Đã dán mã ==")
local IDS = {
	MusicPlazaNen = "101", MusicPlazaGiaiDieu = "102", MusicPlazaTrong = "103",
	MusicBayNen = "201", MusicBayGiaiDieu = "202", MusicBayTrong = "203",
	MusicFlightNen = "301", MusicFlightGiaiDieu = "302", MusicFlightTrong = "303",
	MusicCave = "401", MusicHatch = "501", MusicNight = "601",
	SfxPack = "701", LoopPack = "702", UiError = "666",
}
local PACKS = { MountLand1 = { 10, 12, "Sfx" }, MountLand2 = { 10, 12, "Sfx" }, MountLand3 = { 10, 12, "Sfx" }, BreathLoopFire = { 20, 22, "Loop" }, UiError = { 1, 2, "Sfx" } }
w = build(IDS, PACKS, true)
w.advance(4)
check("quảng trường: chỉ nhạc quảng trường, nền và giai điệu", w.active("MusicPlazaNen") == 1 and w.active("MusicPlazaGiaiDieu") == 1 and w.active("MusicBay") == 0 and w.count("NhacTam") == 0, w.active("MusicBay"))
check("đứng yên: bộ gõ rút hết", w.active("MusicPlazaTrong") == 0, w.active("MusicPlazaTrong"))
check("đứng yên: giai điệu nhỏ hơn nền", sound(w, "MusicPlazaGiaiDieu").Volume < sound(w, "MusicPlazaNen").Volume, sound(w, "MusicPlazaGiaiDieu").Volume)
check("các lớp nhạc phát đồng bộ (lệch dưới 30 ms)", math.abs(sound(w, "MusicPlazaNen").TimePosition - sound(w, "MusicPlazaGiaiDieu").TimePosition) < 0.03, "")
check("nhạc lặp, riêng Hatch thì không", sound(w, "MusicPlazaNen").Looped == true, "")
w.controller.play("MountLand")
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

print("== Chiến đấu: gói tiếng khớp sách tiếng ==")
w = build()
local orphan, unpacked, wrongVariants = {}, {}, {}
local onlyNew = { "OwlCall", "AreaBiaRung", "AreaSuoiDomDom", "AreaRungSau", "AreaSanMocTinh" } -- tiếng nền khu rừng mới có, bản cũ là im lặng
for name in w.fight do
	local base = string.gsub(name, "%d$", "")
	local entry = w.book.entries[name] or w.book.entries[base]
	if not entry then
		table.insert(orphan, name)
	end
end
for name, entry in w.book.entries do
	if entry.group ~= "Music" and not table.find(onlyNew, name) and w.packOld[name] == nil and w.packOld[name .. "1"] == nil and w.fallback.refs[name] == nil and w.fight[name] == nil and w.fight[name .. "1"] == nil then
		table.insert(unpacked, name)
	end
	if w.fight[name .. "1"] then
		for i = 1, entry.variants do
			if not w.fight[name .. i] then
				table.insert(wrongVariants, name .. i)
			end
		end
		if w.fight[name .. (entry.variants + 1)] then
			table.insert(wrongVariants, name .. "+")
		end
	end
end
check("mọi tiếng trong gói chiến đấu đều có mục trong SoundBook", #orphan == 0, table.concat(orphan, ", "))
check("mọi mục SoundBook đều có tiếng (gói cũ, gói chiến đấu hoặc tiếng tạm)", #unpacked == 0, table.concat(unpacked, ", "))
check("số biến thể trong SoundBook khớp gói", #wrongVariants == 0, table.concat(wrongVariants, ", "))
local builtin = {}
for name in w.fight do
	if w.fallback.refs[name] or w.fallback.refs[(string.gsub(name, "%d$", ""))] then
		table.insert(builtin, name)
	end
end
check("tiếng mới là tiếng tự làm: không có bản tạm của Roblox", #builtin == 0, table.concat(builtin, ", "))
local overlap = {}
for name in w.fight do
	if w.packOld[name] then
		table.insert(overlap, name)
	end
end
check("gói chiến đấu không trùng tên với gói cũ", #overlap == 0, table.concat(overlap, ", "))
local badRegion = 0
for _, region in w.fight do
	if not (region[2] > region[1] and region[3] == "Fight") then
		badRegion += 1
	end
end
check("mốc thời gian gói chiến đấu hợp lệ", badRegion == 0, badRegion)

print("== Chiến đấu: chưa có mã thì im lặng, không lỗi, có ghi log ==")
w = build(nil, nil, true)
w.me:SetAttribute("Element", "Fire")
w.addMob("m1", "MangTinh", 6, 6)
w.remotes.SkillFired.Fire(w.remotes.SkillFired, { key = "p7", skill = "FireBall", origin = Vector3.new(0, 3, 0), aim = Vector3.new(0, 3, -40), at = 0, seed = 1 })
w.remotes.Hits:Fire({ { id = "m1", amount = 5, kind = "Breath", strong = false }, { id = "m1", amount = 9, kind = "Skill", strong = true } })
w.remotes.PlayerHit:Fire({ amount = 20, from = Vector3.zero, kind = "Mob", hp = 80 })
w.advance(2)
check("chưa có mã: chiêu, trúng, bị trúng không kêu và không lỗi", w.count("FireBall") + w.count("HitFire") + w.count("PlayerHurt") == 0, w.count("FireBall"))
check("tiếng thiếu mã được ghi log (tên và trạng thái)", w.pool.fallbackLog.FireBallCast1 == "thiếu" or w.pool.fallbackLog.FireBallCast2 == "thiếu" or w.pool.fallbackLog.FireBallCast3 == "thiếu", "")
local seen, doubled = {}, 0
for _, text in w.warns do
	doubled += if seen[text] then 1 else 0
	seen[text] = true
end
check("Studio in cảnh báo mỗi tiếng thiếu mã đúng một lần", #w.warns > 0 and doubled == 0, doubled)

local stray = {}
for name, region in require("../src/client/Audio/AudioPackFast") do
	if not w.fight[name] or region[2] >= 10 or region[2] <= region[1] then
		table.insert(stray, name)
	end
end
check("gói nhanh: tiếng nào cũng có bản dự phòng ở gói chiến đấu, file dưới 10 giây", #stray == 0, table.concat(stray, ", "))
w = build({ FightPack = "801", Fast1Pack = "901", Fast2Pack = "902", Fast3Pack = "903", Fast4Pack = "904", Fast5Pack = "905" }, nil, true)
check("có mã gói nhanh thì tiếng trúng lấy từ gói nhanh, tiếng hẹn giờ vẫn ở gói chiến đấu", string.find(w.pool.sourceOf("HitFireLight1").id, "90%d") ~= nil and w.pool.sourceOf("BossSlam1").id == "rbxassetid://801", w.pool.sourceOf("HitFireLight1").id)

print("== Chiến đấu: đã dán mã gói ==")
local FIGHT_IDS = { FightPack = "801", SfxPack = "701" }
local function fight()
	local f = build(FIGHT_IDS, nil)
	f.me:SetAttribute("Element", "Ice")
	f.addMob("m1", "MangTinh", 8, 8)
	f.addMob("m2", "CuMoc", -9, 4)
	f.addMob("boss", "MocTinh", 0, -60, { Hp = 22600, HpMax = 22600 })
	f.advance(0.1)
	return f
end
w = fight()
local fired = w.sounds[#w.sounds]
-- Chiêu: mỗi chiêu một tiếng tung và một tiếng nổ đúng lúc
local blastAt = {}
for _, skill in w.book.SKILLS do
	w = fight()
	w.remotes.SkillFired:Fire({ key = "p7", skill = skill, origin = Vector3.new(0, 3, 0), aim = Vector3.new(0, 3, -40), targets = { "m1", "m2" }, at = 0, seed = 1 })
	w.advance(0.05)
	local castNow = w.count(skill .. "Cast")
	w.advance(3.2)
	blastAt[skill] = { castNow, w.count(skill .. "Blast") }
end
local badSkill = {}
for skill, v in blastAt do
	if v[1] ~= 1 or v[2] < 1 then
		table.insert(badSkill, `{skill} {v[1]}/{v[2]}`)
	end
end
check("8 chiêu: tung ngay một tiếng, nổ ít nhất một tiếng", #badSkill == 0, table.concat(badSkill, ", "))
w = fight()
w.remotes.SkillFired:Fire({ key = "p7", skill = "FireBall", origin = Vector3.new(0, 3, 0), aim = Vector3.new(0, 3, -60), at = 0, seed = 1 })
w.advance(0.3)
local early = w.count("FireBallBlast")
w.advance(0.6)
check("cầu lửa nổ đúng lúc bay tới (60 stud / 90 mỗi giây = 0,67 giây)", early == 0 and w.count("FireBallBlast") == 1, `{early} {w.count("FireBallBlast")}`)
w = fight()
w.remotes.SkillFired:Fire({ key = "p7", skill = "StormChain", origin = Vector3.new(0, 3, 0), aim = Vector3.new(8, 3, 8), targets = { "m1", "m2", "mX" }, at = 0, seed = 1 })
w.advance(1)
check("xích sét: nổ ở từng mục tiêu có thật", w.count("StormChainBlast") == 2, w.count("StormChainBlast"))
w = fight()
w.remotes.SkillFired:Fire({ key = "p7", skill = "StormStep", origin = Vector3.new(0, 3, 0), aim = Vector3.new(0, 3, -30), at = 0, seed = 1 })
w.advance(1)
check("dịch chuyển sét: nổ hai đầu", w.count("StormStepBlast") == 2, w.count("StormStepBlast"))
w = fight()
w.controller.cue("CastFire1", CFrame.new(0, 3, 0))
w.advance(0.2)
w.remotes.SkillFired:Fire({ key = "p7", skill = "FireBall", origin = Vector3.new(0, 3, 0), aim = Vector3.new(0, 3, -60), at = 0, seed = 1 })
w.advance(1.5)
check("có cue CastFire1 thì Remote SkillFired của mình không kêu tiếng tung lần nữa (vẫn nổ)", w.count("FireBallCast") == 1 and w.count("FireBallBlast") == 1, `{w.count("FireBallCast")} {w.count("FireBallBlast")}`)
w = fight()
w.remotes.SkillFired:Fire({ key = "p9", skill = "IceLance", origin = Vector3.new(20, 3, 0), aim = Vector3.new(20, 3, -40), at = 0, seed = 1 })
w.advance(1.5)
check("chiêu của người khác nghe nhỏ hơn", w.count("IceLanceCast") == 1 and w.sounds[#w.sounds].Volume < 1, "")
w = fight()
w.remotes.SkillFired:Fire({ key = "p9", skill = "IceLance", origin = Vector3.new(900, 3, 0), aim = Vector3.new(900, 3, -40), at = 0, seed = 1 })
w.advance(1)
check("chiêu ngoài tầm nghe thì im", w.count("IceLanceCast") == 0, w.count("IceLanceCast"))

-- Trúng đòn: 4 hệ, nhẹ nặng, gộp tiếng dày
for _, element in w.book.ELEMENTS do
	w = fight()
	w.me:SetAttribute("Element", element)
	w.remotes.Hits:Fire({ { id = "m1", amount = 3, kind = "Breath", strong = false }, { id = "m2", amount = 3, kind = "Breath", strong = false } })
	w.advance(0.3)
	local light = w.count("Hit" .. element .. "Light")
	w.remotes.Hits:Fire({ { id = "m1", amount = 30, kind = "Skill", strong = true } })
	w.advance(0.3)
	check("trúng đòn hệ " .. element .. ": nhẹ rồi nặng, đúng tên hệ", light == 2 and w.count("Hit" .. element .. "Heavy") == 1, `{light} {w.count("Hit" .. element .. "Heavy")}`)
end
w = fight()
local crowd = {}
for i = 1, 12 do
	table.insert(crowd, { id = "m1", amount = 1, kind = "Breath", strong = false })
end
w.remotes.Hits:Fire(crowd)
w.advance(0.2)
check("gộp tiếng trúng dày: 12 nhịp cùng lúc chỉ kêu tối đa 2 tiếng nhẹ", w.count("HitIceLight") == 2, w.count("HitIceLight"))
w.remotes.Hits:Fire({ { id = "m1", amount = 1, kind = "Burn", strong = false }, { id = "m2", amount = 1, kind = "Burn", strong = false } })
w.advance(0.2)
check("hai nhịp cháy cùng lúc chỉ kêu một tiếng", w.count("HitFireLight") == 1, w.count("HitFireLight"))
w = fight()
for _ = 1, 20 do
	w.remotes.Hits:Fire({ { id = "m1", amount = 1, kind = "Burn", strong = false } })
	w.advance(0.1)
end
check("lửa cháy dồn dập 2 giây: xèo tối đa 5 lần", w.count("HitFireLight") >= 3 and w.count("HitFireLight") <= 5, w.count("HitFireLight"))
w = fight()
w.controller.cue("HitBreath", CFrame.new(5, 3, 5))
w.remotes.Hits:Fire({ { id = "m1", amount = 3, kind = "Breath", strong = false } })
w.advance(0.2)
check("cue HitBreath vừa kêu thì Remote Hits cùng lúc im (không kêu đôi)", w.count("HitIceLight") == 1, w.count("HitIceLight"))
w.advance(1)
w.remotes.Hits:Fire({ { id = "m1", amount = 3, kind = "Breath", strong = false } })
w.advance(0.2)
check("hết cửa sổ cue thì Remote Hits lại kêu", w.count("HitIceLight") == 2, w.count("HitIceLight"))
for cue, name in { HitSkill = "HitIceHeavy", HitStrong = "HitIceHeavy", MobPurify = "MobPurify", PlayerHurt = "PlayerHurt", PlayerDown = "PlayerDown", PlayerUp = "PlayerUp", BreathEmpty = "BreathEmpty", BreathReady = "BreathReady", XpTick = "XpTick", LevelUp = "LevelUp", EvolveStart = "EvolveStart", EvolveReveal = "EvolveReveal", Deny = "NoMana", CastFusion = "FusionScene", CastWind2 = "WindVortexCast", CastStorm2 = "StormStepCast" } do
	w = fight()
	w.controller.cue(cue, CFrame.new(5, 3, 5))
	w.advance(0.2)
	check("cue " .. cue .. " kêu " .. name .. " ngay", w.count(name) == 1, w.count(name))
end
w = fight()
w.remotes.Hits:Fire({ { id = "m1", amount = 3, kind = "Breath", strong = false } })
w.controller.cue("HitBreath", CFrame.new(8, 3, 8))
w.advance(0.1)
check("Remote Hits kêu trước, cue cùng khung hình tới sau: không kêu đôi", w.count("HitIceLight") == 1, w.count("HitIceLight"))
w = fight()
w.controller.cue("HitSkill", CFrame.new(8, 3, 8))
w.remotes.Hits:Fire({ { id = "m1", amount = 9, kind = "Skill", strong = false } })
w.advance(0.1)
check("đã có cue trúng: quái vẫn kêu đau", w.count("HitIceHeavy") == 1 and w.count("MangHurt") == 1, w.count("MangHurt"))
w.controller.cue("GongKhongCo", CFrame.new(0, 3, 0))
w.me:SetAttribute("Stage", "Adult")
w.me:SetAttribute("Mounted", true)
w.advance(2.6)
check("cue lạ không làm tắt tiếng tự đoán lúc lên rồng", w.count("AdultLand") == 1, w.count("AdultLand"))
local STRIKE = { id = "m2", act = "Swoop", shape = "Cone", origin = Vector3.new(-9, 1, 4), yaw = 0, range = 12, radius = 4, angle = 60 }
local function strikeIn(f, seconds)
	local act = table.clone(STRIKE)
	act.at, act.hitAt = f.clock, f.clock + seconds
	f.remotes.MobAct:Fire(act)
end
w = fight()
strikeIn(w, 0.6)
w.advance(0.2)
w.mob("m2"):SetAttribute("State", "Purify")
w.advance(0.8)
check("quái bị hạ lúc đang gồng: không có tiếng ra đòn", w.count("CuMocWindup") == 1 and w.count("CuMocStrike") == 0, w.count("CuMocStrike"))

-- Quái gồng, đánh, tan; boss
w = fight()
w.remotes.MobAct:Fire({ id = "m2", act = "Swoop", at = w.clock, hitAt = w.clock + 0.9, shape = "Cone", origin = Vector3.new(-9, 1, 4), yaw = 0, range = 8, radius = 4, angle = 60 })
w.advance(0.3)
local windup, early2 = w.count("CuMocWindup"), w.count("CuMocStrike")
w.advance(1)
check("quái gồng ngay, ra đòn đúng giờ hitAt (0,9 giây sau)", windup == 1 and early2 == 0 and w.count("CuMocStrike") == 1, `{windup} {early2} {w.count("CuMocStrike")}`)
w = fight()
w.remotes.MobAct:Fire({ id = "boss", act = "Ring", at = w.clock, hitAt = w.clock + 1.5, shape = "Ring", origin = Vector3.new(0, 1, -60) })
w.remotes.MobAct:Fire({ id = "boss", act = "Roots", at = w.clock, hitAt = w.clock + 1.5, shape = "Circle", origin = Vector3.new(0, 1, -60) })
w.remotes.MobAct:Fire({ id = "boss", act = "Sweep", at = w.clock, hitAt = w.clock + 0.9, shape = "Cone", origin = Vector3.new(0, 1, -60) })
w.advance(1.2)
w.remotes.MobAct:Fire({ id = "boss", act = "Dazed", at = w.clock, hitAt = w.clock + 0.3, shape = "Circle", origin = Vector3.new(0, 1, -60), range = 0 })
w.remotes.MobAct:Fire({ id = "boss", act = "Appear", at = w.clock, hitAt = w.clock + 0.3, shape = "Circle", origin = Vector3.new(0, 1, -60) })
w.remotes.MobAct:Fire({ id = "boss", act = "Rage", at = w.clock, hitAt = w.clock + 0.3, shape = "Circle", origin = Vector3.new(0, 1, -60), range = 0 })
w.advance(1)
check("Mộc Tinh: Rage là tiếng rống, Dazed và Appear không kêu quật cành", w.count("BossRoar") == 1 and w.count("BossSlam") == 1, `{w.count("BossRoar")} {w.count("BossSlam")}`)
check("Mộc Tinh: vòng gai, rễ, quật cành mỗi đòn một tiếng", w.count("BossThorns") == 1 and w.count("BossRoots") == 1 and w.count("BossSlam") == 1, `{w.count("BossThorns")} {w.count("BossRoots")} {w.count("BossSlam")}`)
w = fight()
w.remotes.MobDown:Fire({ id = "m1", kind = "MangTinh", position = Vector3.new(8, 1, 8), by = { 7 } })
w.me:SetAttribute("Area", "SanMocTinh")
w.remotes.MobDown:Fire({ id = "boss", kind = "MocTinh", position = Vector3.new(0, 1, -60), by = { 7 } })
w.remotes.BossEvent:Fire({ kind = "Down", boss = "MocTinh", area = "SanMocTinh", at = 0 })
w.advance(0.3)
check("hạ quái: thanh tẩy; hạ boss: thanh tẩy lớn và nhạc hạ xuống", w.count("MobPurify") == 1 and w.count("BossPurify") == 1 and select(3, w.music.state()) < 0.5, `{w.count("MobPurify")} {w.count("BossPurify")}`)
w = fight()
w.remotes.PlayerHit:Fire({ amount = 40, from = Vector3.zero, kind = "Mob", hp = 60 })
w.advance(0.3)
check("bị trúng: tiếng đau, nhạc hạ khi đòn nặng", w.count("PlayerHurt") == 1 and select(3, w.music.state()) < 0.8, w.count("PlayerHurt"))
w = fight()
w.me:SetAttribute("Area", "SanMocTinh")
w.remotes.BossEvent:Fire({ kind = "Soon", boss = "MocTinh", area = "SanMocTinh", at = 0 })
w.advance(2.5)
local gongs = w.count("BossGong")
w.remotes.BossEvent:Fire({ kind = "Appear", boss = "MocTinh", area = "SanMocTinh", at = 0 })
w.advance(1)
check("cồng báo boss: 3 hồi trước 2 phút, rồi cồng và rống khi xuất hiện", gongs == 3 and w.count("BossGong") == 4 and w.count("BossRoar") == 1, `{gongs} {w.count("BossGong")} {w.count("BossRoar")}`)
w = fight()
w.remotes.SkillDenied:Fire({ slot = 1, reason = "Mana" })
w.advance(0.3)
w.remotes.SkillDenied:Fire({ slot = 2, reason = "Locked" })
w.advance(0.3)
check("hết mana: tiếng riêng; bị khóa: tiếng lỗi giao diện", w.count("NoMana") == 1 and w.count("UiError") == 1, `{w.count("NoMana")} {w.count("UiError")}`)

-- Hợp Hơi đúng mốc
w = fight()
w.remotes.FusionStarted:Fire({ userId = 7, pair = "FireTornado", main = "d1", companion = "d2", origin = Vector3.new(0, 3, 0), aim = Vector3.new(0, 3, -30), at = w.clock, duet = false })
w.advance(0.5)
local sceneOnly = w.count("FusionScene") == 1 and w.count("FusionPair_FireTornado") == 0
w.advance(1.0)
local before = w.count("FusionPair_FireTornado")
w.advance(0.4)
check("Hợp Hơi: cảnh 3,2 giây phát ngay, tiếng chiêu của cặp vào đúng giây 1,6", sceneOnly and before == 0 and w.count("FusionPair_FireTornado") == 1, `{sceneOnly} {before} {w.count("FusionPair_FireTornado")}`)
w = fight()
w.remotes.FusionStarted:Fire({ userId = 7, pair = "Resonance", main = "d1", companion = "d2", origin = Vector3.new(0, 3, 0), aim = Vector3.new(0, 3, -30), at = w.clock - 0.5, duet = false })
w.advance(0.05)
local scene = nil
for _, sound in w.sounds do
	if sound.Name == "FusionScene" then
		scene = sound
	end
end
local region = { w.recipes.of("FusionScene")[1].sources[1].from }
check("tới trễ 0,5 giây thì bỏ qua 0,5 giây đầu của cảnh (tiếng cùng nhịp hình)", scene ~= nil and math.abs(scene.TimePosition - (region[1] + 0.5)) < 0.1, scene and scene.TimePosition - region[1])
w.advance(1.2)
check("tới trễ 0,5 giây: tiếng chiêu vào sớm 0,5 giây (giây 1,1)", w.count("FusionPair_Resonance") == 1, w.count("FusionPair_Resonance"))
w = fight()
w.controller.cue("CastFusion", CFrame.new(0, 3, 0))
w.remotes.FusionStarted:Fire({ userId = 7, pair = "FireTornado", main = "d1", companion = "d2", origin = Vector3.new(0, 3, 0), aim = Vector3.new(0, 3, -30), at = w.clock, duet = false })
w.advance(2)
check("có cue CastFusion thì FusionStarted không kêu cảnh lần nữa, vẫn có tiếng chiêu", w.count("FusionScene") == 1 and w.count("FusionPair_FireTornado") == 1, `{w.count("FusionScene")} {w.count("FusionPair_FireTornado")}`)
w = fight()
w.remotes.FusionStarted:Fire({ userId = 9, pair = "Resonance", main = "d1", companion = "d2", origin = Vector3.new(9000, 3, 0), aim = Vector3.zero, at = w.clock, duet = false })
w.advance(2)
check("Hợp Hơi của người ở xa quá tầm thì im", w.count("FusionScene") == 0, w.count("FusionScene"))

-- Người chơi: lên cấp, ngất, tỉnh, máu thấp, chiêu sẵn sàng, nhặt vảy
w = fight()
w.remotes.LevelUp:Fire({ userId = 7, level = 5, points = 3 })
w.me:SetAttribute("Level", 4)
w.me:SetAttribute("Level", 5)
w.advance(0.3)
check("lên cấp: một khúc hiệu (Remote LevelUp thay cách đoán theo attribute)", w.count("LevelUp") == 1, w.count("LevelUp"))
w = fight()
w.me:SetAttribute("DownUntil", w.clock + 15)
w.advance(0.3)
w.me:SetAttribute("DownUntil", nil)
w.advance(0.3)
check("ngất rồi tỉnh theo attribute DownUntil", w.count("PlayerDown") == 1 and w.count("PlayerUp") == 1, `{w.count("PlayerDown")} {w.count("PlayerUp")}`)
w = fight()
w.controller.cue("PlayerDown", CFrame.new(0, 3, 0))
w.me:SetAttribute("DownUntil", w.clock + 15)
w.advance(0.3)
check("có cue PlayerDown thì attribute không kêu đôi", w.count("PlayerDown") == 1, w.count("PlayerDown"))
w = fight()
w.me:SetAttribute("HpMax", 100)
w.me:SetAttribute("Hp", 100)
w.advance(3)
local healthy = w.count("Heartbeat")
w.me:SetAttribute("Hp", 15)
w.advance(3)
local low = w.count("Heartbeat")
w.me:SetAttribute("DownUntil", w.clock + 10)
w.advance(3)
check("máu thấp: nhịp tim; đủ máu và lúc ngất thì không", healthy == 0 and low >= 3 and w.count("Heartbeat") == low, `{healthy} {low} {w.count("Heartbeat")}`)
w = fight()
w.me:SetAttribute("Skill1ReadyAt", w.clock + 2)
w.advance(1)
local ready0 = w.count("SkillReady")
w.advance(1.3)
check("chiêu hồi xong thì kêu sẵn sàng đúng lúc", ready0 == 0 and w.count("SkillReady") == 1, `{ready0} {w.count("SkillReady")}`)
w = fight()
local speeds = {}
for i = 1, 6 do
	w.remotes.Reward:Fire({ gold = 5, xp = 1 })
	w.advance(0.2)
	table.insert(speeds, w.lastGold.PlaybackSpeed)
end
check("nhặt vảy liên tiếp: cao độ leo thang", speeds[6] > speeds[1] * 1.55 and speeds[4] > speeds[1] * 1.2, `{speeds[1]} {speeds[4]} {speeds[6]}`)
w.advance(3)
w.remotes.Reward:Fire({ gold = 5, xp = 1 })
w.advance(0.2)
check("nghỉ hơn 1,3 giây thì cao độ về bậc đầu", w.lastGold.PlaybackSpeed < speeds[1] * 1.12, w.lastGold.PlaybackSpeed)

print("== Chiến đấu: trần 32 tiếng có ưu tiên ==")
w = fight()
local worst = 0
for i = 1, 120 do
	for _, name in { "HitIceLight", "HitFireLight", "MangWindup", "CuMocHurt", "BossStep", "IceLanceCast", "MobPurify", "PlayerHurt" } do
		w.controller.play(name, Vector3.new(3, 3, 3 + i % 5))
	end
	w.advance(0.01)
	worst = math.max(worst, w.pool.activeCount())
end
check("bão tiếng: không bao giờ quá 24 tiếng cùng lúc", worst <= w.book.MAX_ACTIVE and w.book.MAX_ACTIVE == 24 and worst >= 18, worst)
local before2 = w.count("BossRoar")
w.controller.play("BossRoar", Vector3.new(0, 3, -30))
check("tiếng tối quan trọng (rống) giật chỗ tiếng thường khi đã đầy", w.count("BossRoar") == before2 + 1 and w.pool.activeCount() <= w.book.MAX_ACTIVE, w.pool.activeCount())
for name, entry in w.book.entries do
	if entry.priority > 0 and not entry.loop and entry.group ~= "Music" and w.pool.activeCount() < w.book.MAX_ACTIVE then
		w.controller.play(name, Vector3.new(4, 3, 3))
	end
end
local dropped = w.count("BirdCall")
local full = w.pool.activeCount()
w.controller.play("BirdCall", Vector3.new(0, 3, 3))
check("tiếng nền (ưu tiên 0) bị bỏ khi đã đầy", full == w.book.MAX_ACTIVE and w.count("BirdCall") == dropped, full)

print("== Âm lượng 5 nhóm và tắt tiếng khi rời cửa sổ ==")
w = fight()
w.settings.values = { volMaster = 0.5, volMusic = 0.4, volSfx = 0.5, volDragon = 1, volUi = 0.2, muteUnfocused = true }
w.advance(0.5)
local g = w.pool.groups
check("thanh Tổng nhân với từng nhóm", math.abs(g.Sfx.Volume - 0.25) < 0.001 and math.abs(g.Dragon.Volume - 0.5) < 0.001 and math.abs(g.Ui.Volume - 0.1) < 0.001, `{g.Sfx.Volume} {g.Dragon.Volume} {g.Ui.Volume}`)
w.advance(1)
check("thanh Nhạc nhân với Tổng", math.abs(g.Music.Volume - 0.2) < 0.01, g.Music.Volume)
w.settings.values.volSfx = 0
w.advance(0.3)
check("kéo Tiếng động về 0 là nghe ngay (tiếng rồng và giao diện không bị kéo theo)", g.Sfx.Volume == 0 and g.Dragon.Volume > 0.4, `{g.Sfx.Volume} {g.Dragon.Volume}`)
w.settings.values.volSfx = 1
w.env.game:GetService("UserInputService").WindowFocusReleased:Fire()
w.advance(0.3)
check("rời cửa sổ: tắt hết khi muteUnfocused bật", g.Sfx.Volume == 0 and g.Dragon.Volume == 0 and g.Ui.Volume == 0, g.Sfx.Volume)
w.settings.values.muteUnfocused = false
w.advance(0.3)
check("muteUnfocused tắt thì rời cửa sổ vẫn nghe", g.Sfx.Volume > 0.2 and g.Dragon.Volume > 0.4, g.Sfx.Volume)
check("tiếng rồng thuộc nhóm Dragon, hơi thở cũng vậy, boss thuộc tiếng động", w.book.entries.AdultRoar.group == "Dragon" and w.book.entries.BreathLoopFire.group == "Dragon" and w.book.entries.BossRoar.group == "Sfx" and w.book.entries.UiClick.group == "Ui", "")

print("== Công thức nhiều lớp (tiếng thu thật) ==")
w = build()
local badTake, idSeen = {}, {}
for key, take in w.library do
	if not string.find(take.id, "^%d+$") or idSeen[take.id] or (take.by ~= "ProSoundEffects" and take.by ~= "Roblox") or not (take.seconds > 0)
		or take.from < 0 or take.to > take.seconds or take.to <= take.from or not (take.loud > 0 and take.peak > 0) then
		table.insert(badTake, key)
	end
	idSeen[take.id] = true
end
check("mọi bản thu trong Library: mã số, không trùng, đúng người đăng được phép, đoạn cắt nằm trong file", #badTake == 0, table.concat(badTake, ", "))
local badRecipe, used, dashy = {}, {}, {}
for name, recipe in w.recipes.book do
	if not (w.book.entries[name] or w.book.entries[(string.gsub(name, "%d$", ""))]) or not table.find(w.recipes.GROUPS, recipe.group) then
		table.insert(badRecipe, name .. " (sách hoặc nhóm)")
	end
	-- tối đa 5: đặc tả Mốc 7B đòi 3-5 lớp cho mỗi tiếng quan trọng
	if #recipe.layers < 1 or #recipe.layers > 5 or recipe.layers[1].at ~= 0 then
		table.insert(badRecipe, name .. " (số lớp, lớp đầu phải kêu ngay)")
	end
	for _, layer in recipe.layers do
		for _, source in layer.sources do
			used[string.match(source.id, "%d+")] = true
			if not idSeen[string.match(source.id, "%d+")] or source.to <= source.from or source.speed < 0.3 or source.speed > 2 then
				table.insert(badRecipe, name .. " (nguồn)")
			end
		end
	end
end
check("mọi công thức: có trong SoundBook, có nhóm A/B, lớp đầu kêu ngay, mã thuộc Library", #badRecipe == 0, table.concat(badRecipe, ", "))
-- Hạ cao độ làm tiếng dài ra: gầm kéo cả chục giây là chiếm chỗ và nghe lê thê
local tooLong = {}
for name, recipe in w.recipes.book do
	local entry = w.book.entries[name] or w.book.entries[(string.gsub(name, "%d$", ""))]
	for _, layer in recipe.layers do
		for _, source in layer.sources do
			if not entry.loop and layer.at + (source.to - source.from) / source.speed > 4.5 then
				table.insert(tooLong, name)
			end
		end
	end
end
check("không tiếng ngắn nào kéo quá 4,5 giây sau khi hạ cao độ", #tooLong == 0, table.concat(tooLong, ", "))
local spare = {}
for key, take in w.library do
	if not used[take.id] then
		table.insert(spare, key)
	end
end
check("Library không giữ bản thu thừa", #spare == 0, table.concat(spare, ", "))
for _, group in w.recipes.GROUPS do
	local sample = w.recipes.SAMPLE[group]
	if not sample or not w.recipes.book[sample] or w.recipes.book[sample].group ~= group then
		table.insert(dashy, group)
	end
end
check("mỗi nhóm A/B có tiếng nghe thử thuộc nhóm đó", #dashy == 0, table.concat(dashy, ", "))
-- Lớp đầu kêu ngay trong khung hình gọi, lớp sau kêu đúng độ trễ
w = build()
w.controller.play("AdultRoar", Vector3.new(0, 4, 5))
local atOnce, layers = w.count("AdultRoar"), #w.recipes.of("AdultRoar")
local later0 = w.count("%+AdultRoar")
w.advance(0.3)
check("lớp đầu kêu ngay lúc gọi, các lớp sau vào trong 0,3 giây", atOnce == 1 and later0 == 0 and w.count("%+AdultRoar") == layers - 1, `{atOnce} {later0} {w.count("%+AdultRoar")}`)
w = build(FIGHT_IDS, nil)
w.me:SetAttribute("Area", "SuoiDomDom")
w.advance(1)
local newArea, newRoar = w.active("AreaSuoiDomDom"), w.recipes.of("AdultRoar")
w.controller.abSet("Roar", "B")
local cuRoar = w.lastPlayed
w.controller.abSet("Rừng, nền", "B")
w.advance(4.5)
check("Âm A/B: B lấy tiếng cũ trong gói và nghe thử ngay, nền khu mới tắt", newRoar ~= nil and w.recipes.of("AdultRoar") == nil and string.find(cuRoar.Name, "^AdultRoar%d") ~= nil and cuRoar.SoundId == "rbxassetid://701" and newArea == 1 and w.active("AreaSuoiDomDom") == 0, `{cuRoar.Name} {cuRoar.SoundId} {newArea} {w.active("AreaSuoiDomDom")}`)
w.controller.abSet("Roar", "A")
w.controller.abSet("Wind", "A")
w.controller.abSet("Rừng, nền", "A")
w.advance(5)
check("Âm A/B: về A thì có lại công thức; tiếng lặp nghe thử tự tắt", w.recipes.of("AdultRoar") ~= nil and w.active("AreaSuoiDomDom") == 1 and w.active("FlightWindHi") == 0, `{w.active("AreaSuoiDomDom")} {w.active("FlightWindHi")}`)
-- Mọi tiếng trong SoundBook (trừ nhạc) phải có công thức tiếng thu thật
local bare = {}
for name, entry in w.book.entries do
	if entry.group ~= "Music" and not w.recipes.book[name] and not w.recipes.book[name .. "1"] then
		table.insert(bare, name)
	end
end
check("không tiếng nào còn dùng tiếng tự tổng hợp ở bản mới", #bare == 0, table.concat(bare, ", "))
-- Đòn lặp nhiều: từ 3 biến thể ở lớp chính
local few = {}
for name in w.recipes.book do
	if (string.find(name, "^Hit") and not string.find(name, "^Hatch")) or string.find(name, "Strike$") or string.find(name, "Hurt$") or string.find(name, "Blast$") then
		local most = 1
		for _, layer in w.recipes.book[name].layers do
			most = math.max(most, #layer.sources)
		end
		if most < 3 then
			table.insert(few, name)
		end
	end
end
check("mỗi đòn có từ 3 biến thể", #few == 0, table.concat(few, ", "))
-- Hai lớp cùng gắt ở dải cao chồng nhau là nghe đanh: mỗi tiếng tối đa một lớp kêu to mà không hạ dải cao. Phổ đo ở do_tieng.tsv
local treble = {}
for line in string.gmatch(fs.readFile("art/audio/do_tieng.tsv"), "[^\n]+") do
	local part = string.split(line, "|")
	if #part == 14 then
		treble["rbxassetid://" .. part[2]] = (tonumber(part[11]) or 0) + (tonumber(part[12]) or 0)
	end
end
local harsh = {}
for name, recipe in w.recipes.book do
	local sharp = 0
	for _, layer in recipe.layers do
		local source = layer.sources[1]
		if treble[source.id] > 45 and source.volume * w.library_loud(source.id) > 0.1 and source.speed > 0.7 and not (source.eq and source.eq[3] <= -4) then
			sharp += 1
		end
	end
	if sharp > 1 then
		table.insert(harsh, name)
	end
end
check("không tiếng nào có hai lớp gắt chồng nhau", #harsh == 0, table.concat(harsh, ", "))
-- Tiếng nền và gió ở nhóm riêng, có nén theo tiếng động và tiếng rồng
local backs = 0
for _, kid in w.pool.groups.Ambient.kids do
	backs += if kid.Name == "DBB_NenLui" and (kid.SideChain == w.pool.groups.Sfx or kid.SideChain == w.pool.groups.Dragon) then 1 else 0
end
check("tiếng nền tự lùi khi có đòn và tiếng gầm", backs == 2 and w.book.entries.SeaLoop.group == "Ambient" and w.book.entries.FlightWindHi.group == "Ambient", backs)
-- Tiếng bị cắt giữa file phải nhỏ dần, không tắt phụt
w = build()
w.controller.play("AdultBreathe", Vector3.new(0, 4, 5))
local breathe = sound(w, "AdultBreathe")
local top, quiet = breathe.Volume, math.huge
frames(w, 5, function()
	if breathe.TimePosition < breathe.PlaybackRegion.Min + (breathe.PlaybackRegion.Max - breathe.PlaybackRegion.Min) / breathe.PlaybackSpeed - 0.05 then
		quiet = math.min(quiet, breathe.Volume)
	end
end)
check("cuối đoạn cắt thì nhỏ dần", quiet < top * 0.2, `{quiet} / {top}`)
-- Nạp trước xong phải giữ Sound: hủy thì Roblox dỡ file, tiếng trúng đòn ra trễ 0,3 giây
local function kept(name: string): boolean -- mọi bản thu của tiếng này đang được giữ, mỗi file đúng một Sound
	for _, layer in w.recipes.book[name].layers do
		for _, source in layer.sources do
			local count = 0
			for _, item in w.sounds do
				count += if item.Name == "DBB_Giu" and item.SoundId == source.id then 1 else 0
			end
			if count ~= 1 then
				return false
			end
		end
	end
	return true
end
w = build()
w.me:SetAttribute("Element", nil)
w.me:SetAttribute("Area", nil)
w.advance(0.3)
check("chưa có rồng: chỉ nạp trứng và giao diện", kept("EggBurst") and kept("UiClick") and not kept("HitFireLight") and not kept("BossSlam"), "")
w.me:SetAttribute("Element", "Fire")
w.advance(0.3)
check("có rồng Lửa: nạp đòn, chiêu, gầm hệ Lửa, không nạp hệ khác", kept("HitFireHeavy") and kept("FireBallBlast") and kept("AdultRoar") and kept("FlightSwoosh") and not kept("HitIceHeavy") and not kept("StormStepBlast"), "")
check("chưa vào khu thì chưa nạp quái, boss, Hợp Hơi", not kept("MangStrike") and not kept("BossSlam") and not kept("FusionPair_CrystalRain"), "")
w.me:SetAttribute("Area", "SanMocTinh")
w.me:SetAttribute("CompanionSpecies", "x")
w.advance(0.3)
check("vào sân Mộc Tinh, có rồng phụ: nạp quái, boss, Hợp Hơi", kept("MangStrike") and kept("BossSlam") and kept("FusionPair_CrystalRain") and kept("HitFireHeavy"), "")
-- Không còn lướt
local ghost = {}
for name in w.book.entries do
	if string.find(name, "Dash") then
		table.insert(ghost, name)
	end
end
for name in w.fight do
	if string.find(name, "Dash") then
		table.insert(ghost, name)
	end
end
for _, file in { "AudioController", "SoundBook", "AudioPackFast" } do
	if string.find(fs.readFile("src/client/Audio/" .. file .. ".luau"), "Dash") then
		table.insert(ghost, file)
	end
end
check("không còn tiếng và mã của lướt", #ghost == 0, table.concat(ghost, ", "))
-- Lên cấp, tiến hóa: cue và Remote cùng việc chỉ kêu một lần
w = fight()
w.controller.cue("LevelUp", CFrame.new(0, 3, 0))
w.advance(0.1)
w.remotes.LevelUp:Fire({ userId = 7, level = 5, points = 3 })
w.advance(0.2)
check("cue LevelUp rồi Remote LevelUp: một khúc hiệu", w.count("LevelUp") == 1, w.count("LevelUp"))
w = fight()
w.controller.cue("EvolveStart", CFrame.new(0, 3, 0))
w.remotes.Evolved:Fire({ userId = 7, stage = "Youth" })
w.advance(1.8)
w.controller.cue("EvolveReveal", CFrame.new(0, 3, 0))
w.advance(2)
check("tiến hóa theo cue: dâng một lần, bùng một lần, rồi rồng cất tiếng", w.count("EvolveStart") == 1 and w.count("EvolveReveal") == 1 and w.count("YouthCall") == 1, `{w.count("EvolveStart")} {w.count("EvolveReveal")} {w.count("YouthCall")}`)
w = fight()
w.ride = { flying = true, velocity = Vector3.new(40, 0, 0), yawRate = 2 }
w.me:SetAttribute("Mounted", true)
w.advance(3)
local turns = w.count("FlightSwoosh")
w.ride.yawRate = 0
w.advance(3)
check("bay nhanh mà ngoặt gấp: có tiếng vút, bay thẳng thì không", turns >= 2 and turns <= 3 and w.count("FlightSwoosh") == turns, `{turns} {w.count("FlightSwoosh")}`)

print("== Nhạc chiến đấu: Rừng tre, Mộc Tinh ==")
local MUSIC_IDS = { MusicBambooNen = "111", MusicBambooGiaiDieu = "112", MusicBambooTrong = "113", MusicBoss1 = "121", MusicBoss2 = "122", MusicPlazaNen = "101", MusicPlazaGiaiDieu = "102", MusicPlazaTrong = "103", MusicBayNen = "201", MusicBayGiaiDieu = "202", MusicBayTrong = "203", FightPack = "801" }
w = build(MUSIC_IDS, nil)
w.addMob("m1", "MangTinh", 8, 8)
w.addMob("boss", "MocTinh", 0, -60, { Hp = 22600, HpMax = 22600 })
w.me:SetAttribute("Element", "Fire")
w.me:SetAttribute("Area", "BiaRung")
w.advance(5)
check("vào rừng tre: nhạc rừng tre, chưa có trống chiến đấu", (w.music.state()) == "Bamboo" and w.active("MusicBambooNen") == 1 and w.music.levelOf("Bamboo", "Trong") < 0.02, `{w.music.state()} {w.music.levelOf("Bamboo", "Trong")}`)
w.remotes.Hits:Fire({ { id = "m1", amount = 3, kind = "Breath", strong = false } })
w.advance(4)
local drums = w.music.levelOf("Bamboo", "Trong")
check("bắt đầu đánh: bộ gõ chiến đấu vào (êm, đúng phách)", drums > 0.7 and w.active("MusicBambooTrong") == 1, drums)
check("các lớp rừng tre vẫn đồng bộ khi bộ gõ vào", math.abs(sound(w, "MusicBambooTrong").TimePosition - sound(w, "MusicBambooNen").TimePosition) < 0.03, "")
for _ = 1, 4 do
	w.remotes.Hits:Fire({ { id = "m1", amount = 3, kind = "Breath", strong = false } })
	w.advance(1)
end
check("đánh liên tục: bộ gõ ở lại", w.music.levelOf("Bamboo", "Trong") > 0.7, w.music.levelOf("Bamboo", "Trong"))
w.advance(12)
check("ngừng đánh: bộ gõ ra êm, về nhạc rừng", w.music.levelOf("Bamboo", "Trong") < 0.03 and w.active("MusicBambooTrong") == 0, w.music.levelOf("Bamboo", "Trong"))
w.me:SetAttribute("Area", "SanMocTinh")
w.advance(5)
check("vào sân Mộc Tinh: nhạc giai đoạn 1", (w.music.state()) == "Boss1" and w.active("MusicBoss1") == 1 and w.active("MusicBambooNen") == 0, (w.music.state()))
local boss = w.env.game:GetService("ReplicatedStorage"):FindFirstChild("DBBMobs"):FindFirstChild("boss")
boss:SetAttribute("Hp", 9000)
w.advance(6)
check("boss còn dưới nửa máu: nhạc giai đoạn 2, nhạc cũ tắt", (w.music.state()) == "Boss2" and w.active("MusicBoss2") == 1 and w.active("MusicBoss1") == 0, (w.music.state()))
boss:SetAttribute("Hp", 22600)
w.advance(6)
check("boss hồi đầy: về giai đoạn 1", (w.music.state()) == "Boss1", (w.music.state()))
check("nhạc boss lặp", sound(w, "MusicBoss1").Looped == true, "")
w.me:SetAttribute("Area", nil)
w.advance(6)
check("ra khỏi vùng chiến đấu: về nhạc quảng trường", (w.music.state()) == "Plaza" and w.active("MusicBoss") == 0, (w.music.state()))
w = build({ MusicBayNen = "201", MusicBayGiaiDieu = "202", MusicBayTrong = "203", FightPack = "801" }, nil)
w.me:SetAttribute("Area", "RungSau")
w.advance(5)
check("chưa tải nhạc rừng tre: dùng tạm nhạc Vịnh, không im lặng", (w.music.state()) == "Bay" and w.active("MusicBayNen") == 1, (w.music.state()))
w.me:SetAttribute("Area", "SanMocTinh")
w.advance(5)
check("chưa tải nhạc Mộc Tinh: cũng không im lặng", w.active("MusicBayNen") == 1, w.active("MusicBayNen"))

print(`{passed} đạt, {failed} lỗi`)
if failed > 0 then
	error("Có bài kiểm tra không đạt")
end
