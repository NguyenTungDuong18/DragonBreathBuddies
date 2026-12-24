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
	-- server -> client
	"BreathBegan", -- Types.BreathBegan
	"BreathEnded", -- Types.BreathEnded
	"FusionFired", -- Types.FusionFired
	"Reward", -- Types.Reward
	"Evolved", -- Types.Evolved
	"Hatched", -- Types.Hatched, gửi cho mọi người
	"ProfileSync", -- Types.ProfileView, chỉ gửi cho chủ hồ sơ
	"Notice", -- (key: string) lời nhắc ngắn, key nằm trong Strings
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

return Remotes
