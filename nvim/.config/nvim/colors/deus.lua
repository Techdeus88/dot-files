local cs = require("configs.colorscheme")

-- Create autocommand to apply overrides whenever deus is loaded
vim.api.nvim_create_autocmd("ColorScheme", {
	group = vim.api.nvim_create_augroup("DeusOverrides", { clear = true }),
	pattern = "deus",
	callback = function()
		vim.cmd("highlight clear")
		if vim.fn.exists("syntax_on") then
			vim.cmd("syntax reset")
		end

		cs.apply_custom_highlights()
		cs.set_scheme("deus")
		vim.g.colors_name = "deus"
	end,
})
