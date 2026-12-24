--!strict
-- Net: gọi và nghe remote một cách an toàn. Remote chưa có trong Remotes.luau (đội LOI chưa gộp) thì bỏ qua và cảnh báo một lần.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Remotes = require(ReplicatedStorage.DBB.Remotes)

local Net = {}

local warned: { [string]: boolean } = {}

local function find(name: string): RemoteEvent?
	local ok, remote = pcall(Remotes.get, name)
	if ok then
		return remote :: RemoteEvent
	end
	if not warned[name] then
		warned[name] = true
		warn(`[DBB] Remote {name} chưa có, giao diện bỏ qua`)
	end
	return nil
end

function Net.fire(name: string, ...: any)
	local args = { ... }
	task.spawn(function()
		local remote = find(name)
		if remote then
			remote:FireServer(table.unpack(args))
		end
	end)
end

function Net.on(name: string, handler: (...any) -> ())
	task.spawn(function()
		local remote = find(name)
		if remote then
			remote.OnClientEvent:Connect(handler)
		end
	end)
end

-- Thư mục quái: mỗi con là một Configuration (hợp đồng mục 4)
function Net.mobs(): Instance?
	return ReplicatedStorage:FindFirstChild("DBBMobs")
end

return Net
