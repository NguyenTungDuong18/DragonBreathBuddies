-- lune run art/vfx/dump.luau <file json>  -> in JSON các mảnh ghép theo từng thời điểm, lấy đúng từ Choreo.luau
-- việc: { kind = "tornado"|"breath", times = {...}, ... }. Hơi thở được mô phỏng 60 khung/giây để có lịch sử miệng.
local Choreo = require("../../src/client/Vfx/Choreo")
local serde = require("@lune/serde")
local process = require("@lune/process")
local fs = require("@lune/fs")
local a = serde.decode("json", fs.readFile(process.args[1]))
local list: { any } = {}
local function round(v)
	return if type(v) == "number" then math.round(v * 1e4) / 1e4 else v
end
local function put(...)
	local row = { "p", ... }
	for i, v in row do
		row[i] = round(v)
	end
	table.insert(list, row)
end
local function skin(slot, mesh, x, y, z, size, tr, r, g, b, n)
	local bones = table.create(n * 12)
	for i = 1, n * 12 do
		bones[i] = round(Choreo.bones[i])
	end
	table.insert(list, { "s", slot, mesh, size, tr, r, g, b, bones })
end
local function mouthAt(job, t)
	local w = job.wave or 0
	return {
		x = job.m.x + w * math.sin(4.2 * t),
		y = job.m.y + 0.5 * w * math.sin(2.9 * t),
		z = job.m.z,
	}, {
		x = job.d.x,
		y = job.d.y + 3.2 * w * math.sin(4.2 * t + 0.4),
		z = job.d.z + 2 * w * math.cos(3.4 * t),
	}
end
local out = {}
for _, job in a do
	local frames = {}
	if job.kind == "breath" then
		local breath = Choreo.newBreath(job)
		local clock = 0
		for _, t in job.times do
			while clock + 1 / 60 < t do
				clock += 1 / 60
				local m, d = mouthAt(job, clock)
				breath.step(clock, m, d, function() end, function() end)
			end
			clock = t
			list = {}
			local m, d = mouthAt(job, t)
			breath.step(t, m, d, put :: any, skin :: any)
			table.insert(frames, list)
		end
	else
		for _, t in job.times do
			list = {}
			Choreo.tornado(t, job, put :: any, skin :: any)
			table.insert(frames, list)
		end
	end
	table.insert(out, frames)
end
fs.writeFile(process.args[2], serde.encode("json", out))
