--!strict
--!optimize 2
-- Aura: linh khí luôn chạy quanh rồng Trưởng thành: vầng trống đồng bằng ánh sáng sau đầu, khí của hệ bốc dọc sống lưng rồi trôi về đuôi.
-- Cố tình thưa và mờ: thân rồng phải luôn thấy rõ. Phun hơi thì mạnh lên, gầm (Pulse) thì bừng một nhịp.
--   local aura = Aura.attach(dragon, "Fire", { quality, reduced, rarity, mine })
--   mỗi khung, SAU dragon:Update: aura:Update(dt, { speed, flying, breathing, distance })   -- distance = camera tới rồng
--   aura:Pulse() khi gầm hoặc lên cấp; aura:SetVisible(false) để thu lại êm; aura:Destroy() trước khi huỷ rồng.
local Kit = require(script.Parent.Skill.Kit)
local Soft = require(script.Parent.Soft)

local Aura = {}

export type Info = { speed: number, flying: boolean, breathing: boolean, distance: number }
export type Options = { quality: string, reduced: boolean, rarity: string?, mine: boolean }
export type Handle = {
	Update: (self: Handle, dt: number, info: Info) -> (),
	SetVisible: (self: Handle, on: boolean) -> (),
	Pulse: (self: Handle) -> (),
	Destroy: (self: Handle) -> (),
}

local sin, cos, tau, exp = math.sin, math.cos, math.pi * 2, math.exp
local random = Random.new()
local FAR, GONE = 110, 200 -- stud: xa hơn FAR chỉ còn vầng, xa hơn GONE thì thôi

-- khí của từng hệ: { công thức, hạt mỗi giây, cỡ, bốc lên, trôi về đuôi, độ loe }
local GAS: { [string]: { { any } } } = {
	Fire = { { "FireLick", 44, 0.8, 6, 4, 14 }, { "FireBit", 26, 1, 6, 3, 40 }, { "FireSmoke", 5, 0.5, 5, 4, 20 } },
	Ice = { { "IceBody", 26, 0.5, 1, 4, 30 }, { "IceSmoke", 12, 0.5, -1, 3, 30 }, { "IceGlint", 34, 1.4, 1, 2, 90 } },
	Storm = { { "StormArc", 34, 0.85, 0, 1, 180 }, { "StormBit", 22, 1, 7, 2, 60 }, { "StormBody", 24, 0.6, 2, 4, 40 } },
	Wind = { { "WindBody", 40, 0.6, 1, 8, 14 }, { "WindBit", 6, 0.9, 2, 7, 40 }, { "WindGust", 9, 0.55, 1, 7, 20 }, { "WindMote", 12, 0.9, 2, 7, 30 } },
}

-- khung của rồng tại u (0 đầu .. 1 chóp đuôi), bán kính thân; rồng thiếu GetSpine thì lấy tạm miệng và yên
local function spineOf(dragon: any, u: number): (CFrame, number)
	local read: ((any, number) -> (CFrame, number?))? = dragon.GetSpine
	if read then
		local cf, r = read(dragon, u)
		return cf, r or 1
	end
	return dragon:GetMouth():Lerp(dragon:GetSeat(), u), 1
end
Aura.spineOf = spineOf

function Aura.attach(dragon: any, element: string, opts: Options): Handle
	local el = if GAS[element] then element else "Fire"
	local level = Kit.LEVEL[opts.quality] or Kit.LEVEL.Medium
	local soft = Soft.open(level.fx * (if opts.reduced then 0.5 else 1) * (if opts.mine then 1 else 0.6), opts.reduced == true)
	local colors = Soft.HUE[el]
	local rare = opts.rarity == "Mythic" or opts.rarity == "Legendary"
	local alive, shown = true, true
	local t, seen, pulse, heat = random:NextNumber(0, 50), 0, 0, 0

	local function draw(dt: number, info: Info)
		t += dt
		seen += ((if shown and info.distance < GONE then 1 else 0) - seen) * (1 - exp(-7 * dt))
		pulse *= exp(-2.4 * dt)
		heat += ((if info.breathing then 1 else 0) - heat) * (1 - exp(-5 * dt))
		if seen < 0.02 then
			return
		end
		-- vầng sau đầu: mặt trống mỏng, thở nhẹ
		local head = if dragon.GetAnchor ~= nil then (dragon :: any):GetAnchor("Head") else dragon:GetMouth()
		local power = (0.42 + 0.06 * sin(1.7 * t) + 0.16 * heat + 0.5 * pulse) * seen
		local size = (if rare then 4.3 else 3.7) * (1 + 0.35 * pulse)
		local behind = head.Position - head.LookVector * 1.8 + head.UpVector * 0.5
		soft.flat("halo", "Drum", behind, size, 0.25 * t, colors[2], 1 - power, 1, head.RightVector, head.UpVector)
		if info.distance > FAR then
			return
		end
		local strength = seen * (1 + 0.8 * heat + 2.5 * pulse)
		for _, gas in GAS[el] do
			local u = random:NextNumber(0.12, 0.97)
			local cf, r = spineOf(dragon, u)
			local side = random:NextNumber(-1, 1)
			local out = cf.UpVector * (1 - 0.6 * math.abs(side)) + cf.RightVector * side
			local flow = Vector3.new(0, gas[4], 0) - cf.LookVector * gas[5] + out * 1.5
			soft.emit(gas[1], cf.Position + out * (r + 0.25), flow, gas[2] * dt * strength, flow.Magnitude, gas[6], gas[3])
		end
		if rare then -- ba đốm sáng lượn quanh thân, để lại vệt mảnh
			local hue = opts.rarity :: string
			for i = 1, level.detail do
				local u = 0.5 + 0.42 * sin(0.55 * t + i * 2.1)
				local cf, r = spineOf(dragon, u)
				local a = 2.6 * t + i * tau / 3
				local at = cf.Position + (cf.UpVector * cos(a) + cf.RightVector * sin(a)) * (r + 1.7)
				soft.emit(hue .. "Mote", at, -cf.LookVector, 10 * dt * seen, 1.5, 30, 0.9)
				soft.emit(hue .. "Halo", at, Vector3.yAxis, 38 * dt * seen, 0.3, 90, 0.24)
			end
		end
		if opts.mine and level.light then
			local cf = spineOf(dragon, 0.3)
			soft.light(cf.Position + Vector3.yAxis * 3, (0.35 + 0.3 * heat + 0.8 * pulse) * seen, colors[2], 18)
		end
	end

	local handle = {}
	function handle.Update(_self: Handle, dt: number, info: Info)
		if not alive or dt ~= dt or dt <= 0 then
			return
		end
		local ok, err = pcall(draw, dt, info)
		soft.finish()
		if not ok then
			warn("[Vfx] hào quang lỗi, đã dọn: " .. tostring(err))
			alive = false
			soft.close()
		end
	end
	function handle.SetVisible(_self: Handle, on: boolean)
		shown = on
	end
	function handle.Pulse(_self: Handle)
		pulse = 1
	end
	function handle.Destroy(_self: Handle)
		if alive then
			alive = false
			soft.close()
		end
	end
	return handle :: Handle
end

return Aura
