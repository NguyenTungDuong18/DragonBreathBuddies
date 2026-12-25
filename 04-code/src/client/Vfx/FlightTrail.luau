--!strict
--!optimize 2
-- FlightTrail: khí của hệ rứt ra sau rồng đang bay (Thiếu niên và Trưởng thành), càng nhanh càng dày. Cùng giao diện với Aura.
-- Đứng yên hoặc đi bộ thì không hiện gì.
local Aura = require(script.Parent.Aura)
local Kit = require(script.Parent.Skill.Kit)
local Soft = require(script.Parent.Soft)

local FlightTrail = {}

local random = Random.new()
local BODY: { [string]: string } = { Fire = "FireBody", Ice = "IceBody", Storm = "StormBody", Wind = "WindBody" }

function FlightTrail.attach(dragon: any, element: string, opts: Aura.Options): Aura.Handle
	local el = if BODY[element] then element else "Fire"
	local level = Kit.LEVEL[opts.quality] or Kit.LEVEL.Medium
	local soft = Soft.open(level.fx * (if opts.reduced then 0.5 else 1) * (if opts.mine then 1 else 0.6), opts.reduced == true)
	local alive, shown = true, true
	local power = 0
	local last: Vector3? = nil

	local function draw(dt: number, info: Aura.Info)
		local want = if shown and info.flying and info.distance < 200 then Kit.smooth(info.speed, 10, 34) else 0
		power += (want - power) * (1 - math.exp(-4 * dt))
		local tail, r = Aura.spineOf(dragon, 0.97)
		local from = last or tail.Position
		last = tail.Position
		if power < 0.03 then
			return
		end
		-- rải dọc quãng chóp đuôi vừa quét để vệt liền
		local back = -tail.LookVector
		for _ = 1, if level.detail >= 2 then 3 else 1 do
			local at = from:Lerp(tail.Position, random:NextNumber())
			soft.emit(BODY[el], at, back, 30 * dt * power, 4, 24, 0.34 + 0.12 * r)
			soft.emit(el .. "Bit", at, back, 9 * dt * power, 5, 50, 1)
			soft.emit(el .. "Haze", at, back, 12 * dt * power, 2, 40, 0.5)
		end
		if level.detail >= 2 then -- hai luồng khí mảnh rứt khỏi vai
			for side = -1, 1, 2 do
				local cf, wide = Aura.spineOf(dragon, 0.32)
				soft.emit("WindGust", cf.Position + cf.RightVector * side * (wide + 0.8), -cf.LookVector, 16 * dt * power, 6, 8, 0.55)
			end
		end
	end

	local handle = {}
	function handle.Update(_self: Aura.Handle, dt: number, info: Aura.Info)
		if not alive or dt ~= dt or dt <= 0 then
			return
		end
		local ok, err = pcall(draw, dt, info)
		soft.finish()
		if not ok then
			warn("[Vfx] vệt bay lỗi, đã dọn: " .. tostring(err))
			alive = false
			soft.close()
		end
	end
	function handle.SetVisible(_self: Aura.Handle, on: boolean)
		shown = on
	end
	function handle.Pulse(_self: Aura.Handle) end
	function handle.Destroy(_self: Aura.Handle)
		if alive then
			alive = false
			soft.close()
		end
	end
	return handle :: Aura.Handle
end

return FlightTrail
