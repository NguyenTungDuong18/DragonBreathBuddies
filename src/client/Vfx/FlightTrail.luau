--!strict
-- FlightTrail: dải nguyên tố kéo sau rồng đang bay (Thiếu niên và Trưởng thành). Cùng giao diện với Aura.
-- Đứng yên hoặc đi bộ thì không hiện gì.
local AuraChoreo = require(script.Parent.AuraChoreo)
local Aura = require(script.Parent.Aura)
local Common = require(script.Parent.Common)
local SpineReader = require(script.Parent.SpineReader)

local FlightTrail = {}

local random = Random.new()

function FlightTrail.attach(dragon: any, element: string, opts: Aura.Options): Aura.Handle
	local quality = if AuraChoreo.QUALITY[opts.quality] then opts.quality else "Medium"
	local kind = if AuraChoreo.TRAIL[element] then element else "Fire"
	local reader = SpineReader.new(dragon, if quality == "High" then 12 else 8, false)
	local choreo = AuraChoreo.newTrail(kind, reader.body, {
		quality = quality, rarity = opts.rarity, reduced = opts.reduced == true, mine = opts.mine == true, seed = random:NextNumber(0, 50),
	})
	Common.need({ AuraChoreo.TRAIL[kind] })
	local stage = Common.newStage()
	local alive = true

	local handle = {}
	function handle.Update(_self: Aura.Handle, dt: number, info: Aura.Info)
		if not alive or dt ~= dt or dt <= 0 or info.distance > 200 or not reader:read() then
			return
		end
		stage.begin(Vector3.zero)
		local ok, err = pcall(choreo.step, dt, info, stage :: any)
		stage.finish()
		Common.flush()
		if not ok then
			warn("[Vfx] vệt bay lỗi, đã dọn: " .. tostring(err))
			alive = false
			stage.destroy()
		end
	end
	function handle.SetVisible(_self: Aura.Handle, on: boolean)
		choreo.show(on)
	end
	function handle.Pulse(_self: Aura.Handle)
		choreo.pulse()
	end
	function handle.Destroy(_self: Aura.Handle)
		alive = false
		stage.destroy()
	end
	return handle :: Aura.Handle
end

return FlightTrail
