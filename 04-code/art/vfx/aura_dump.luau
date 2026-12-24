-- lune run art/vfx/aura_dump.luau <việc.json> <ra.json>: chạy MODULE THẬT trong Roblox giả, ghi lại từng MeshPart (Size, CFrame, màu, Transform của xương).
-- việc: { kind = "aura", element, rarity, quality, reduced, seconds, fps, warm, script = "show"|"idle"|"run"|"fly"|..., cam = {x,y,z} (so với rồng), rest }
--       { kind = "moment", call = "Mount"|"Crack"|"Burst"|"Pillar"|"Ascend", args..., seconds, fps, cam }
local fs = require("@lune/fs")
local serde = require("@lune/serde")
local process = require("@lune/process")
local fake = require("./fakeblox")
local Fake = require("./fakedragon")
local Real = require("./realdragon")
local CFrame, Vector3 = fake.roblox.CFrame, fake.roblox.Vector3
local jobs = serde.decode("json", fs.readFile(process.args[1]))
local H = 1 / 60
local function r(v) return math.round(v * 1e4) / 1e4 end
local function cfOut(cf)
	local list = { cf:GetComponents() }
	for i, v in list do list[i] = r(v) end
	return list
end
local function snapshot()
	local list = {}
	for _, part in fake.visible() do
		local bones = {}
		local root = part:FindFirstChild("root")
		if root then
			for i = 1, #root._children do
				for _, v in cfOut(root:FindFirstChild("b" .. i).Transform) do table.insert(bones, v) end
			end
		end
		table.insert(list, { part.Name, { r(part.Size.X), r(part.Size.Y), r(part.Size.Z) }, cfOut(part.CFrame), r(part.Transparency or 0), { r(part.Color.R), r(part.Color.G), r(part.Color.B) }, bones })
	end
	local dust = {}
	local folder = fake.folder()
	for _, item in if folder then folder:GetDescendants() else {} do
		if item.ClassName == "ParticleEmitter" then
			local p = item._parent
			local c = item.Color.Keypoints
			local mid = c[math.ceil(#c / 2)].Value
			table.insert(dust, { cf = cfOut(p.CFrame or CFrame.new()), size = { p.Size.X, p.Size.Y, p.Size.Z }, rate = if item.Enabled then item.Rate else 0, emitted = rawget(item, "emitted") or 0, life = item.Lifetime.Max, speed = item.Speed.Max, rise = item.Acceleration.Y, color = { mid.R, mid.G, mid.B }, big = item.Size.Keypoints[math.min(2, #item.Size.Keypoints)].Value, id = tostring(p) })
			rawset(item, "emitted", 0)
		end
	end
	return list, dust
end
-- kịch bản chuyển động: trả về tốc độ, có bay, có phun hơi
local function plan(script, t)
	if script == "idle" then return 0, false, false end
	if script == "run" then return 24, false, false end
	if script == "fly" then return 34, true, false end
	if script == "fast" then return 58, true, false end
	if script == "breath" then return 0, false, true end
	-- "show" 8 giây: đứng -> phun hơi -> chạy lấy đà -> bay nhanh
	if t < 2.0 then return 0, false, false elseif t < 3.3 then return 0, false, true elseif t < 4.6 then return 20, false, false else return if t < 5.6 then 34 else 56, true, false end
end
local out = {}
for _, job in jobs do
	local frames = {}
	local warm = job.warm or 0
	local every = math.floor(60 / job.fps + .5)
	local total = math.floor((job.seconds + warm) * 60 + .5)
	if job.kind == "aura" or job.kind == "trail" then
		local module = fake.load(if job.kind == "trail" then "FlightTrail" else "Aura")
		local dragon = (job.real and Real.new(job.element)) or Fake.new(job.rest)
		local position, yaw = Vector3.new(0, 0, 0), 0
		local cf = CFrame.new()
		dragon:step(H, 0, false, false, cf)
		local aura = module.attach(dragon, job.element, { quality = job.quality or "High", reduced = job.reduced == true, rarity = job.rarity, mine = job.mine ~= false })
		local fly = 0
		for i = 1, total do
			local t = i * H - warm
			local speed, flying, breathing = plan(job.script, math.max(0, t))
			fly += ((if flying then 1 else 0) - fly) * (1 - math.exp(-2.2 * H))
			yaw += H * (if flying then 0.55 * math.sin(1.4 * t) else 0)
			position += CFrame.Angles(0, yaw, 0).LookVector * dragon.speed * H
			cf = CFrame.new(position.X, 9 * fly, position.Z) * CFrame.Angles(0, yaw, 0)
			dragon:step(H, speed, flying, breathing, cf)
			local cam = (CFrame.new(cf.Position) * CFrame.Angles(0, yaw * (job.chase or 1), 0)):PointToWorldSpace(Vector3.new(table.unpack(job.cam or { -34, 9, -20 })))
			fake.camera.CFrame = CFrame.lookAt(cam, cf.Position + Vector3.new(0, 7, 0))
			if job.pulse and math.abs(t - job.pulse) < H / 2 then aura:Pulse() end
			fake.frame(H)
			aura:Update(H, { speed = dragon.speed, flying = flying, breathing = breathing, distance = job.distance or (cam - cf.Position).Magnitude })
			if t > 0 and (i % every == 0 or total == 1) then
				local parts, dust = snapshot()
				local spine = {}
				for k = 0, 40 do for _, v in cfOut(dragon:GetSpine(k / 40)) do table.insert(spine, v) end end
				table.insert(frames, { t = t, parts = parts, dust = dust, spine = spine, root = cfOut(cf), cam = cfOut(fake.camera.CFrame), speed = dragon.speed, skin = if dragon.skin then dragon:skin() else nil })
			end
		end
		aura:Destroy()
	else
		local module = fake.load(({ Mount = "MountFx", Crack = "HatchFx", Burst = "HatchFx", Pillar = "HatchFx", Ascend = "Ascend" })[job.call])
		local at = CFrame.new(table.unpack(job.at or { 0, 0, 0 }))
		local cam = Vector3.new(table.unpack(job.cam or { 0, 9, 36 }))
		fake.camera.CFrame = CFrame.lookAt(cam, Vector3.new(table.unpack(job.look or { 0, 5, 0 })))
		local opts = { quality = job.quality or "High", reduced = job.reduced == true }
		-- dựng sẵn mesh như game làm lúc vào
		if module.preload then module.preload(job.element, opts.quality) end
		for _ = 1, 60 do fake.frame(H) end
		local function start()
			if job.call == "Mount" then module.play(job.what, at, job.element, opts)
			elseif job.call == "Crack" then module.crack(at, job.element, job.rarity, job.step, opts)
			elseif job.call == "Burst" then module.burst(at, job.element, job.rarity, opts)
			elseif job.call == "Pillar" then module.pillar(at.Position, job.rarity, opts)
			else
				local t0 = fake.clock
				local result
				result = module.play(function()
					return at * CFrame.new(0, if module.lift then module.lift(fake.clock - t0) else 0, 0)
				end, job.element, opts)
			end
		end
		local beast = if job.rest then ((job.real and Real.new(job.element)) or Fake.new(job.rest)) else nil
		start()
		for i = 1, math.floor(job.seconds * 60 + .5) do
			fake.frame(H)
			if i % every == 0 then
				local parts, dust = snapshot()
				local row = { t = i * H, parts = parts, dust = dust, cam = cfOut(fake.camera.CFrame) }
				if beast then
					local cf = at * CFrame.new(0, if module.lift then module.lift(i * H) else 0, 0)
					beast:step(H * every, 0, false, false, cf)
					row.spine, row.root = {}, cfOut(cf)
					row.skin = if beast.skin then beast:skin() else nil
					for k = 0, 40 do for _, v in cfOut(beast:GetSpine(k / 40)) do table.insert(row.spine, v) end end
				end
				table.insert(frames, row)
			end
		end
		for _ = 1, 400 do fake.frame(H) end -- chạy cho hết rồi mới sang việc sau
	end
	table.insert(out, frames)
end
if #fake.warnings > 0 then
	print("CẢNH BÁO: " .. table.concat(fake.warnings, "\n"))
end
fs.writeFile(process.args[2], serde.encode("json", out))
