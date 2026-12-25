--!strict
-- Palette: bảng màu chung của giao diện và gợi ý. Chế độ mù màu đổi màu hệ (Palette.of) và màu độ hiếm sang bộ khác nhau cả về độ sáng;
-- hình đi kèm (biểu tượng hệ, chấm độ hiếm, gạch chéo của vệt báo đòn) do nơi vẽ thêm khi Palette.safe().
local Prefs = require(script.Parent.Ui.Prefs)

local Palette = {}

export type ElementColors = { core: Color3, light: Color3, mid: Color3, dark: Color3, ink: Color3 }

local hex = Color3.fromHex

Palette.Elements = {
	Fire = { core = hex("FFF1B8"), light = hex("FFC23D"), mid = hex("FF7A2F"), dark = hex("D93A2B"), ink = hex("4A1420") },
	Ice = { core = hex("F7FEFF"), light = hex("BFEFFF"), mid = hex("6FC8F2"), dark = hex("3E86C9"), ink = hex("16305C") },
	Storm = { core = hex("FFFBD6"), light = hex("FFE45C"), mid = hex("8E6BE8"), dark = hex("5B3BB0"), ink = hex("24124F") },
	Wind = { core = hex("F4FFFB"), light = hex("A9F5DC"), mid = hex("4FD8B8"), dark = hex("1E9C94"), ink = hex("0F3D46") },
} :: { [string]: ElementColors }

Palette.Cream = hex("FFF6E3")
Palette.Sand = hex("F3DDB3")
Palette.Brown = hex("5A3420")
Palette.Gold = hex("F2A81D")
Palette.Heart = hex("EF4D5F")

Palette.SafeElements = {
	Fire = { core = hex("FFF1B8"), light = hex("FFC23D"), mid = hex("E66100"), dark = hex("A33C00"), ink = hex("3D1600") },
	Ice = { core = hex("F7FEFF"), light = hex("D3EDFF"), mid = hex("7CC8F5"), dark = hex("0072B2"), ink = hex("0A2A4A") },
	Storm = { core = hex("F6F0FF"), light = hex("CDB8F2"), mid = hex("5B2E9E"), dark = hex("35146B"), ink = hex("1B0A3A") },
	Wind = { core = hex("F1FFF8"), light = hex("A6E8CC"), mid = hex("00916A"), dark = hex("005C45"), ink = hex("00281E") },
} :: { [string]: ElementColors }
-- Tối dần theo bậc, trừ Huyền thoại vàng sáng; Thần thoại vẫn là cầu vồng
Palette.SafeRarity = { Common = hex("FFFFFF"), Rare = hex("6BB8F0"), Epic = hex("6A3FB5"), Legendary = hex("FFD400"), Mythic = hex("D6006E") } :: { [string]: Color3 }

-- Đang bật chế độ mù màu
function Palette.safe(): boolean
	return Prefs.get("colorBlind") == true
end

function Palette.of(element: string?): ElementColors
	local list = if Palette.safe() then Palette.SafeElements else Palette.Elements
	return list[element or "Fire"] or list.Fire
end

return Palette
