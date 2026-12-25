--!strict
-- Assign: chỉ gán thuộc tính khi giá trị đổi. HUD chạy mỗi khung nên mọi lần ghi đều đi qua đây;
-- tests/ui.luau đếm `writes` ở các khung đứng yên để chắc là bằng 0.
local Assign = { writes = 0, skipped = 0 }

function Assign.set(object: any, property: string, value: any)
	if object[property] ~= value then
		object[property] = value
		Assign.writes += 1
	else
		Assign.skipped += 1
	end
end

return Assign
