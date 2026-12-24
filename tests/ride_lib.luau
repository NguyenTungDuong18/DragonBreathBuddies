-- Thư viện nạp module Rider và animator thật ngoài Roblox, dùng cho tests/ride.luau và art/ride/dump.luau
local fs = require("@lune/fs")
local roblox = require("@lune/roblox")
local luau = require("@lune/luau")
local process = require("@lune/process")
local R = process.cwd .. "src/"
local lib = {}
local seed = 7
local function roll() seed = (seed * 16807) % 2147483647 return seed / 2147483647 end
local rand = { new = function() return {
	NextNumber = function(_, a, b) a = a or 0 b = b or 1 return a + (b - a) * roll() end,
	NextInteger = function(_, a, b) return a + math.floor(roll() * (b - a + 1)) end,
} end }
local mock = { GetService = function() return { WaitForChild = function() return { WaitForChild = function() return 1 end } end } end }
local cache = {}
local function load(path, env)
	return luau.load(luau.compile(fs.readFile(R .. path), { optimizationLevel = 2, debugLevel = 1 }), { environment = env, injectGlobals = true, debugName = path })()
end
local folder = {}
local function item(name) return { rider = name } end
local proxy = { Parent = setmetatable({}, { __index = function(_, name) return item(name) end }) }
function lib.rider(name)
	if not cache[name] then
		cache[name] = load("client/Rider/" .. name .. ".luau", {
			script = proxy, require = function(x) return lib.rider(x.rider) end,
			CFrame = roblox.CFrame, Vector3 = roblox.Vector3, Random = rand, game = mock, warn = warn, print = print, Instance = roblox.Instance,
		})
	end
	return cache[name]
end
function lib.exists(path) return fs.isFile(R .. path) end
-- Rồng thật chạy bằng số, không có mesh. kind = "Youth" | "Adult"
function lib.dragon(kind, element)
	local real = kind == "Adult" and lib.exists("client/AdultAnimator.luau") and lib.exists("shared/MeshData/DragonAdult" .. element .. ".luau")
	local name = if real then "Adult" else "Youth"
	local env = { game = mock, CFrame = roblox.CFrame, Vector3 = roblox.Vector3, Random = rand, Instance = roblox.Instance, warn = warn, print = print }
	env.script = { Parent = setmetatable({}, { __index = function(_, n) return { file = "client/" .. n .. ".luau" } end, }) }
	env.script.Parent.WaitForChild = function(_, n) return { file = "client/" .. n .. ".luau" } end
	env.require = function(x) return if type(x) == "table" and x.file then load(x.file, env) else {} end
	local mod = load("client/" .. name .. "Animator.luau", env)
	local data = luau.load(luau.compile(fs.readFile(R .. "shared/MeshData/Dragon" .. name .. element .. ".luau")), { debugName = "d" })()
	local dragon = mod._test.newState(element, data.bones)
	local inner = dragon
	if kind == "Adult" and not real then
		dragon = lib.rider("ScaledDragon").wrap(dragon, 1.9)
	end
	return {
		dragon = dragon, inner = inner, real = real, name = name,
		advance = function(dt) mod._test.advance(inner, dt) end,
	}
end
function lib.flight()
	local config = { FlySpeed = 45, ClimbSpeed = 24, DescendSpeed = 24, TakeOffSpeed = 26, GroundSpeed = 28, LandHeight = 2.2, LandSpeed = 20 }
	return load("client/FlightModel.luau", { game = { GetService = function() return { DBB = { Config = 1 } } end }, require = function() return { Ride = config, World = { Ceiling = 250, SeaLevel = -4 } } end, CFrame = roblox.CFrame, Vector3 = roblox.Vector3 })
end
function lib.body(onConnect)
	local signal = { Connect = function(_, f) onConnect(f) end }
	return load("client/Rider/RiderBody.luau", { script = proxy, require = function(x) return lib.rider(x.rider) end, CFrame = roblox.CFrame, Vector3 = roblox.Vector3, warn = warn,
		game = { GetService = function(_, n) return if n == "RunService" then { PreSimulation = signal } else {} end } })
end
lib.CFrame, lib.Vector3 = roblox.CFrame, roblox.Vector3
return lib
