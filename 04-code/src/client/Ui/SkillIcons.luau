--!strict
-- SkillIcons: biểu tượng chiêu vẽ bằng khung và nét, mỗi chiêu một hình dáng riêng (không chỉ khác màu).
local Palette = require(script.Parent.Parent.Palette)
local UiKit = require(script.Parent.Parent.UiKit)

local SkillIcons = {}

local BY_ELEMENT: { [string]: { string } } = {
	Fire = { "FireBall", "FireCoil" },
	Wind = { "WindBlade", "WindVortex" },
	Ice = { "IceLance", "IceGarden" },
	Storm = { "StormChain", "StormStep" },
}

-- Chiêu ở ô 1 hoặc 2 của một hệ
function SkillIcons.skillOf(element: string, slot: number): string
	local list = BY_ELEMENT[element] or BY_ELEMENT.Fire
	return list[slot] or list[1]
end

local function dot(box: Frame, x: number, y: number, size: number, color: Color3)
	UiKit.bar(box, x, y, size, size, color)
end

local DRAW: { [string]: (box: Frame, c: Palette.ElementColors, px: number) -> () } = {
	-- Cầu lửa: giọt to bay, đuôi hai tàn lửa
	FireBall = function(box, c, px)
		UiKit.drop(box, 0.6, 0.5, c.dark)
		UiKit.drop(box, 0.42, 0.54, c.mid)
		UiKit.drop(box, 0.2, 0.58, c.core)
		dot(box, 0.16, 0.8, 0.12, c.mid)
		dot(box, 0.3, 0.9, 0.08, c.light)
	end,
	-- Rồng lửa xoáy: hai vòng cuộn lồng nhau và mũi nhọn
	FireCoil = function(box, c, px)
		UiKit.ring(box, px * 0.74, UDim2.fromScale(0.5, 0.5), c.dark, 4)
		UiKit.ring(box, px * 0.46, UDim2.fromScale(0.5, 0.5), c.mid, 4)
		UiKit.drop(box, 0.3, 0.2, c.light)
		dot(box, 0.5, 0.5, 0.14, c.core)
	end,
	-- Ba nhát liềm gió xếp chéo, ngắn dần
	WindBlade = function(box, c, px)
		UiKit.bar(box, 0.46, 0.28, 0.78, 0.13, c.dark, -24)
		UiKit.bar(box, 0.5, 0.5, 0.64, 0.13, c.mid, -24)
		UiKit.bar(box, 0.54, 0.72, 0.46, 0.13, c.dark, -24)
	end,
	-- Bão cuốn: ba vòng lệch tâm
	WindVortex = function(box, c, px)
		UiKit.ring(box, px * 0.84, UDim2.fromScale(0.5, 0.5), c.dark, 4)
		UiKit.ring(box, px * 0.56, UDim2.fromScale(0.55, 0.47), c.mid, 4)
		UiKit.ring(box, px * 0.28, UDim2.fromScale(0.5, 0.52), c.light, 4)
	end,
	-- Giáo băng: thân dài chéo, mũi nhọn
	IceLance = function(box, c, px)
		UiKit.bar(box, 0.5, 0.5, 0.2, 0.9, c.dark, 45)
		UiKit.bar(box, 0.5, 0.5, 0.1, 0.8, c.light, 45)
		UiKit.drop(box, 0.34, 0.2, c.mid)
		UiKit.bar(box, 0.22, 0.78, 0.34, 0.1, c.dark, -45)
	end,
	-- Vườn băng: hoa sáu cánh
	IceGarden = function(box, c, px)
		for i = 0, 2 do
			UiKit.bar(box, 0.5, 0.5, 0.9, 0.14, if i == 1 then c.mid else c.dark, i * 60)
		end
		UiKit.ring(box, px * 0.5, UDim2.fromScale(0.5, 0.5), c.light, 3)
		dot(box, 0.5, 0.5, 0.2, c.core)
	end,
	-- Tia xích: chuỗi gấp khúc nối ba nút
	StormChain = function(box, c, px)
		UiKit.bar(box, 0.34, 0.36, 0.5, 0.12, c.dark, -35)
		UiKit.bar(box, 0.62, 0.52, 0.5, 0.12, c.dark, 40)
		dot(box, 0.14, 0.62, 0.2, c.mid)
		dot(box, 0.5, 0.3, 0.2, c.light)
		dot(box, 0.86, 0.64, 0.2, c.mid)
	end,
	-- Sấm bước: hai kim cương nối bằng vệt
	StormStep = function(box, c, px)
		UiKit.bar(box, 0.5, 0.5, 0.5, 0.1, c.dark, 0)
		local left = UiKit.frame(box, UDim2.fromScale(0.26, 0.26), UDim2.fromScale(0.04, 0.37), c.mid, 3)
		local right = UiKit.frame(box, UDim2.fromScale(0.26, 0.26), UDim2.fromScale(0.7, 0.37), c.light, 3)
		left.Rotation, right.Rotation = 45, 45
	end,
	-- Hợp Hơi: hai vòng đan nhau
	Fusion = function(box, c, px)
		UiKit.ring(box, px * 0.58, UDim2.fromScale(0.36, 0.5), c.mid, 4)
		UiKit.ring(box, px * 0.58, UDim2.fromScale(0.64, 0.5), Palette.Gold, 4)
		dot(box, 0.5, 0.5, 0.16, c.core)
	end,
	-- Lướt: ba mũi tên chevron
	Dash = function(box, c, px)
		for i = 0, 2 do
			local x = 0.25 + i * 0.22
			UiKit.bar(box, x, 0.36, 0.34, 0.12, if i == 2 then c.dark else c.mid, 40)
			UiKit.bar(box, x, 0.64, 0.34, 0.12, if i == 2 then c.dark else c.mid, -40)
		end
	end,
}

-- Vẽ biểu tượng vào khung vuông `box` cạnh `px` pixel
function SkillIcons.draw(box: Frame, skill: string, element: string, px: number)
	for _, child in box:GetChildren() do
		child:Destroy()
	end
	local draw = DRAW[skill]
	if draw then
		draw(box, Palette.of(element), px)
	end
end

return SkillIcons
