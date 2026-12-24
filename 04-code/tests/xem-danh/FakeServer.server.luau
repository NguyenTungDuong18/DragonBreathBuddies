--!nocheck
-- Server giả để xem và đo combat phía client trong Studio (không dùng cho game thật).
-- Đủ giao diện theo hợp đồng mục 4, 5: quái là Configuration trong DBBMobs, MobMove, Hits, SkillFired, MobAct, PlayerHit, PlayerDown.
-- Dựng: tools/rojo build tests/xem-danh/xem.project.json -o xem-danh.rbxlx
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local DBB = ReplicatedStorage:WaitForChild("DBB")
local Remotes = require(DBB.Remotes)
local MobCodec = require(DBB.MobCodec)
local Skills = require(DBB.Balance.Skills).skills

local mobsFolder = Instance.new("Folder")
mobsFolder.Name = "DBBMobs"
mobsFolder.Parent = ReplicatedStorage

local KINDS = { "MangTinh", "CuMoc", "TreGay", "MangTinh", "CuMoc" }
local HP = { MangTinh = 60, CuMoc = 140, TreGay = 220 }
local mobs = {}
local nextN = 0
local player: Player? = nil
local breathing = nil
local lastTick = 0
local pendingHits = {}

local function now()
	return Workspace:GetServerTimeNow()
end
local function R(name)
	return Remotes.get(name)
end
local function U(name)
	return Remotes.unreliable(name)
end

local function spawnMob(kind, x, z)
	nextN += 1
	local config = Instance.new("Configuration")
	config.Name = "m" .. nextN
	local hp = HP[kind] or 100
	config:SetAttribute("Kind", kind)
	config:SetAttribute("Level", 3)
	config:SetAttribute("Hp", hp)
	config:SetAttribute("HpMax", hp)
	config:SetAttribute("State", "Idle")
	config:SetAttribute("Element", ({ "Wind", "Fire", "Ice", "Storm" })[nextN % 4 + 1])
	config:SetAttribute("X", x)
	config:SetAttribute("Y", 0)
	config:SetAttribute("Z", z)
	config:SetAttribute("Yaw", 0)
	config.Parent = mobsFolder
	local mob = { n = nextN, config = config, x = x, z = z, yaw = 0, hp = hp, hpMax = hp, home = Vector3.new(x, 0, z), phase = math.random() * 6, attackAt = 0, dead = false }
	mobs[config.Name] = mob
	return mob
end

local function killMob(mob, byUserId)
	mob.dead = true
	mob.config:SetAttribute("State", "Purify")
	R("MobDown"):FireAllClients({ id = mob.config.Name, kind = mob.config:GetAttribute("Kind"), position = Vector3.new(mob.x, 0, mob.z), by = { byUserId } })
	if player then
		R("Reward"):FireClient(player, { gold = 5, xp = 12, position = Vector3.new(mob.x, 2, mob.z), source = "Mob" })
	end
	task.delay(1.2, function()
		mobs[mob.config.Name] = nil
		mob.config:Destroy()
		task.delay(5, function()
			spawnMob(mob.config:GetAttribute("Kind"), mob.home.X, mob.home.Z)
		end)
	end)
end

local function damage(mob, amount, kind, strong)
	if mob.dead then
		return
	end
	mob.hp = math.max(0, mob.hp - amount)
	mob.config:SetAttribute("Hp", mob.hp)
	table.insert(pendingHits, { id = mob.config.Name, amount = amount, kind = kind, strong = strong })
	if mob.hp <= 0 and player then
		killMob(mob, player.UserId)
	end
end

local function mouthOf()
	local root = player and player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	return root and (root.Position + Vector3.new(0, 3, 0)) or Vector3.zero
end

