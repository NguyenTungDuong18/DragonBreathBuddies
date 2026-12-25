--!strict
-- ScaledDragon: rồng Trưởng thành tạm khi máy không dựng được mesh thật, lấy rồng Thiếu niên phóng to lên.
-- Animator gốc tính trong cỡ cũ; lớp bọc này phóng to phần hình và mọi điểm bám quanh gốc của nó.
local ScaledDragon = {}

function ScaledDragon.wrap(inner: any, k: number): any
	if inner.model then
		pcall(function()
			(inner.model :: Model):ScaleTo(k)
		end)
	end
	local function grow(cf: CFrame): CFrame
		local base: CFrame = inner.world
		local relative = base:ToObjectSpace(cf)
		return base * (relative.Rotation + relative.Position * k)
	end
	local self = setmetatable({}, { __index = inner }) :: any
	self.model = inner.model
	self.rootRest = (inner.rootRest or Vector3.zero) * k
	function self.SetTarget(_: any, cf: CFrame)
		-- khi bay đích là tâm thân: tâm của thân to cao hơn
		local air = inner.base == "Fly" or inner.base == "FlyFast" or inner.base == "Hover"
		inner:SetTarget(if air then cf * CFrame.new((inner.rootRest or Vector3.zero) * (1 - k)) else cf)
	end
	for _, name in { "SetState", "SetFlight", "SetBreathing", "SetRidden", "SetAim", "Kick", "Update", "Destroy" } do
		self[name] = function(_: any, ...: any)
			local fn = inner[name]
			if fn then
				(fn :: any)(inner, ...)
			end
		end
	end
	function self.GetSeat(_: any): CFrame
		return grow(inner:GetSeat() * CFrame.new(0, -1, 0)) * CFrame.new(0, 1, 0)
	end
	function self.GetMouth(_: any): CFrame
		return grow(inner:GetMouth())
	end
	function self.GetAnchor(_: any, name: string): CFrame
		return grow(inner:GetAnchor(name))
	end
	function self.GetSpine(_: any, u: number): (CFrame, number)
		local cf, radius = inner:GetSpine(u)
		return grow(cf), radius * k
	end
	return self
end

return ScaledDragon
