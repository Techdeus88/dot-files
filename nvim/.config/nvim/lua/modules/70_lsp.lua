local keys = require("configs.keys")

return {
	{ -- tiny-inline-diagnostic.nvim
		"rachartier/tiny-inline-diagnostic.nvim",
		event = "LspAttach",
		opts = {
			preset = "modern",
			-- Make diagnostic background transparent
			transparent_bg = false,
			-- Make cursorline background transparent for diagnostics
			transparent_cursorline = true,
			-- Wrapped prose: messages become virtual lines that shift the text.
			-- Signs + underline still show; read messages with `<Leader>xd`
			disabled_ft = { "markdown", "obsidian" },
			-- Hints (where "unused" lives) get no inline message
			options = {
				severity = {
					vim.diagnostic.severity.ERROR,
					vim.diagnostic.severity.WARN,
					vim.diagnostic.severity.INFO,
				},
			},
		},
	},
	{ -- wtf.nvim: lsp-helper with AI
		"piersolenski/wtf.nvim",
		deps = { "nvim-lua/plenary.nvim", "MunifTanjim/nui.nvim" },
		cmd = { "Wtf" },
		opts = {},
		keys = keys.spec("wtf.nvim"), -- configs/keymaps/plugins.lua
	},
	{ -- navic.nvim: show code context in winbar and statusline
		"smiteshp/nvim-navic",
		event = { "BufReadPre", "BufNewFile" },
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
			local rust_analyzer = "/opt/homebrew/bin/rust-analyzer"
			vim.g.rustaceanvim = {
				server = {
					-- rustup's proxy crashes when its rust-analyzer component is missing
					cmd = vim.fn.executable(rust_analyzer) == 1 and {
						rust_analyzer,
					} or nil,
					on_attach = function(_, bufnr)
						keys.attach("rustaceanvim", bufnr) -- configs/keymaps/plugins.lua
					end,
				},
			}
		end,
	},
	{ "b0o/schemastore.nvim", event = { "LspAttach" }, ft = { "json", "yaml" } },
}
