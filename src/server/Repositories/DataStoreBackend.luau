--!strict
-- DataStoreBackend: nơi duy nhất gọi DataStoreService. Test thay file này bằng một kho giả.
local DataStoreService = game:GetService("DataStoreService")

local DataStoreBackend = {}

export type Backend = {
	-- Đọc-sửa-ghi một khóa. transform trả về nil nghĩa là không ghi. Báo lỗi bằng error().
	update: (key: string, transform: (old: any) -> any) -> (),
}

local STORE_NAME = "DBBProfiles_v1"

-- nil nếu game chưa đăng lên Roblox: khi đó không có kho nào để lưu
function DataStoreBackend.new(): Backend?
	if game.GameId == 0 or game.PlaceId == 0 then
		return nil
	end
	local ok, store = pcall(function(): any
		return DataStoreService:GetDataStore(STORE_NAME)
	end)
	if not ok then
		return nil
	end
	return {
		update = function(key: string, transform: (old: any) -> any)
			store:UpdateAsync(key, transform)
		end,
	}
end

return DataStoreBackend
