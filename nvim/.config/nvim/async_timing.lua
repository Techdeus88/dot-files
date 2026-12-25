local async = vim.async
local uv = vim.uv

--- ms since `start` (a uv.hrtime() value), with one decimal.
local function since(start)
	return ("%.1fms"):format((uv.hrtime() - start) / 1e6)
end

--- Run `fn` as a task, and print how long it took once it and its children are done.
local function timed(name, fn, ...)
	local start = uv.hrtime()
	local task = async.run(name, fn, ...)
	task:on_complete(function(err)
		print(
			("[%s] %s in %s"):format(
				name,
				err and ("failed: " .. tostring(err)) or "done",
				since(start)
			)
		)
	end)
	return task
end

return timed("main", function()
	-- 1. Time one step inside a task.
	local t = uv.hrtime()
	local err, stat = async.await(2, uv.fs_stat, vim.fn.stdpath("config"))
	print("fs_stat took " .. since(t), err or stat.type)

	-- 2. Time child tasks: each one reports itself.
	local a = timed("sleep 300", function()
		async.sleep(300)
	end)
	local b = timed("sleep 100", function()
		async.sleep(100)
	end)
	local c = timed("git --version", function()
		local r = async.await(
			3,
			vim.system,
			{ "git", "--version" },
			{ text = true }
		)
		return vim.trim(r.stdout)
	end)
	async.await(a)
	async.await(b)
	return async.await(c)
end)
