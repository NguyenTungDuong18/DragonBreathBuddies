--!strict
-- Palette: bảng màu chung của giao diện và gợi ý.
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

function Palette.of(element: string?): ElementColors
	return Palette.Elements[element or "Fire"] or Palette.Elements.Fire
end

return Palette
