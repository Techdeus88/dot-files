local M = {}

M.init = function()
	local pep_path = vim.fn.stdpath("data") .. "/site/pack/core/opt/pep.nvim"
	local pep_repo = "https://github.com/Techdeus88/pep.nvim"

	if not vim.uv.fs_stat(pep_path) then
		local out = vim.fn.system({
			"git",
			"clone",
			"--filter=blob:none",
			pep_repo,
			pep_path,
		})
		if vim.v.shell_error ~= 0 then
			vim.api.nvim_echo({
				{ "Failed to clone pep.nvim:\n", "ErrorMsg" },
				{ out, "WarningMsg" },
				{ "\nPress any key to exit..." },
			}, true, {})
			vim.fn.getchar()
			vim.cmd.cquit()
		end
	end
	vim.opt.rtp:prepend(pep_path)
end

M.load = function()
	local funcs = require("configs.funcs")
	local pep = require("pep")

	pep.setup({
		addons = { ui = { size = 50, numbers = true } },
		colorscheme = funcs.get_colorscheme(),
		confirm = false,
		debug = false,
		defer = true,
		disable_runtime = { "gzip", "tarPlugin", "zip", "tutor" },
		specs = { import = { "modules" } },
		start_time = vim.g.start,
	})
end

return M
