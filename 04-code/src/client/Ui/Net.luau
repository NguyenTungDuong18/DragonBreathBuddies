--!strict
-- Net: gọi và nghe remote một cách an toàn. Remote chưa có trong Remotes.luau thì bỏ qua và cảnh báo một lần.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Remotes = require(ReplicatedStorage.DBB.Remotes)

local Net = {}

local warned: { [string]: boolean } = {}

local function find(name: string): RemoteEvent?
	for _, get in { Remotes.get, Remotes.unreliable :: any } do -- Hits là remote không tin cậy
		local ok, remote = pcall(get, name)
		if ok then
			return remote :: RemoteEvent
		end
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

return Net