-- Người chơi vào: rồng Thiếu niên hệ Lửa cấp 22 có rồng phụ Gió, để thử hết mọi nút
Players.PlayerAdded:Connect(function(p)
	player = p
	local stats = Instance.new("Folder")
	stats.Name = "leaderstats"
	for _, name in { "Vảy Vàng", "Tim Rồng" } do
		local value = Instance.new("IntValue")
		value.Name = name
		value.Parent = stats
	end
	stats.Parent = p
	p:SetAttribute("Element", "Fire")
	p:SetAttribute("Stage", "Youth")
	p:SetAttribute("Level", 22)
	p:SetAttribute("Species", "FireCommon")
	p:SetAttribute("Rarity", "Common")
	p:SetAttribute("CompanionSpecies", "WindCommon")
	p:SetAttribute("Hp", 3000)
	p:SetAttribute("HpMax", 3000)
	p:SetAttribute("Mana", 100)
	p:SetAttribute("ManaMax", 100)
	for _, a in { "Skill1ReadyAt", "Skill2ReadyAt", "FusionReadyAt", "DashReadyAt" } do
		p:SetAttribute(a, 0)
	end
end)

for i = 1, 12 do
	local angle = i / 12 * math.pi * 2
	spawnMob(KINDS[i % #KINDS + 1], math.cos(angle) * (30 + i * 2), -40 + math.sin(angle) * (22 + i))
end

R("BreathStart").OnServerEvent:Connect(function(p, aim)
	breathing = aim
	R("BreathBegan"):FireAllClients({ key = "p" .. p.UserId, element = p:GetAttribute("Element"), aim = aim, at = now() })
end)
U("BreathAim").OnServerEvent:Connect(function(_, aim)
	if breathing then
		breathing = aim
	end
end)
R("BreathStop").OnServerEvent:Connect(function(p)
	breathing = nil
	R("BreathEnded"):FireAllClients({ key = "p" .. p.UserId })
end)

local COOLDOWN = { Skill1ReadyAt = 6, Skill2ReadyAt = 14 }
R("SkillCast").OnServerEvent:Connect(function(p, slot, aim, targetId)
	local attr = if slot == 1 then "Skill1ReadyAt" else "Skill2ReadyAt"
	local mana = p:GetAttribute("Mana")
	local skill, data
	for id, row in Skills do
		if row.element == p:GetAttribute("Element") and row.slot == slot then
			skill, data = id, row
		end
	end
	if (p:GetAttribute(attr) or 0) > now() then
		R("SkillDenied"):FireClient(p, { slot = slot, reason = "Cooldown" })
		return
	elseif mana < data.mana then
		R("SkillDenied"):FireClient(p, { slot = slot, reason = "Mana" })
		return
	end
	p:SetAttribute("Mana", mana - data.mana)
	p:SetAttribute(attr, now() + COOLDOWN[attr])
	local targets = {}
	local from = mouthOf()
	local center = if data.kind == "Burst" then from else aim
	local travel = (data.windup or 0.12) + (data.delay or 0) + (if data.speed then (aim - from).Magnitude / data.speed else 0)
	for id, mob in mobs do
		if not mob.dead and (Vector3.new(mob.x, 0, mob.z) - Vector3.new(center.X, 0, center.Z)).Magnitude < (data.radius or 8) + 3 then
			table.insert(targets, id)
		end
	end
	R("SkillFired"):FireAllClients({ key = "p" .. p.UserId, skill = skill, origin = mouthOf(), aim = aim, targets = targets, at = now(), seed = math.random(1, 99999) })
	task.delay(travel, function()
		for _, id in targets do
			local mob = mobs[id]
			if mob then
				damage(mob, 30 + math.random(0, 20), "Skill", true)
			end
		end
	end)
end)
R("Dash").OnServerEvent:Connect(function(p)
	p:SetAttribute("DashReadyAt", now() + 3)
end)
R("FusionCast").OnServerEvent:Connect(function(p, aim)
	p:SetAttribute("FusionReadyAt", now() + 45)
	R("FusionStarted"):FireAllClients({ userId = p.UserId, pair = "FireTornado", main = "Fire", companion = "Wind", origin = mouthOf(), aim = aim, at = now(), duet = false })
end)

-- Vòng lặp server: mana, quái đi lại, hơi thở gây sát thương, quái ra đòn
local clock, moveTimer, hitTimer, mobTimer = 0, 0, 0, 3
RunService.Heartbeat:Connect(function(dt)
	clock += dt
	moveTimer += dt
	hitTimer += dt
	mobTimer -= dt
	local p = player
	if not p or not p.Character then
		return
	end
	local root = p.Character:FindFirstChild("HumanoidRootPart")
	if p:GetAttribute("Mana") < 100 then
		p:SetAttribute("Mana", math.min(100, p:GetAttribute("Mana") + 5 * dt))
	end
	if moveTimer >= 0.1 then
		local list = {}
		for _, mob in mobs do
			if not mob.dead then
				mob.phase += moveTimer * 0.7
				mob.x = mob.home.X + math.cos(mob.phase) * 6
				mob.z = mob.home.Z + math.sin(mob.phase) * 6
				mob.yaw = -mob.phase - math.pi / 2
				table.insert(list, { n = mob.n, x = mob.x, y = 0, z = mob.z, yaw = mob.yaw % (math.pi * 2) })
			end
		end
		moveTimer = 0
		U("MobMove"):FireAllClients(MobCodec.encode(list))
	end
	if hitTimer >= 0.1 then
		hitTimer = 0
		if breathing and root then
			if clock - lastTick >= 0.2 then
				lastTick = clock
				local mouth = mouthOf()
				local dir = (breathing - mouth).Unit
				local flat = Vector3.new(dir.X, 0, dir.Z).Unit
				local count = 0
				for _, mob in mobs do
					local to = Vector3.new(mob.x - mouth.X, 0, mob.z - mouth.Z)
					if not mob.dead and count < 3 and to.Magnitude < 28 and to.Unit:Dot(flat) > 0.93 then
						count += 1
						damage(mob, 10, "Breath", false)
					end
				end
			end
		end
		if #pendingHits > 0 then
			U("Hits"):FireClient(p, pendingHits)
			pendingHits = {}
		end
	end
	-- Một con chọn đứng ra đánh mỗi 3 giây
	if mobTimer <= 0 and root and (p:GetAttribute("DownUntil") or 0) < now() then
		mobTimer = 3
		local best, bestD = nil, 1e9
		for _, mob in mobs do
			local d = (Vector3.new(mob.x, 0, mob.z) - root.Position * Vector3.new(1, 0, 1)).Magnitude
			if not mob.dead and d < bestD then
				best, bestD = mob, d
			end
		end
		if best and bestD < 60 then
			local at = now()
			local origin = Vector3.new(best.x, 0, best.z)
			local target = root.Position * Vector3.new(1, 0, 1)
			R("MobAct"):FireAllClients({ id = best.config.Name, act = "Slam", at = at, hitAt = at + 0.9, shape = "Circle", origin = target, yaw = best.yaw, range = 0, radius = 9, angle = 0 })
			best.config:SetAttribute("State", "Windup")
			task.delay(0.9, function()
				best.config:SetAttribute("State", "Idle")
				if root.Parent and (root.Position * Vector3.new(1, 0, 1) - target).Magnitude < 9 + 2 then
					local hp = math.max(0, p:GetAttribute("Hp") - 40)
					p:SetAttribute("Hp", hp)
					R("PlayerHit"):FireClient(p, { amount = 120, from = origin, kind = "Slam", hp = hp })
					if hp <= 0 then
						p:SetAttribute("DownUntil", now() + 8)
						R("PlayerDown"):FireAllClients({ userId = p.UserId, by = best.config.Name, untilAt = now() + 8 })
						task.delay(8, function()
							p:SetAttribute("DownUntil", nil)
							p:SetAttribute("Hp", 3000)
							R("PlayerUp"):FireAllClients({ userId = p.UserId })
						end)
					end
				end
			end)
		end
	end
end)
