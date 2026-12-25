local keys = require("configs.keys")

return {
	{ -- edit-code-block: narrow code down for focus & attention
		"dawsers/edit-code-block.nvim",
		config = function()
			require("ecb").setup({ wincmd = "vsplit" })
			keys.set("edit-code-block.nvim")
		end,
	},

	{ -- grug-far.nvim (Search and Replace)
		"MagicDuck/grug-far.nvim",
		opts = { headerMaxWidth = 80 },
		cmd = { "GrugFar", "GrugFarWithin" },
		keys = keys.spec("grug-far.nvim"), -- configs/keymaps/plugins.lua
	},

	{ -- dial.nvim: inc, dec on regular text
		"monaqa/dial.nvim",
		deps = { "nvim-lua/plenary.nvim" },
		keys = keys.spec("dial.nvim"), -- configs/keymaps/plugins.lua
		config = function()
			local augend = require("dial.augend")

			local weekdays = augend.constant.new({
				elements = {
					"Monday",
					"Tuesday",
					"Wednesday",
					"Thursday",
					"Friday",
					"Saturday",
					"Sunday",
				},
				word = true,
				cyclic = true,
			})

			local months = augend.constant.new({
				elements = {
					"January",
					"February",
					"March",
					"April",
					"May",
					"June",
					"July",
					"August",
					"September",
					"October",
					"November",
					"December",
				},
				word = true,
				cyclic = true,
			})

			local default = {
				augend.integer.alias.decimal,
				augend.integer.alias.hex,
				augend.date.alias["%Y/%m/%d"],
				augend.date.alias["%Y-%m-%d"],
				augend.constant.alias.ja_weekday_full,
				weekdays,
				months,
				augend.constant.alias.bool,
				augend.constant.new({
					elements = { "&&", "||" },
					word = false,
					cyclic = true,
				}),
				augend.constant.new({
					elements = { "==", "!=" },
					word = false,
					cyclic = true,
				}),
				augend.case.new({
					types = { "camelCase", "snake_case" },
					cyclic = true,
				}),
				augend.case.new({
					types = { "PascalCase", "SCREAMING_SNAKE_CASE" },
					cyclic = true,
				}),
			}

			local group_go = vim.list_extend({
				augend.constant.new({
					elements = { "=", ":=" },
					word = false,
					cyclic = true,
				}),
				augend.constant.new({
					elements = { "var", "const" },
					cyclic = true,
				}),
			}, default)

			local group_js = vim.list_extend({
				augend.paren.new({
					patterns = { { '"', '"' }, { "'", "'" }, { "`", "`" } },
					nested = false,
					escape_char = [[\]],
					cyclic = true,
				}),
				augend.constant.new({
					elements = { "let", "const" },
					cyclic = true,
				}),
			}, default)

			require("dial.config").augends:register_group({
				default = default,
				go = group_go,
				javascript = group_js,
				javascriptreact = group_js,
				typescript = group_js,
				typescriptreact = group_js,
			})
		end,
	},

	{ -- pomodoro.nvim: set timers for work, play
		"yal212/pomodoro.nvim",
		cmd = { "Pomodoro" },
		config = function()
			require("pomodoro").setup({
				focus = {
					enabled = true,
					blocked_commands = { "Pep", "Snacks", "Mini", "FFF" },
					silent_diagnostics = true,
					dim_inactive = true,
				},
			})
			keys.set("pomodoro.nvim")
		end,
	},
}
