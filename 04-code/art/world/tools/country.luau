-- Xuất vị trí làng chài, chợ nổi, ruộng bậc thang ra art/world/country.json cho art/world/country.py. Đổi WorldLayout thì chạy lại rồi dựng lại mesh.
-- Chạy: tools/lune run art/world/tools/country.luau
local fs = require("@lune/fs")
local serde = require("@lune/serde")
local scene = require("./scene")()
local L = scene.require(scene.shared.WorldLayout)
local s = L.TerraceSlope
fs.writeFile("art/world/country.json", serde.encode("json", {
	sea = L.SeaLevel, village = L.Village, houses = L.RaftHouses, walks = L.RaftWalks, market = L.Market,
	slope = { x = s.x, z = s.z }, pieces = L.TerracePieces, bank = L.TerraceBank,
}) .. "\n")
print(#L.RaftHouses, #L.RaftWalks, #L.TerracePieces)
