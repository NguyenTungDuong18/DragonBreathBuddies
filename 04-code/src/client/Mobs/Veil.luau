--!strict
-- Veil: quái to (Mộc Tinh, Tre Trăm Đốt) chen giữa camera và người chơi, hoặc camera lọt vào thân, thì mờ đi cho thấy đường đánh.
-- Trạng thái nằm ngay trên bảng của con quái. Độ trong chỉ rời 0 và về 0 một lần mỗi lượt che: mỗi lần như thế Roblox dựng lại cụm mesh.
local Players = game:GetService("Players")

local Veil = {}
Veil.CLEAR = 0.75 -- độ trong khi mờ hẳn
local FADE, HOLD = 0.15, 0.6 -- giây chuyển; giây thoáng hẳn mới hiện lại (chống nhấp nháy)
local PARK = 80 -- chỗ giấu viền: sau lưng camera, đủ xa để thân to không thò ra trước

-- covers(mắt, đầu người): đường nhìn có cắt thân không, chỉ hỏi 10 lần mỗi giây.
-- Trả về độ trong của thân, và chỗ giấu viền mực cùng lớp phụ (nil khi đang hiện bình thường). Viền mà trong suốt thì lộ khối đen;
-- bật tắt Transparency của nó thì khựng, nên chỉ dời chỗ, phải đặt lại mỗi khung.
function Veil.step(self: any, camera: Camera?, dt: number, covers: (Vector3, Vector3) -> boolean): (number, CFrame?)
	self.veilAt = (self.veilAt or 0) - dt
	if self.veilAt <= 0 then
		self.veilAt = 0.1
		local player = Players.LocalPlayer
		local root = player and player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		self.covered = camera ~= nil and root ~= nil and covers(camera.CFrame.Position, (root :: BasePart).Position + Vector3.new(0, 1.5, 0))
	end
	self.veilHold = if self.covered then HOLD else (self.veilHold or 0) - dt
	local amount = math.clamp((self.veil or 0) + (if self.veilHold > 0 then dt else -dt) / FADE, 0, 1)
	self.veil = amount
	if amount <= 0 or not camera then
		return 0, nil
	end
	return Veil.CLEAR * amount, CFrame.new(camera.CFrame.Position - camera.CFrame.LookVector * PARK)
end

return Veil
