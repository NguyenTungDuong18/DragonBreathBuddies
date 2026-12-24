-- Đọc bảng hộp va chạm trong art/world/CONG-TRINH.md và ghi src/server/World/StructureBoxes.luau
-- Chạy: tools/lune run art/world/tools/boxes.luau
local fs = require("@lune/fs")
local text = fs.readFile("art/world/CONG-TRINH.md")
local out = { "--!strict", "-- Tự sinh bởi art/world/tools/boxes.luau từ art/world/CONG-TRINH.md, đừng sửa tay.", "-- { tâm x, tâm y, tâm z, rộng, cao, sâu } theo toạ độ mesh (gốc ở chân giữa, mặt trước +Z).", "return {" }
local current, list = nil, nil
local function flush()
	if current and list and #list > 0 then
		table.insert(out, `\t{current} = \{`)
		for _, b in list do
			table.insert(out, `\t\t\{ {b} \},`)
		end
		table.insert(out, "\t},")
	end
end
for line in text:gmatch("[^\n]+") do
	local name = line:match("^### (World%w+)")
	if name then
		flush()
		current, list = name, {}
	elseif current then
		local nums = {}
		for n in line:gmatch("%-?%d+%.?%d*") do
			table.insert(nums, n)
		end
		if line:match("^%- %(%-?%d") and line:find("cỡ", 1, true) and #nums == 6 then
			table.insert(list :: any, table.concat(nums, ", "))
		end
	end
end
flush()
table.insert(out, "}")
table.insert(out, "")
fs.writeFile("src/server/World/StructureBoxes.luau", table.concat(out, "\n") .. "\n")
print("đã ghi StructureBoxes.luau")
