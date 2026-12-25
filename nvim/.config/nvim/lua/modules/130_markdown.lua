return {
	{ -- Render markdown (all .md, .txt files)
		"MeanderingProgrammer/render-markdown.nvim",
		ft = { "markdown", "obsidian" },
		opts = {
			render_modes = true,
			restart_highlighter = false,
			sign = { enabled = false },
			pipe_table = { border_enabled = false },
			-- Keep the cursor row rendered so text never shifts or resizes
			-- under the cursor. Toggle raw view with :RenderMarkdown toggle
			anti_conceal = { enabled = false },
			win_options = {
				-- Native conceal: also keep markup hidden on the cursor line
				concealcursor = { rendered = "nvic" },
			},
			heading = {
				sign = false,
				icons = {
					"█ ",
					"██ ",
					"███ ",
					"████ ",
					"█████ ",
					"██████ ",
					"███████ ",
				},
				width = "block",
				right_pad = 1,
				border_prefix = false,
				border = false,
			},
			bullet = {
				enabled = true,
				icons = { "•" },
				highlight = "DiagnosticInfo",
			},
			code = { border = "thin" },
			checkbox = {
				enabled = true,
				bullet = true,
				unchecked = { icon = "󱍫 ", highlight = "DiagnosticInfo" },
				checked = { icon = "󱍧 ", highlight = "DiagnosticOk" },
				custom = {
					in_progress = {
						raw = "[~]",
						rendered = "󱍬 ",
						highlight = "DiagnosticInfo",
					},
					wont_do = {
						raw = "[>]",
						rendered = "󱍮 ",
						highlight = "DiagnosticError",
					},
					waiting = {
						raw = "[!]",
						rendered = "󱍥 ",
						highlight = "DiagnosticWarn",
					},
				},
			},
		},
	},
	{ -- Render markdown in the browser
		"iamcco/markdown-preview.nvim",
		cond = not vim.g.vscode,
		ft = { "markdown", "obsidian" },
		build = function()
			vim.fn["mkdp#util#install"]()
		end,
	},
}
