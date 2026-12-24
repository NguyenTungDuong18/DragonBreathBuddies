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
for _, sound in w.sounds do
	made += if sound.Name == "BreathLoopIce" then 1 else 0
end
check("gọi dồn dập không tạo quá số tiếng cho phép", made <= w.book.entries.BreathLoopIce.voices, made)
w.crystal:SetAttribute("Health", 27)
w.crystal:SetAttribute("Health", 15)
w.crystal:SetAttribute("Alive", false)
check("ngọc: trúng, nứt, vỡ", w.count("CrystalHit") == 1 and w.count("CrystalCrack") == 1 and w.count("CrystalBreak") == 1, "thiếu")
w.remotes.Hatched:Fire({ userId = 7, rarity = "Mythic", position = Vector3.new(0, 0, 10) })
w.advance(5)
check("trứng nở: ba vết nứt, vỡ vỏ, khúc hiệu, rồng con kêu", w.count("EggCrack") == 3 and w.count("EggBurst") == 1 and w.count("StingHatchMythic") == 1 and w.count("BabyChirp") >= 1, w.count("EggCrack"))
w.remotes.Evolved:Fire({ userId = 7, stage = "Adult" })
w.advance(1)
local _, _, _, duck = w.music.state()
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

print("== Đã dán mã ==")
w = build({ MusicBay = "111", MusicFlight = "rbxassetid://222", MusicPlaza = "333", MusicCave = "444", Pack = "555", UiClick = "666" }, { CrystalBreak = { 10, 12 }, BreathLoopFire = { 20, 22 }, UiClick = { 1, 2 } })
w.advance(4)
check("quảng trường: chỉ nhạc quảng trường", w.active("MusicPlaza") == 1 and w.active("MusicBay") == 0 and w.count("NhacTam") == 0, w.active("MusicBay"))
w.controller.play("CrystalBreak")
local pack = w.sounds[#w.sounds]
check("tiếng trong gói phát đúng khúc", pack.SoundId == "rbxassetid://555" and pack.TimePosition == 10 and pack.PlaybackRegion.Max == 12, pack.SoundId)
w.controller.ui("Click")
check("mã riêng được ưu tiên hơn gói", w.sounds[#w.sounds].SoundId == "rbxassetid://666", w.sounds[#w.sounds].SoundId)
w.root.Position = Vector3.new(200, 60, 50)
w.advance(4)
check("ra vịnh: đổi nhạc", w.active("MusicBay") == 1 and w.active("MusicPlaza") == 0, w.active("MusicPlaza"))
w.ride = { flying = true, velocity = Vector3.new(45, 0, 0), yawRate = 0 }
w.advance(4)
local name = w.music.state()
check("bay nhanh: lớp Cưỡi mây", name == "MusicFlight" and w.active("MusicFlight") == 1 and w.active("MusicBay") == 0, name)
check("tiếng gió khi bay", w.active("FlightWind") == 1, w.active("FlightWind"))
local a, b
for _, sound in w.sounds do
	if sound.Name == "MusicBay" then
		a = sound.TimePosition
	elseif sound.Name == "MusicFlight" then
		b = sound.TimePosition
	end
end
check("hai lớp nhạc khớp nhịp", math.abs(a - b) < 0.05, a - b)
w.ride = nil
w.advance(6)
check("dừng bay: về nhạc vịnh, hết gió", (w.music.state()) == "MusicBay" and w.active("FlightWind") == 0, w.active("FlightWind"))
local flight = WorldLayout.Cave.flight[5]
w.root.Position = Vector3.new(flight.x, flight.y, flight.z)
w.camera.CFrame = CFrame.new(flight.x, flight.y, flight.z)
w.advance(12)
check("trong động: nhạc động, có giọt nước, sóng tắt", w.active("MusicCave") == 1 and w.count("CaveDrip") >= 1 and w.active("SeaLoop") == 0, w.active("MusicCave"))
w.controller.setMusic(false)
w.advance(4)
check("tắt nhạc", w.active("Music") == 0, w.active("Music"))
print(`{passed} đạt, {failed} lỗi`)
if failed > 0 then
	error("Có bài kiểm tra không đạt")
end
