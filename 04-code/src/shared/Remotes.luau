--!strict
-- Remotes: danh sách RemoteEvent. Server tạo, client chờ.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local NAMES = {
	-- client -> server
	"ChooseElement", -- (element: string) chọn quả trứng đầu tiên, giống HatchEgg lúc chưa có rồng
	"BreathStart", -- (targetId: string)
	"BreathStop", -- ()
	"Mount", -- (want: boolean) lên hoặc xuống rồng
	"UnlockZone", -- (zoneId: string)
	"HatchEgg", -- (element: string, zone: number?) ấp trứng; quả đầu tiên miễn phí
	"SelectDragon", -- (dragonId: string) đổi rồng chính
	"ReleaseDragon", -- (dragonId: string) thả rồng trùng lấy XP
	"LockDragon", -- (dragonId: string, on: boolean)
	"NameDragon", -- (dragonId: string, nameKey: string)
	"GoToNest", -- ()
	"SaveSetting", -- (key: string, value: boolean | string)
	"DebugAction", -- (action: string), chỉ có tác dụng trong Studio
	-- Mốc 6 (client -> server)
	"SkillCast", -- (slot: 1 | 2, aim: Vector3, targetId: string?)
	"FusionCast", -- (aim: Vector3, targetId: string?)
	"Dash", -- (direction: Vector3)
	"SpendPoints", -- (dragonId: string, add: {hp, atk, skill, mana})
	"AutoPoints", -- (dragonId: string, on: boolean)
	"ResetPoints", -- (dragonId: string)
	"SetCompanion", -- (dragonId: string?)
	"Evolve", -- (dragonId: string)
	"EquipSeal", -- (dragonId: string, sealId: string?)
	"MergeSeals", -- (kind: string, tier: number)
	"ExchangeShards", -- (kind: string)
	"TrackQuest", -- (questId: string)
	"ClaimQuest", -- (questId: string)
	"Travel", -- (placeId: string)
	"UseWhistle", -- ()
	"SaveSettings", -- (patch: {[string]: any})
	"AdminAction", -- (action: string, args: {})
	-- server -> client
	"BreathBegan", -- Types.BreathBegan
	"BreathEnded", -- Types.BreathEnded
	"FusionFired", -- Types.FusionFired
	"Reward", -- Types.Reward
	"Evolved", -- Types.Evolved
	"Hatched", -- Types.Hatched, gửi cho mọi người
	"ProfileSync", -- Types.ProfileView, chỉ gửi cho chủ hồ sơ
	"Notice", -- (key: string, args: {}?) lời nhắc ngắn, key nằm trong Strings
	-- Mốc 6 (server -> client)
	"SkillFired", -- Types.SkillFired
	"SkillDenied", -- Types.SkillDenied, chỉ gửi người bấm
	"MobAct", -- Types.MobAct
	"PlayerHit", -- Types.PlayerHit, chỉ gửi người bị trúng
	"PlayerDown", -- Types.PlayerDown
	"PlayerUp", -- { userId: number }
	"MobDown", -- Types.MobDown
	"LevelUp", -- Types.LevelUp
	"FusionStarted", -- Types.FusionStarted
	"BossEvent", -- Types.BossEvent
	"ZoneBless", -- Types.ZoneBless
}

-- Không tin cậy: mất gói cũng không sao vì có gói mới ngay sau
local UNRELIABLE = {
	"BreathAim", -- client -> server: (aim: Vector3), tối đa 10 lần mỗi giây
	"BreathAims", -- server -> client: { { key, aim } } hướng phun của người khác
	"Hits", -- server -> client: { Types.Hit } gộp mỗi 0,1 giây, chỉ gửi người đánh
	"MobMove", -- server -> client: buffer của MobCodec, 10 lần mỗi giây
}

local Remotes = {}

local function getFolder(): Instance
	if RunService:IsServer() then
		local existing = ReplicatedStorage:FindFirstChild("DBBRemotes")
		if existing then
			return existing
		end
		local folder = Instance.new("Folder")
		folder.Name = "DBBRemotes"
		for _, name in NAMES do
			local remote = Instance.new("RemoteEvent")
			remote.Name = name
			remote.Parent = folder
		end
		for _, name in UNRELIABLE do
			local remote = Instance.new("UnreliableRemoteEvent")
			remote.Name = name
			remote.Parent = folder
		end
		folder.Parent = ReplicatedStorage
		return folder
	end
	return ReplicatedStorage:WaitForChild("DBBRemotes")
end

local root = getFolder()

function Remotes.get(name: string): RemoteEvent
	assert(table.find(NAMES, name), "Remote không tồn tại: " .. name)
	return root:WaitForChild(name) :: RemoteEvent
end

function Remotes.unreliable(name: string): UnreliableRemoteEvent
	assert(table.find(UNRELIABLE, name), "Remote không tin cậy không tồn tại: " .. name)
	return root:WaitForChild(name) :: UnreliableRemoteEvent
end

return Remotes
