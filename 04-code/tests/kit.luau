-- kit: đồ dùng chung cho test: đếm kết quả, so sánh, và một bộ lập lịch với đồng hồ ảo.
local kit = { passed = 0, failed = 0 }

function kit.test(name: string, body: () -> ())
	local ok, err = pcall(body)
	if ok then
		kit.passed += 1
		print("  OK   " .. name)
	else
		kit.failed += 1
		print("  LỖI  " .. name .. " -> " .. tostring(err))
	end
end

function kit.eq(actual: any, expected: any, label: string?)
	if actual ~= expected then
		error(`{label or ""} mong đợi {expected}, nhận {actual}`, 2)
	end
end

function kit.near(actual: number, expected: number, tolerance: number?)
	if math.abs(actual - expected) > (tolerance or 1e-6) then
		error(`mong đợi {expected}, nhận {actual}`, 2)
	end
end

-- Lập lịch: spawn chạy ngay, wait nhường chỗ, run(giây) tua đồng hồ. Không phải chờ thật.
function kit.scheduler()
	local s = { clock = 1000000, queue = {} :: { any }, errors = {} :: { string } }
	local function resume(thread: thread)
		local ok, err = coroutine.resume(thread)
		if not ok then
			table.insert(s.errors, tostring(err))
		end
	end
	function s.now(): number
		return s.clock
	end
	function s.spawn(job: () -> ())
		resume(coroutine.create(job))
	end
	function s.wait(seconds: number)
		table.insert(s.queue, { at = s.clock + seconds, thread = coroutine.running() })
		coroutine.yield()
	end
	function s.run(seconds: number, each: (() -> ())?)
		local goal = s.clock + seconds
		while s.clock < goal do
			s.clock = math.min(goal, s.clock + 0.1)
			for i = #s.queue, 1, -1 do
				if s.queue[i].at <= s.clock + 1e-9 then
					resume(table.remove(s.queue, i).thread)
				end
			end
			if each then
				each()
			end
		end
	end
	return s
end

function kit.finish(title: string)
	print(`\nKết quả {title}: {kit.passed} đạt, {kit.failed} lỗi`)
	if kit.failed > 0 then
		error("Có test lỗi")
	end
end

return kit
