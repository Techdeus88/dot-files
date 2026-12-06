vim.g.start = vim.uv.hrtime()
if vim.fn.has("nvim-0.12") == 1 then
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
	require("core") -- Start your engines...Go!
else
	print("TECHDEUS IDE requires Neovim >= 0.12 (vim.pack)")
end
