--!strict
-- FusionFallback: chiêu hợp hơi tạm cho 5 công thức chưa có hiệu ứng riêng (tới Mốc 5).
-- Hai dải bóng của hai nguyên tố xoắn vào nhau bay lên, nhuộm đúng màu hai con rồng.
local Workspace = game:GetService("Workspace")

local Bursts = require(script.Parent.Bursts)
local Palette = require(script.Parent.Palette)

local FusionFallback = {}

export type Options = { from: { Vector3 }, elements: { string }, scale: number, reduced: boolean }
type Playing = {
	t: number,
	center: Vector3,
	options: Options,
	model: Model,
	orbs: { Part },
	strands: { { Part } },
	core: { Part },
	burst: boolean,
	ended: boolean,
}
local playing: { Playing } = {}

local GATHER, FINISH, TOTAL = 0.35, 3, 3.7
local HEIGHT = 26

local function ease(a: number, b: number, t: number): number
	local u = math.clamp((t - a) / (b - a), 0, 1)
	return u * u * (3 - 2 * u)
end

function FusionFallback.play(position: Vector3, options: Options)
	local model = Instance.new("Model")
	model.Name = "HopHoiTam"
	local entry: Playing =
		{ t = 0, center = position, options = options, model = model, orbs = {}, strands = {}, core = {}, burst = false, ended = false }
	local balls = if options.reduced then 7 else 13
	for i = 1, 2 do
		local colors = Palette.of(options.elements[i])
		local function ball(size: number, color: Color3): Part
			local p = Bursts.block("Bong", Vector3.one * size, color)
			p.Shape = Enum.PartType.Ball
			p.Anchored = true
			p.Transparency = 1
			p.Parent = model
			return p
		end
		entry.orbs[i] = ball(3 * options.scale, colors.light)
		local strand: { Part } = {}
		for k = 1, balls do
			strand[k] = ball(1, if k % 3 == 0 then colors.light elseif k % 3 == 1 then colors.mid else colors.dark)
		end
		entry.strands[i] = strand
	end
	local a, b = Palette.of(options.elements[1]), Palette.of(options.elements[2])
	for k = 1, 5 do
		local disc = Bursts.block("Loi", Vector3.one, a.core:Lerp(b.core, k / 5))
		disc.Shape = Enum.PartType.Cylinder
		disc.Anchored = true
		disc.Transparency = 1
		disc.Parent = model
		entry.core[k] = disc
	end
	model.Parent = Workspace
	table.insert(playing, entry)
end

local function stepOne(entry: Playing)
	local t, center, options = entry.t, entry.center, entry.options
	local scale = options.scale
	if t < GATHER then
		for i, orb in entry.orbs do
			local u = ease(0, GATHER, t)
			local from = options.from[i] or center + Vector3.new(0, 5, 0)
			local swing = Vector3.new(0, math.sin(u * math.pi) * 5, 0)
			orb.CFrame = CFrame.new(from:Lerp(center + Vector3.new(0, 3, 0), u) + swing)
			orb.Transparency = 0
		end
		return
	end
	if not entry.burst then
		entry.burst = true
		local a, b = Palette.of(options.elements[1]), Palette.of(options.elements[2])
		for _, orb in entry.orbs do
			orb.Transparency = 1
		end
		Bursts.ring(center + Vector3.new(0, 0.4, 0), a.light, 17 * scale, 0.6)
		Bursts.ring(center + Vector3.new(0, 0.7, 0), b.light, 12 * scale, 0.8)
		if not options.reduced then
			Bursts.shards(center + Vector3.new(0, 2, 0), { a.mid, b.mid, a.light, b.light }, 12, 20)
		end
	end
	local grow = ease(GATHER, 0.9, t)
	local out = ease(FINISH, TOTAL, t)
	for i, strand in entry.strands do
		for k, ball in strand do
			-- Bóng chạy liên tục từ chân lên đỉnh rồi quay lại
			local u = (k / #strand + t * 0.45) % 1
			local angle = u * math.pi * 5 + t * 5 + (i - 1) * math.pi
			local radius = (3.5 + 5.5 * u) * scale * grow * (1 + out * 1.6)
			local size = (1.2 + 2.6 * math.sin(math.pi * math.min(1, u * 1.05))) * scale * grow * (1 - out)
			ball.Size = Vector3.one * math.max(0.05, size)
			ball.CFrame = CFrame.new(center + Vector3.new(math.cos(angle) * radius, u * HEIGHT * scale * grow, math.sin(angle) * radius))
			ball.Transparency = if u > 0.92 or u < 0.04 then 0.6 else 0
		end
	end
	for k, disc in entry.core do
		local width = (3 + k * 1.3 + math.sin(t * 9 + k) * 0.5) * scale * grow * (1 - out)
		disc.Size = Vector3.new(HEIGHT / 5 * scale * grow * 0.9 + 0.05, math.max(0.05, width), math.max(0.05, width))
		disc.CFrame = CFrame.new(center + Vector3.new(0, (k - 0.5) * HEIGHT / 5 * scale * grow, 0))
			* CFrame.Angles(0, t * 3, math.pi / 2 + math.sin(t * 4 + k) * 0.12)
		disc.Transparency = 0.45 + out * 0.55
	end
	if out > 0 and not entry.ended then
		entry.ended = true
		Bursts.sparkle(center + Vector3.new(0, HEIGHT * 0.5 * scale, 0), Palette.of(options.elements[2]).light, if options.reduced then 12 else 50, 40)
	end
end

-- Gọi mỗi khung hình từ vòng lặp chính
function FusionFallback.step(dt: number)
	for i = #playing, 1, -1 do
		local entry = playing[i]
		entry.t += dt
		if entry.t >= TOTAL then
			entry.model:Destroy()
			table.remove(playing, i)
		else
			stepOne(entry)
		end
	end
end

return FusionFallback
