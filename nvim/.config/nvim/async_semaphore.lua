local async = vim.async
local uv = vim.uv

local start = uv.hrtime()
local function now()
	return ("%4dms"):format((uv.hrtime() - start) / 1e6)
end

local LIMIT = 2 -- at most this many jobs at once
local JOBS = 6

return async.run(function()
	local limit = async.semaphore(LIMIT)
	local running, peak = 0, 0
	local tasks = {}

	for i = 1, JOBS do
		tasks[i] = async.run(function()
			print(now() .. "  job " .. i .. " queued")
			return limit:with(function()
				running = running + 1
				peak = math.max(peak, running)
				print(
					now()
						.. "  job "
						.. i
						.. " START  (running: "
						.. running
						.. ")"
				)
				async.sleep(200 + i * 20) -- the "work": a timer, a file read, a git call...
				running = running - 1
				print(now() .. "  job " .. i .. " end")
				return i * i
			end)
		end)
	end

	-- Collect the results in the order the jobs finish.
	local results = {}
	for task in async.iter(tasks) do
		results[#results + 1] = async.await(task)
	end

	print(
		("%s  all done: %d jobs, never more than %d at once"):format(
			now(),
			JOBS,
			peak
		)
	)
	return results
end)
