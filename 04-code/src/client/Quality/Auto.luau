--!strict
-- Auto: chọn mức đồ họa theo khung hình thật. Hàm thuần: nhận thời gian mỗi khung, trả về mức mới khi cần đổi.
-- 10 giây đầu đo để chọn mức xuất phát; sau đó cứ 4 giây xét một lần. Hạ nhanh, nâng chậm, và mức vừa bị hạ thì
-- không thử lại trong 5 phút, nên không nhảy qua lại.
local Spec = require(script.Parent.Spec)

local Auto = {}

export type State = {
	level: string,
	clock: number,
	time: number,
	frames: number,
	warmed: boolean,
	good: number, -- số cửa sổ liên tiếp đủ mượt
	bad: number, -- số cửa sổ liên tiếp quá chậm
	changedAt: number,
	blocked: { [string]: number }, -- mức -> giờ được thử lại
}

Auto.WARM = 10
Auto.WINDOW = 4
Auto.DOWN_FPS = 24 -- dưới mức này hai cửa sổ liền thì hạ một bậc
Auto.DOWN_FPS_LOW = 18 -- từ Nhẹ xuống Máy yếu thì phải tệ hơn
Auto.UP_FPS = 55
Auto.UP_WINDOWS = 8 -- 32 giây mượt liên tục mới nâng
Auto.COOLDOWN = 20
Auto.BLOCK = 300

-- Đoán mức xuất phát khi chưa đo: điện thoại Vừa, còn lại Cao. qualityLevel là mức đồ họa của Roblox trên máy (1..21, nil nếu không biết)
function Auto.guess(device: string, qualityLevel: number?): string
	if qualityLevel and qualityLevel <= 3 then
		return "Light"
	end
	return if device == "Touch" then "Medium" else "High"
end

function Auto.new(level: string): State
	return { level = level, clock = 0, time = 0, frames = 0, warmed = false, good = 0, bad = 0, changedAt = -1e9, blocked = {} }
end

local function index(level: string): number
	return table.find(Spec.LEVELS, level :: any) or 1
end

local function move(state: State, steps: number): string?
	local from = index(state.level)
	local to = math.clamp(from + steps, 1, #Spec.LEVELS)
	if to == from then
		return nil
	end
	if steps > 0 then
		for i = from, to - 1 do
			state.blocked[Spec.LEVELS[i]] = state.clock + Auto.BLOCK -- mức này đã không đủ: đừng quay lại sớm
		end
	end
	state.level = Spec.LEVELS[to]
	state.changedAt = state.clock
	state.good, state.bad = 0, 0
	return state.level
end

-- Gọi mỗi khung hình. Khung quá dài (tải cảnh, đổi cửa sổ) bị bỏ qua
function Auto.feed(state: State, dt: number): string?
	if dt <= 0 or dt > 0.5 then
		return nil
	end
	state.clock += dt
	state.time += dt
	state.frames += 1
	if not state.warmed then
		if state.clock < Auto.WARM then
			return nil
		end
		state.warmed = true
		local fps = state.frames / state.time
		state.time, state.frames = 0, 0
		return move(state, if fps >= 45 then 0 elseif fps >= 28 then 1 elseif fps >= 18 then 2 else 3)
	end
	if state.time < Auto.WINDOW then
		return nil
	end
	local fps = state.frames / state.time
	state.time, state.frames = 0, 0
	local limit = if index(state.level) >= 3 then Auto.DOWN_FPS_LOW else Auto.DOWN_FPS
	if fps < limit then
		state.bad += 1
		state.good = 0
		if state.bad >= 2 and state.clock - state.changedAt >= Auto.COOLDOWN then
			return move(state, 1)
		end
	elseif fps >= Auto.UP_FPS then
		state.good += 1
		state.bad = 0
		local above = Spec.LEVELS[index(state.level) - 1]
		if above and state.good >= Auto.UP_WINDOWS and state.clock - state.changedAt >= Auto.COOLDOWN and (state.blocked[above] or 0) <= state.clock then
			return move(state, -1)
		end
	else
		state.good, state.bad = 0, 0
	end
	return nil
end

return Auto
