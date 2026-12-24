-- In số liệu quỹ đạo màn lên/xuống rồng (trước/sau): tools/lune.exe run tests/ride_numbers.luau
local Trace = require("./ride_trace")
for _, kind in { "Youth", "Adult" } do
	for _, mode in { "mount", "dismount" } do
		for _, fps in { 60, 144, 30 } do
			local r = Trace.report(kind, fps, mode)
			print(string.format("%-6s %-9s %3s fps | thân a=%6.0f @%.2f | root a=%6.0f @%.2f | rồng a=%6.0f @%.2f | xoay %6.0f @%.2f | khớp %6.0f %s @%.2f", kind, mode, tostring(fps), r.accel, r.accelAt, r.rootAccel, r.rootAt, r.dragonAccel, r.dragonAt, r.spin, r.spinAt, r.joint, r.jointName, r.jointAt))
		end
		local a, b = Trace.record(kind, 144, mode), Trace.record(kind, 20, mode)
		local c = Trace.record(kind, "jitter", mode)
		local d1, w1 = Trace.deviation(a, b, "frame")
		local d2, w2 = Trace.deviation(a, c, "frame")
		print(string.format("   lệch thân 144 vs 20: %.3f @%.2f ; 144 vs jitter: %.3f @%.2f", d1, w1, d2, w2))
	end
end
