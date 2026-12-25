--!strict
-- Icons: ghép mọi icon pixel (IconData) thành MỘT ảnh dựng lúc chạy bằng EditableImage, mỗi nhãn chỉ trỏ vào ô của nó.
-- Cần bật "Allow Mesh / Image APIs" như mesh rồng; không dựng được thì nhãn để trống và cảnh báo một lần.
local AssetService = game:GetService("AssetService")

local IconData = require(script.Parent.IconData)

local Icons = {}

local CELL, COLUMNS, DRUM = 32, 10, 128
local place: { [string]: Vector2 } = {}
local content: any = nil
local built = false

local function build()
	built = true
	local names: { string } = {}
	for name in IconData.icons do
		table.insert(names, name)
	end
	table.sort(names)
	local width, rows = CELL * COLUMNS, math.ceil(#names / COLUMNS)
	local height = rows * CELL + DRUM
	local pixels = buffer.create(width * height * 4)
	for index, name in names do
		local x, y = (index - 1) % COLUMNS * CELL, (index - 1) // COLUMNS * CELL
		place[name] = Vector2.new(x, y)
		local colors: { number } = {}
		for code in IconData.icons[name].colors:gmatch("%x+") do -- RRGGBB thành ABGR của buffer
			local rgb = tonumber(code, 16) :: number
			table.insert(colors, bit32.bor(bit32.lshift(bit32.band(rgb, 255), 16), bit32.band(rgb, 0xFF00), bit32.rshift(rgb, 16), 0xFF000000))
		end
		local row = 0
		for line in IconData.icons[name].pixels:gmatch("[^\n]+") do
			for column = 1, CELL do
				local color = colors[tonumber(line:sub(column, column), 16) or 0]
				if color then
					buffer.writeu32(pixels, ((y + row) * width + x + column - 1) * 4, color)
				end
			end
			row += 1
		end
	end
	-- Mặt trống: soi gương một phần tư ra bốn góc, màu trắng, độ đậm nằm ở alpha
	place.Drum = Vector2.new(0, rows * CELL)
	local half, row = DRUM // 2, 0
	for line in IconData.drum:gmatch("[^\n]+") do
		for column = 0, half - 1 do
			local value = 0xFFFFFF + bit32.lshift((tonumber(line:sub(column + 1, column + 1), 16) :: number) * 17, 24)
			for _, x in { half + column, half - 1 - column } do
				for _, y in { half + row, half - 1 - row } do
					buffer.writeu32(pixels, ((rows * CELL + y) * width + x) * 4, value)
				end
			end
		end
		row += 1
	end
	local ok, result = pcall(function(): any
		local size = Vector2.new(width, height)
		local image = AssetService:CreateEditableImage({ Size = size })
		image:WritePixelsBuffer(Vector2.zero, size, pixels)
		return Content.fromObject(image)
	end)
	if ok then
		content = result
	else
		warn("[DBB] Không dựng được bộ icon: " .. tostring(result))
	end
end

-- Cho nhãn hiện icon `name` ("Drum" là mặt trống Đông Sơn, vẽ mịn; còn lại là pixel)
function Icons.set(label: ImageLabel, name: string)
	if not built then
		build()
	end
	local drum = name == "Drum"
	if content and label.ImageRectSize == Vector2.zero then
		label.ImageContent = content
	end
	label.ResampleMode = if drum then Enum.ResamplerMode.Default else Enum.ResamplerMode.Pixelated
	label.ImageRectOffset = place[name] or place.Lock
	label.ImageRectSize = Vector2.one * (if drum then DRUM else CELL)
end

return Icons
