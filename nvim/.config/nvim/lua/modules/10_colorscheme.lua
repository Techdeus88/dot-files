local cs = require("configs.colorscheme")
local colorscheme = cs.current_scheme()

return {
	{ -- colorscheme: komau
		"ntk148v/komau.vim",
		name = "komau",
		load = "now",
		cond = colorscheme == "komau",
		config = function()
			require("komau").setup({
				style = "auto", -- "dark" | "light" | "auto" (uses &background)
				transparent = false,
				dim_inactive = true,
				terminal_colors = true,
				styles = {
					comments = { italic = true },
					keywords = { bold = true },
				},
				integrations = {
					treesitter = true,
					lsp = true,
					telescope = false,
					cmp = true,
					gitsigns = true,
					which_key = true,
					indent_blankline = false,
					mini = true,
					statusline = { lightline = false, lualine = false },
				},
				overrides = {
					Normal = { fg = "#f5eee6", bg = "#222222" },
				},
				templates = {
					function(colors, highlights)
						return {
							FloatBorder = {
								fg = colors.accent,
								bg = colors.float_bg,
							},
						}
					end,
				},
			})

			vim.cmd.colorscheme("komau")
		end,
	},

	{ -- colorscheme: github_dark_default
		"projekt0n/github-nvim-theme",
		name = "github_dark_default",
		load = "now",
		cond = colorscheme == "github_dark_default",
		config = function()
			require("github-theme").setup({
				options = {
					dim_inactive = true,
				},
			})
			vim.cmd.colorscheme("github_dark_default")
		end,
	},

	{ -- colorscheme: solarized-osaka
		"craftzdog/solarized-osaka.nvim",
		name = "solarized-osaka",
		load = "now",
		cond = colorscheme == "solarized-osaka",
		config = function()
			vim.cmd.colorscheme("solarized-osaka")
		end,
	},

	{ -- colorscheme: onenord
		"rmehri01/onenord.nvim",
		name = "onenord",
		load = "now",
		cond = colorscheme == "onenord",
		config = function()
			require("onenord").setup({})
			vim.cmd.colorscheme("onenord")
		end,
	},

	{ -- colorscheme: modus-themes
		"miikanissi/modus-themes.nvim",
		load = "now",
		name = "modus",
		cond = colorscheme == "modus",
		config = function()
			vim.cmd.colorscheme("modus") -- modus_operandi, modus_vivendi
		end,
	},

	{ -- colorscheme: gore
		"YedTheEmo/gore.nvim",
		name = "gore",
		load = "now",
		cond = colorscheme == "gore",
		config = function()
			vim.cmd.colorscheme("gore")
		end,
	},

	{ -- colorscheme: silentium
		"silentium-theme/silentium.nvim",
		name = "silentium",
		load = "now",
		cond = colorscheme == "silentium",
		config = function()
			local silentium = require("silentium")
			silentium.setup({ accent = silentium.accents.yellow })

			vim.cmd.colorscheme("silentium")
		end,
	},

	{ -- colorscheme: meowsoot
		"marekh19/meowsoot.nvim",
		name = "meowsoot",
		load = "now",
		cond = colorscheme == "meowsoot",
		config = function()
			vim.cmd.colorscheme("meowsoot")
		end,
	},

	{ -- colorscheme: oxocarbon
		"nyoom-engineering/oxocarbon.nvim",
		name = "oxocarbon",
		load = "now",
		cond = colorscheme == "oxocarbon",
		config = function()
			vim.cmd.colorscheme("oxocarbon")
		end,
	},

	{ -- colorscheme: material
		"marko-cerovac/material.nvim",
		name = "material",
		load = "now",
		cond = colorscheme == "material",
		config = function()
			vim.g.material_style = "darker"
			vim.cmd.colorscheme("material")
		end,
	},

	{ -- colorscheme: lackluster
		"slugbyte/lackluster.nvim",
		name = "lackluster",
		load = "now",
		cond = colorscheme == "lackluster",
		config = function()
			vim.cmd.colorscheme("lackluster")
		end,
	},

	{ -- colorscheme: oxidescheme
		"oxidescheme/nvim",
		name = "oxide",
		load = "now",
		cond = colorscheme == "oxide",
		config = function()
			require("oxide").setup()
			vim.cmd.colorscheme("oxide")
		end,
	},
}
