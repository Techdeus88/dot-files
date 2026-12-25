return {
	{ -- live-preview: for a browser use inside neovim
		"brianhuster/live-preview.nvim",
		cmd = { "LivePreview" },
		deps = {
			"folke/snacks.nvim",
		},
		config = function()
			require("livepreview.config").set({
				port = 2482,
				browser = "default",
				dynamic_root = false,
				sync_scroll = true,
				picker = "",
				address = "127.0.0.1",
			})
		end,
	},
}
