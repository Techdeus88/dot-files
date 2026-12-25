vim.g.start = vim.uv.hrtime()
if vim.fn.has("nvim-0.12") == 0 then
	print("TECHDEUS IDE requires Neovim >= 0.12 (vim.pack)")
else
	vim.loader.enable() -- Enable Neovim's built-in bytecode cache
	if vim.env.PROF or vim.env.NVIM_PROFILE == "1" then
		vim.cmd.packadd("snacks.nvim")
		local Snacks = require("snacks")
		_G.dd = function(...)
			Snacks.debug.inspect(...)
		end
		_G.bt = function()
			Snacks.debug.backtrace()
		end
		---@diagnostic disable-next-line: duplicate-set-field
		vim._print = function(_, ...)
			_G.dd(...)
		end
		Snacks.profiler.startup({
			ui = { event = "UIEnter" }, -- stop after this event
		})
	end
	-- Deprecations: no messages, but still listed in :checkhealth vim.deprecated
	local deprecate = vim.deprecate
	vim.deprecate = function(...)
		local echo, notify = vim._truncated_echo_once, vim.notify_once
		vim._truncated_echo_once = function()
			return false
		end
		vim.notify_once = function()
			return false
		end
		pcall(deprecate, ...)
		vim._truncated_echo_once, vim.notify_once = echo, notify
	end

	require("core") -- Start your engines...Go!
end
