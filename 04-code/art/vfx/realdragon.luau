-- Bọc AdultAnimator THẬT (chạy trong Roblox giả) theo giao diện của fakedragon để dựng hình và kiểm tra hào quang.
local fake = require("./fakeblox")
local CFrame, Vector3 = fake.roblox.CFrame, fake.roblox.Vector3
local Real = {}
function Real.new(element, look)
	local Animator = fake.load((look or "Adult") .. "Animator")
	if not Animator or not fake.has("Dragon" .. (look or "Adult") .. element) then return nil end
	local parent = fake.new("Folder")
	local dragon = Animator.new(element, parent, "High")
	local d = { t = 0, speed = 0, inner = dragon, element = element }
	function d:step(dt, speed, flying, breathing, cf)
		d.t += dt
		d.speed += (speed - d.speed) * (1 - math.exp(-4 * dt))
		local state = if flying then (if d.speed > 45 then "FlyFast" else "Fly") elseif d.speed > 3 then "Run" else "Idle"
		if state ~= d.state then d.state = state dragon:SetState(state) end
		dragon:SetBreathing(breathing)
		if flying then dragon:SetFlight(cf.LookVector * d.speed, 0) end
		dragon:SetTarget(if flying then cf * CFrame.new(dragon.rootRest) else cf)
		dragon:Update(dt)
	end
	function d:GetSpine(u) return dragon:GetSpine(u) end
	function d:GetAnchor(n) return dragon:GetAnchor(n) end
	function d:GetSeat() return dragon:GetSeat() end
	function d:GetMouth() return dragon:GetMouth() end
	-- ma trận da-xương: thế giới * nghịch đảo tư thế nghỉ, 12 số mỗi xương, theo thứ tự data.bones
	function d:skin() return Real.skinOf(dragon) end
	return d
end
function Real.skinOf(dragon)
	local part = dragon.model:FindFirstChild("mesh")
	local out = {}
	local function walk(node, world)
		for _, bone in node._children do
			if bone.ClassName == "Bone" then
				local parentRest = if node.ClassName == "Bone" then Vector3.new(table.unpack(node.rest)) else Vector3.zero
				local rest = Vector3.new(table.unpack(bone.rest))
				local w = world * CFrame.new(rest - parentRest) * bone.Transform
				out[bone.Name] = { (w * CFrame.new(-rest)):GetComponents() }
				walk(bone, w)
			end
		end
	end
	walk(part, part.CFrame)
	return out
end
return Real
