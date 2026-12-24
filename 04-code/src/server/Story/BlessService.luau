--!strict
-- BlessService: sau khi hạ boss, vùng sáng 10 phút, cả server thêm 25% kinh nghiệm và vật phẩm ở đó. Làm mới, không cộng dồn.
local Load = (require :: any)(if script then (script :: any).Parent.Load else "./Load")
local Config = Load.shared("Config")

local BlessService = {}
BlessService.__index = BlessService

type State = { ctx: any, untilAt: { [string]: number } }
export type BlessService = typeof(setmetatable({} :: State, BlessService))

function BlessService.new(ctx: any): BlessService
	return setmetatable({ ctx = ctx, untilAt = {} } :: State, BlessService)
end

-- Sáng thêm 10 phút kể từ bây giờ (đang sáng thì chỉ kéo dài tới mốc mới)
function BlessService.Apply(self: BlessService, areas: { string }, now: number)
	local rewards = Config.Boss.rewards
	for _, area in areas do
		self.untilAt[area] = now + rewards.blessSeconds
		self.ctx.fireAll("ZoneBless", { area = area, untilAt = self.untilAt[area] })
	end
end

function BlessService.Active(self: BlessService, area: string?, now: number): boolean
	return area ~= nil and (self.untilAt[area] or 0) > now
end

-- Hệ số cộng thêm: 0.25 trong vùng sáng, 0 ngoài
function BlessService.Bonus(self: BlessService, area: string?, now: number): number
	return if self:Active(area, now) then Config.Boss.rewards.blessBonus else 0
end

-- Người mới vào thấy các vùng đang sáng
function BlessService.Replay(self: BlessService, userId: number, now: number)
	for area, untilAt in self.untilAt do
		if untilAt > now then
			self.ctx.fireTo(userId, "ZoneBless", { area = area, untilAt = untilAt })
		end
	end
end

return BlessService
