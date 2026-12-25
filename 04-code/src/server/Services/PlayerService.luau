--!strict
-- PlayerService: phiên chơi của từng người. Sức hơi và tiền chỉ nằm trên server.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Config = require(ReplicatedStorage.DBB.Config)
local Types = require(ReplicatedStorage.DBB.Types)
local ProfileSchema = require(ServerScriptService.DBB.Rules.ProfileSchema)

local PlayerService = {}
PlayerService.__index = PlayerService

export type Session = {
	player: Player,
	profile: ProfileSchema.Profile, -- dữ liệu sẽ được lưu
	main: Types.Dragon?, -- rồng đang đi theo, cũng nằm trong profile.dragons
	companion: Types.Dragon?, -- rồng phụ, cũng nằm trong profile.dragons
	element: string?, -- nil khi chưa có rồng đi theo
	stage: string,
	power: number, -- sức phun hơi
	skillPower: number, -- sức chiêu
	bonus: { hp: number, atk: number, skill: number, mana: number }, -- phần cộng từ Ấn, trang bị (0..1, sẽ bị pha loãng)
	levelCap: number?, -- ép cấp trong sân boss
	breathScale: { mult: number, untilAt: number }?, -- Cộng Hưởng: phun hơi to gấp mult tới untilAt
	mounted: boolean,
	borrowUntil: number?, -- Còi Rồng Cổ: được cưỡi tạm tới lúc này dù rồng còn bé
	nest: number?,
	gold: IntValue,
	hearts: IntValue,
	lastPosition: Vector3?,
}
type State = {
	sessions: { [number]: Session },
	lastActive: { [number]: number }, -- dùng chung với RewardRules
}
export type PlayerService = typeof(setmetatable({} :: State, PlayerService))

function PlayerService.new(): PlayerService
	local state: State = { sessions = {}, lastActive = {} }
	return setmetatable(state, PlayerService)
end

local function intValue(name: string, parent: Instance): IntValue
	local value = Instance.new("IntValue")
	value.Name = name
	value.Parent = parent
	return value
end

function PlayerService.Add(self: PlayerService, player: Player, profile: ProfileSchema.Profile, now: number)
	if self.sessions[player.UserId] then
		return
	end
	local leaderstats = Instance.new("Folder")
	leaderstats.Name = "leaderstats"
	local gold, hearts = intValue("Vảy Vàng", leaderstats), intValue("Tim Rồng", leaderstats)
	gold.Value = profile.gold
	hearts.Value = profile.hearts
	self.sessions[player.UserId] = {
		player = player,
		profile = profile,
		stage = "Baby",
		power = Config.Breath.BasePower,
		skillPower = Config.Breath.BasePower,
		bonus = { hp = 0, atk = 0, skill = 0, mana = 0 },
		mounted = false,
		gold = gold,
		hearts = hearts,
	}
	leaderstats.Parent = player
	self.lastActive[player.UserId] = now
end

function PlayerService.Remove(self: PlayerService, userId: number)
	self.sessions[userId] = nil
	self.lastActive[userId] = nil
end

function PlayerService.Get(self: PlayerService, userId: number): Session?
	return self.sessions[userId]
end

-- Chép tiền vào hồ sơ ngay trước khi lưu. IntValue là nơi giữ số thật trong lúc chơi.
function PlayerService.Collect(self: PlayerService, userId: number)
	local session = self.sessions[userId]
	if session then
		session.profile.gold = session.gold.Value
		session.profile.hearts = session.hearts.Value
	end
end

-- Dịch chuyển nhẹ nhân vật, giữ nguyên hướng nhìn
function PlayerService.MoveTo(self: PlayerService, userId: number, position: Vector3)
	local session = self.sessions[userId]
	local character = session and session.player.Character
	if character then
		character:PivotTo(character:GetPivot().Rotation + position)
	end
end

function PlayerService.PlaceAt(self: PlayerService, userId: number, cf: CFrame)
	local session = self.sessions[userId]
	local character = session and session.player.Character
	if character then
		-- đảo ở xa chưa có trên máy người chơi: xin gửi trước, không chờ (chưa kịp thì Roblox tạm giữ nhân vật, không rơi)
		local player = session.player
		task.spawn(pcall, function()
			player:RequestStreamAroundAsync(cf.Position, 5)
		end)
		character:PivotTo(cf)
	end
end

-- Vị trí nhân vật, nil nếu chưa có nhân vật hoặc đã ngã
function PlayerService.GetPosition(self: PlayerService, userId: number): Vector3?
	local session = self.sessions[userId]
	local character = session and session.player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if humanoid and humanoid.Health > 0 and root and root:IsA("BasePart") then
		return root.Position
	end
	return nil
end

function PlayerService.MarkActive(self: PlayerService, userId: number, now: number)
	if self.sessions[userId] then
		self.lastActive[userId] = now
	end
end

-- Đi lại cũng tính là đang chơi. Giữ nút mãi mà đứng yên thì không tính.
function PlayerService.Step(self: PlayerService, now: number)
	for userId, session in self.sessions do
		local position = self:GetPosition(userId)
		if position then
			local last = session.lastPosition
			if not last or (position - last).Magnitude > 2 then
				session.lastPosition = position
				self:MarkActive(userId, now)
			end
		end
		local idle = now - (self.lastActive[userId] or now) >= Config.Reward.IdleSeconds
		if session.player:GetAttribute("Idle") ~= idle then
			session.player:SetAttribute("Idle", idle)
		end
	end
end

return PlayerService
