local keys = require("configs.keys")

return {
	{ -- nvim-dap: Debug Adapter Protocol client implementation for Neovim
		"mfussenegger/nvim-dap",
		version = "b516f20b",
		cmd = { "DapNew", "DapToggleBreakpoint" },
		keys = keys.spec("nvim-dap"), -- configs/keymaps/plugins.lua
	},

	{ -- nvim-dap-view: A simple UI for nvim-dap
		"igorlfs/nvim-dap-view",
		deps = { "mfussenegger/nvim-dap" },
		version = vim.version.range("1.*"),
		cmd = {
			"DapViewJump",
			"DapViewToggle",
			"DapViewWatch",
		},
		config = function()
			-- nvim-dap-view setup
			require("dap-view").setup({
				auto_toggle = true,
				winbar = {
					controls = {
						enabled = true,
					},
				},
				windows = {
					size = 0.4,
					position = "right",
				},
				virtual_text = {
					enabled = true,
				},
				keymaps = {
					base = {
						next_view = "<Tab>",
						prev_view = "<S-Tab>",
					},
				},
			})
		end,
	},
}
