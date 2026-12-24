--!strict
-- DragonFactory: tạo rồng đúng giai đoạn. Không bao giờ lỗi: thiếu model thì trả về rồng tạm.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local OptionalModules = require(script.Parent.OptionalModules)
local Placeholders = require(script.Parent.Placeholders)
local ScaledDragon = require(script.Parent.Rider.ScaledDragon)

local DragonFactory = {}

export type Look = "Baby" | "Youth" | "Adult"

local animators: { [string]: any } = {}
local speciesLook: any = nil -- màu và phụ kiện theo loài, có thể chưa có
local ready = false
local meshData = ReplicatedStorage:WaitForChild("DBB"):WaitForChild("MeshData")
local LOWER: { [string]: string } = { High = "Medium", Medium = "Light", Light = "Light" }
local ADULT_SCALE = 1.9 -- rồng Thiếu niên phóng to, chỉ dùng khi thiếu model Trưởng thành

-- Nạp module, có yield. Gọi một lần lúc vào game.
function DragonFactory.load(root: Instance)
	animators.Baby = OptionalModules.load(root, "DragonAnimator", "new")
	animators.Youth = OptionalModules.load(root, "YouthAnimator", "new")
	if root:FindFirstChild("AdultAnimator") then
		animators.Adult = OptionalModules.load(root, "AdultAnimator", "new")
	end
	local species = root:FindFirstChild("Species")
	if species and species:FindFirstChild("SpeciesLook") then
		speciesLook = OptionalModules.load(species, "SpeciesLook", "of")
	end
	ready = true
end

function DragonFactory.isReady(): boolean
	return ready
end

function DragonFactory.lookOf(stage: string?): Look
	return if stage == "Adult" then "Adult" elseif stage == "Youth" then "Youth" else "Baby"
end

function DragonFactory.lowerQuality(quality: string): string
	return LOWER[quality] or "Light"
end

local function tryNew(element: string, look: string, parent: Instance, quality: string, colors: any): any
	local animator = animators[look]
	-- Animator chờ dữ liệu mesh vô hạn, nên kiểm tra trước: hệ nào chưa có model thì dùng rồng tạm
	local meshName = "Dragon" .. look .. element
	if not animator or not meshData:FindFirstChild(meshName) then
		return nil
	end
	local ok, result = pcall(animator.new, element, parent, quality, colors)
	if ok and result then
		return result
	end
	warn(`[DBB] Không dựng được rồng {look} {element}: {result}`)
	return nil
end

-- Có thể yield vài khung hình trong lúc dựng mesh. speciesId (vd "FireRare") để tô đúng màu loài.
function DragonFactory.new(element: string, look: Look, parent: Instance, quality: string, speciesId: string?): any
	local colors: any = nil
	if speciesLook and speciesId then
		local ok, result = pcall(speciesLook.of, speciesId, look)
		if ok then
			colors = result
		else
			warn("[DBB] Không lấy được màu loài: " .. tostring(result))
		end
	end
	local dragon = tryNew(element, look, parent, quality, colors)
	if not dragon and look == "Adult" then
		local youth = tryNew(element, "Youth", parent, quality, colors)
		if youth and youth.world then
			dragon = ScaledDragon.wrap(youth, ADULT_SCALE)
		else
			dragon = youth
		end
	end
	if dragon then
		return dragon
	end
	warn(`[DBB] Thiếu model Dragon{look}{element}, dùng rồng tạm`)
	return Placeholders.newDragon(element, parent, look)
end

function DragonFactory.placeholder(element: string, look: Look, parent: Instance): any
	return Placeholders.newDragon(element, parent, look)
end

-- Phụ kiện theo loài (vòng, dải lụa...). nil nếu không có.
function DragonFactory.dress(dragon: any, look: Look, speciesId: string?): any
	if not speciesLook or not speciesId or type(speciesLook.dress) ~= "function" then
		return nil
	end
	local ok, result = pcall(speciesLook.dress, dragon, speciesId, look)
	if not ok then
		warn("[DBB] Không gắn được phụ kiện: " .. tostring(result))
		return nil
	end
	return result
end

-- Gọi hàm có thể không tồn tại (rồng bé không có SetFlight, SetRidden...)
function DragonFactory.try(dragon: any, method: string, ...: any)
	local fn = dragon[method]
	if type(fn) == "function" then
		(fn :: any)(dragon, ...)
	end
end

function DragonFactory.modelOf(dragon: any): Model?
	local model: any = dragon.model
	if typeof(model) ~= "Instance" then
		return nil
	end
	local instance = model :: Instance
	return if instance:IsA("Model") then instance else nil
end

-- fade 0..1: làm mờ cả con rồng; outline = false thì ẩn lớp viền. Không cần dựng lại
function DragonFactory.setFade(dragon: any, fade: number, outline: boolean)
	local model = DragonFactory.modelOf(dragon)
	if model then
		for _, item in model:GetChildren() do
			if item:IsA("BasePart") then
				local isOutline = string.find(string.lower(item.Name), "outline", 1, true) ~= nil
				item.LocalTransparencyModifier = if isOutline and (not outline or fade > 0.02) then 1 else fade
			end
		end
	end
end

return DragonFactory
