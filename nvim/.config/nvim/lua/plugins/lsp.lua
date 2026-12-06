return {
	group = "lsp",
	event = { "BufReadPost", "BufNewFile", "LspAttach" },
	order = 50,
	{ -- tiny-inline-diagnostic.nvim
		"rachartier/tiny-inline-diagnostic.nvim",
		opts = {
			preset = "modern",
			-- Make diagnostic background transparent
			transparent_bg = false,
			-- Make cursorline background transparent for diagnostics
			transparent_cursorline = true,
		},
	},
	{ -- wtf.nvim: lsp-helper with AI
		"piersolenski/wtf.nvim",
		deps = { "nvim-lua/plenary.nvim", "MunifTanjim/nui.nvim" },
		cmd = { "Wtf" },
		opts = {},
		keys = {
			{
				"<leader>Wd",
				mode = { "n", "x" },
				function()
					require("wtf").diagnose()
				end,
				desc = "Debug diagnostic with AI",
			},
			{
				"<leader>Wf",
				mode = { "n", "x" },
				function()
					require("wtf").fix()
				end,
				desc = "Fix diagnostic with AI",
			},
			{
				mode = { "n" },
				"<leader>Ws",
				function()
					require("wtf").search()
				end,
				desc = "Search diagnostic with Google",
			},
			{
				mode = { "n" },
				"<leader>Wp",
				function()
					require("wtf").pick_provider()
				end,
				desc = "Pick provider",
			},
			{
				mode = { "n" },
				"<leader>Wh",
				function()
					require("wtf").history()
				end,
				desc = "Populate the quickfix list with previous chat history",
			},
			{
				mode = { "n" },
				"<leader>Wg",
				function()
					require("wtf").grep_history()
				end,
				desc = "Grep previous chat history with Telescope",
			},
			{
				"<leader>Wy",
				mode = { "n", "x" },
				function()
					require("wtf").yank()
				end,
				desc = "Yank diagnostic to clipboard",
			},
		},
	},
	{ -- navic.nvim: show code context in winbar and statusline
		"smiteshp/nvim-navic",
		opts = {
			highlight = true,
			lsp = {
				auto_attach = true,
				-- priority order for attaching LSP servers
				-- to the current buffer
				preference = { "html", "templ" },
			},
			separator = " 󰁔 ",
		},
		after = function() -- clients attached before it loaded
			local clients =
				vim.lsp.get_clients({ method = "textDocument/documentSymbol" })
			for _, client in ipairs(clients) do
				for buf in pairs(client.attached_buffers) do
					require("nvim-navic").attach(client, buf)
				end
			end
		end,
	},
	{ -- rust: rustacenvim
		"mrcjkb/rustaceanvim",
		ft = "rust",
		-- To avoid being surprised by breaking changes,
		-- I recommend you set a version range
		version = vim.version.range("^9"),
		init = function()
			vim.g.rustaceanvim = {
				server = {
					on_attach = function(_, bufnr)
						vim.keymap.set("n", "<leader>a", function()
							vim.cmd.RustLsp("codeAction")
						end, {
							silent = true,
							buffer = bufnr,
							desc = "Rust code actions",
						})
						vim.keymap.set("n", "K", function()
							vim.cmd.RustLsp({ "hover", "actions" })
						end, {
							silent = true,
							buffer = bufnr,
							desc = "Rust hover actions",
						})
					end,
				},
			}
		end,
	},
	{ -- zig: zig-analyzer.nvim
		"jinzhongjia/zig-analyzer.nvim",
		ft = "zig",
		config = function()
			require("zig-analyzer").setup({})
		end,
	},
}
