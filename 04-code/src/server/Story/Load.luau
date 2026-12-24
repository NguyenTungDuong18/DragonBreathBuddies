--!strict
-- Load: nạp module dùng chung bằng một cách cho cả Roblox lẫn lune (bài kiểm tra chạy không có Roblox).
-- Trong Roblox: ReplicatedStorage.DBB.<tên>. Trong lune: ../../shared/<tên>. Tên có thể có "/" cho thư mục con.
local Load = {}

function Load.shared(name: string): any
	if game then
		local node: any = game:GetService("ReplicatedStorage"):WaitForChild("DBB")
		for part in string.gmatch(name, "[^/]+") do
			node = node:WaitForChild(part)
		end
		return (require :: any)(node)
	end
	return (require :: any)("../../shared/" .. name)
end

return Load
