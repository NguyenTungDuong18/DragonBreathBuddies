--!strict
-- Skills: 8 chiêu theo hệ. Số (tốc độ, tầm, bán kính, thời gian) đọc từ Config.Skills, không chép lại ở đây.
--   Skills.play(skill, ctx) -> { Stop }   ctx = { origin, aim, getMouth, getTargets, element, quality, reduced, mine, seed }
--   Skills.preload(element, quality)       dựng ngầm mesh của hệ, gọi lúc vào game hoặc đổi hệ
-- Mỗi chiêu có ba nhịp: tụ, tung, tan. Hình nằm ở Skill/{Fire,Wind,Ice,Storm}.luau, khung chung ở Skill/Kit.luau.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Common = require(script.Parent.Common)
local Kit = require(script.Parent.Skill.Kit)

local Skills = {}

export type Handle = Kit.Handle
export type Ctx = Kit.Ctx

type Def = { element: string, meshes: { string }, start: (scene: Kit.Scene, params: { [string]: number }) -> (number) -> boolean }
local registry: { [string]: Def } = {}
for _, name in { "Fire", "Wind", "Ice", "Storm" } do
	local ok, list = pcall(function()
		return require((script.Parent.Skill :: any)[name]) :: { [string]: Def }
	end)
	if ok then
		for id, def in list do
			registry[id] = def
		end
	else
		warn("[Vfx] không nạp được chiêu hệ " .. name .. ": " .. tostring(list))
	end
end

local idle: Handle = { Stop = function() end } :: any

local function balance(): { [string]: { [string]: any } }?
	local config = ReplicatedStorage:FindFirstChild("DBB") and ReplicatedStorage.DBB:FindFirstChild("Config")
	if not config then
		return nil
	end
	local ok, loaded = pcall(require, config)
	return if ok then (loaded :: any).Skills else nil
end

function Skills.play(skill: string, ctx: Ctx): Handle
	local def = registry[skill]
	local table_ = balance()
	local row = table_ and table_[skill]
	if not def or not row then
		warn("[Vfx] chiêu lạ hoặc chưa có số: " .. tostring(skill))
		return idle
	end
	local quality = ctx.quality
	if not ctx.mine and quality == "High" then
		quality = "Medium" -- chiêu của người khác nhẹ hơn một bậc
	end
	local own: Ctx = table.clone(ctx)
	own.element, own.quality = def.element, quality
	local ok, handle = pcall(Kit.run, own, {
		meshes = def.meshes,
		start = function(scene)
			return def.start(scene, row :: any)
		end,
	}, nil)
	if not ok then
		warn("[Vfx] chiêu " .. skill .. " lỗi: " .. tostring(handle))
		return idle
	end
	return handle
end

function Skills.preload(element: string, _quality: string?)
	local names: { string } = {}
	for _, def in registry do
		if def.element == element then
			for _, mesh in def.meshes do
				table.insert(names, mesh)
			end
		end
	end
	Common.need(names)
end

return Skills
