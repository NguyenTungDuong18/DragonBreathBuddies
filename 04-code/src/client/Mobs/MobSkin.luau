--!strict
-- MobSkin: ảnh da quái (màu, phát sáng) cho MeshPart. Mẫu đặt sẵn trong World/Skins/<tên>.model.json vì script của game
-- không được đọc hay ghi ColorMap lúc chạy; mọi mã ảnh chép thêm vào thuộc tính Maps (cách nhau dấu cách) để nạp trước.
-- Ảnh không tải được thì con quái giữ màu đỉnh. Ảnh do art/mobs/build_mobs.py xuất.
local MobSkin = {}
local made: { [string]: SurfaceAppearance | false } = {}
local busy = false

-- Chờ ảnh về máy rồi mới trả mẫu; nil khi mẫu chưa có mã hoặc ảnh không tải được.
function MobSkin.uploaded(template: Instance?): SurfaceAppearance?
	local list: { any } = {}
	for uri in string.gmatch(if template then (template:GetAttribute("Maps") :: string?) or "" else "", "%S+") do
		local label = Instance.new("ImageLabel") -- PreloadAsync với chuỗi luôn báo hỏng, phải qua ImageLabel
		label.Image = uri
		table.insert(list, label)
	end
	if #list == 0 then
		return nil
	end
	local ok = true
	game:GetService("ContentProvider"):PreloadAsync(list, function(_, status)
		ok = ok and status == Enum.AssetFetchStatus.Success
	end)
	return if ok then template :: SurfaceAppearance else nil
end

-- Bản mới của SurfaceAppearance cho một MeshPart. Hàm này chờ tới khi ảnh sẵn sàng, nên gọi trong task.spawn.
-- Đổi được lúc chạy: Color (nhuộm, chỉ làm tối), EmissiveStrength, EmissiveTint.
function MobSkin.get(name: string): SurfaceAppearance?
	while busy and made[name] == nil do
		task.wait()
	end
	if made[name] == nil then
		busy = true
		local ok, look = pcall(function(): any
			return MobSkin.uploaded((script :: any).Parent.Parent.World.Skins[name])
		end)
		busy = false
		if not (ok and look) then
			warn("[DBB] MobSkin: không có ảnh " .. name .. ", dùng màu đỉnh: " .. tostring(look))
		end
		made[name] = if ok and look then look else false
	end
	local first = made[name]
	return if first then first:Clone() else nil
end

return MobSkin
