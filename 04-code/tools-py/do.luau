-- Đo tốc độ thật. Đang chơi thử, đã chọn trứng: dán vào execute_luau, datamodel Client, timeout 120.
-- Cửa sổ Studio bị thu nhỏ thì số vô nghĩa (màn trắng). Trần: 06-tai-lieu/10-CUA-KIEM-THU-VA-MY-THUAT.md.
local S, R, P = game:GetService("Stats"), game:GetService("RunService"), game.Players.LocalPlayer
local Travel = require(game.ReplicatedStorage.DBB.Remotes).get("Travel")
local out, cam = {}, workspace.CurrentCamera
for _, id in { "Plaza", "BiaRung", "SuoiDomDom", "RungSau", "SanMocTinh" } do
	Travel:FireServer(id)
	task.wait(6)
	local eye = P.Character.HumanoidRootPart.Position + Vector3.new(0, 5, 0)
	local cpu, gpu, ft, draw, tri, shadow = {}, {}, {}, 0, 0, 0
	for a = 0, 3 do -- 4 hướng, không né góc nặng
		R:BindToRenderStep("DoTocDo", 9999, function() cam.CFrame = CFrame.new(eye) * CFrame.Angles(0, a * math.pi / 2, 0) end)
		task.wait(0.5)
		for _ = 1, 40 do
			ft[#ft + 1] = R.RenderStepped:Wait()
			cpu[#cpu + 1], gpu[#gpu + 1] = S.RenderCPUFrameTime, S.RenderGPUFrameTime
		end
		draw, tri, shadow = math.max(draw, S.SceneDrawcallCount), math.max(tri, S.SceneTriangleCount), math.max(shadow, S.ShadowsDrawcallCount)
		R:UnbindFromRenderStep("DoTocDo")
	end
	local function mid(t, k) table.sort(t) return t[math.ceil(#t * k)] * 1000 end
	local n = 0
	for _, d in workspace.DBBBamboo:GetDescendants() do if d:IsA("BasePart") then n += 1 end end
	out[#out + 1] = ("%s @%d,%d: khung %.1f, 5%% chậm %.1f ms | CPU vẽ %.1f, GPU %.1f ms | %d lệnh, %dk tam giác, bóng %d | rừng %d khối"):format(id, eye.X, eye.Z, mid(ft, 0.5), mid(ft, 0.95), mid(cpu, 0.5), mid(gpu, 0.5), draw, tri // 1000, shadow, n)
end
return table.concat(out, "\n") .. ("\nbộ nhớ %d MB | màn %s"):format(S:GetTotalMemoryUsageMb(), tostring(cam.ViewportSize))
