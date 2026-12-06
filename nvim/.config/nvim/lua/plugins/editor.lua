return {
	group = "editor",
	order = 100,
	{ -- edit-code-block: narrow code down for focus & attention
		"dawsers/edit-code-block.nvim",
		config = function()
			require("ecb").setup({ wincmd = "vsplit" })
			vim.keymap.set(
				{ "n", "v" },
				"<leader>me",
				"<cmd>EditCodeBlockSelection<cr>",
				{ desc = "Edit Code Block" }
			)
		end,
	},
	{ -- grug-far.nvim (Search and Replace)
		"MagicDuck/grug-far.nvim",
		opts = { headerMaxWidth = 80 },
		cmd = { "GrugFar", "GrugFarWithin" },
		keys = {
			{
				"<leader>uG",
				function()
					local grug = require("grug-far")
					local ext = vim.bo.buftype == "" and vim.fn.expand("%:e")
					grug.open({
						transient = true,
						prefills = {
							filesFilter = ext and ext ~= "" and "*." .. ext
								or nil,
						},
					})
				end,
				mode = { "n", "x" },
				desc = "Search and Replace",
			},
		},
	},
	{ --dial.nvim: inc, dec on regular text
		"monaqa/dial.nvim",
		deps = { "nvim-lua/plenary.nvim" },
		keys = {
			{
				"<C-a>",
				function()
					require("dial.map").manipulate("increment", "normal")
				end,
				desc = "Increment",
			},
			{
				"<C-x>",
				function()
					require("dial.map").manipulate("decrement", "normal")
				end,
				desc = "Decrement",
			},
			{
				"g<C-a>",
				function()
					require("dial.map").manipulate("increment", "gnormal")
				end,
				desc = "Increment (g)",
			},
			{
				"g<C-x>",
				function()
					require("dial.map").manipulate("decrement", "gnormal")
				end,
				desc = "Decrement (g)",
			},
			{
				"<C-a>",
				function()
					require("dial.map").manipulate("increment", "visual")
				end,
				mode = "v",
				desc = "Increment",
			},
			{
				"<C-x>",
				function()
					require("dial.map").manipulate("decrement", "visual")
				end,
				mode = "v",
				desc = "Decrement",
			},
			{
				"g<C-a>",
				function()
					require("dial.map").manipulate("increment", "gvisual")
				end,
				mode = "v",
				desc = "Increment (g)",
			},
			{
				"g<C-x>",
				function()
					require("dial.map").manipulate("decrement", "gvisual")
				end,
				mode = "v",
				desc = "Decrement (g)",
			},
		},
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
		-- after = function()
		---@param dir "inc"|"dec"
		---@param g ''|'g'
		-- local manipulate_func = function(dir, g)
		-- 	return function()
		-- 		local m = vim.fn.mode(true)
		-- 		local is_visual = m == "v" or m == "V" or m == "\22"
		-- 		local mode = g .. (is_visual and "visual" or "normal")
		-- 		local group_name = require("dial.config").augends.group[vim.bo.filetype]
		-- 				and vim.bo.filetype
		-- 			or "default"
		-- 		return require("dial.map").manipulate(
		-- 			dir .. "rement",
		-- 			mode,
		-- 			group_name
		-- 		)
		-- 	end
		-- end

		-- vim.keymap.set(
		-- 	{ "n", "x" },
		-- 	"<C-a>",
		-- 	manipulate_func("inc", ""),
		-- 	{ desc = "Edit: Increment" }
		-- )
		-- vim.keymap.set(
		-- 	{ "n", "x" },
		-- 	"<C-x>",
		-- 	manipulate_func("dec", ""),
		-- 	{ desc = "Edit: Decrement" }
		-- )
		-- vim.keymap.set(
		-- 	{ "n", "x" },
		-- 	"g<C-a>",
		-- 	manipulate_func("inc", "g"),
		-- 	{ desc = "Edit: Increment" }
		-- )
		-- vim.keymap.set(
		-- 	{ "n", "x" },
		-- 	"g<C-x>",
		-- 	manipulate_func("inc", "g"),
		-- 	{ desc = "Edit: Decrement" }
		-- 	)
		-- end,
	},
	{ -- pomodoro.nvim: set timers for work, play
		"yal212/pomodoro.nvim",
		cmd = "Pomodoro",
		---@type pomodoro.Config
		opts = {
			-- your config; see :help pomodoro
		},
		after = function()
			local map = vim.keymap.set
			map(
				"n",
				"<leader>ps",
				"<Plug>(PomodoroStart)",
				{ desc = "Pomodoro: start" }
			)
			map(
				"n",
				"<leader>pp",
				"<Plug>(PomodoroPause)",
				{ desc = "Pomodoro: pause" }
			)
			map(
				"n",
				"<leader>pr",
				"<Plug>(PomodoroResume)",
				{ desc = "Pomodoro: resume" }
			)
			map(
				"n",
				"<leader>px",
				"<Plug>(PomodoroStop)",
				{ desc = "Pomodoro: stop" }
			)
			map(
				"n",
				"<leader>pw",
				"<Plug>(PomodoroStatus)",
				{ desc = "Pomodoro: window" }
			)
			map(
				"n",
				"<leader>pS",
				"<Plug>(PomodoroStats)",
				{ desc = "Pomodoro: stats" }
			)
		end,
	},
}
