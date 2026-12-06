return {
	group = "tools",
	event = { "BufReadPost" },
	load = "trigger",
	{ -- tiny-cmdline.nvim: center the cmd line
		"rachartier/tiny-cmdline.nvim",
		config = function()
			require("tiny-cmdline").setup({
				width = { value = "30%" },
				-- Blank cells instead of a line; keeps the padding and the title
				border = "solid",
				native_types = {},
				title = { enabled = true },
				on_reposition = require("tiny-cmdline").adapters.blink,
			})
		end,
	},
	{ -- fff: file, grep, and more...
		"dmtrKovalenko/fff",
		keys = {
			{
				"ff",
				function()
					require("fff").find_files()
				end,
				desc = "FFFind files",
			},
			{
				"fg",
				function()
					require("fff").live_grep()
				end,
				desc = "LiFFFe grep",
			},
			{
				"fz",
				function()
					require("fff").live_grep({
						grep = { modes = { "fuzzy", "plain" } },
					})
				end,
				desc = "Live fffuzy grep",
			},
			{
				"fw",
				function()
					require("fff").live_grep_under_cursor()
				end,
				mode = { "n", "x" },
				desc = "Search current word / selection",
			},
		},
		-- Downloads a prebuilt binary, else falls back to cargo build. With `done`, cinch
		-- runs it in the background: download_or_build_binary() blocks Neovim until it ends.
		build = function(_, done)
			local dl = require("fff.download")
			dl.download_binary(function(ok)
				if ok then
					return done(true)
				end
				-- Called from vim.system's callback, where vim.fn is off limits.
				vim.schedule(function()
					dl.build_binary(function(built, err)
						done(built, err)
					end)
				end)
			end)
		end,
		init = function()
			vim.g.fff = {
				lazy_sync = true,
				debug = { enabled = true, show_scores = true },
			}
		end,
		opts = { debug = { enabled = true, show_scores = true } },
	},
	{ -- pomo.nvim: pomodoro timer
		"epwalsh/pomo.nvim",
		version = "*",
		cmd = { "TimerStart", "TimerRepeat", "TimerSession" },
		config = function()
			require("pomo").setup({
				sessions = {
					pomodoro = {
						{ name = "Work", duration = "25m" },
						{ name = "Short Break", duration = "5m" },
						{ name = "Work", duration = "25m" },
						{ name = "Short Break", duration = "5m" },
						{ name = "Work", duration = "25m" },
						{ name = "Long Break", duration = "15m" },
					},
				},
			})
		end,
	},
	{ -- codesnap.nvim take pictures of code
		"mistricky/codesnap.nvim",
		build = "make build_generator", -- Requires 'make' and 'rust' to compile locally
		keys = {
			{
				"<leader>cs",
				"<cmd>CodeSnap<cr>",
				mode = "x",
				desc = "Copy code snapshot",
			},
			{
				"<leader>cS",
				"<cmd>CodeSnapSave<cr>",
				mode = "x",
				desc = "Save code snapshot",
			},
		},
		opts = {
			save_path = "~/Pictures/code_sreenshots/", -- Where images are saved
			has_line_number = true, -- Show line numbers in image
			bg_padding = 20, -- Padding around the code
			watermark = "", -- Disable or customize watermark
			mac_window_bar = true, -- Show macOS-style window controls
		},
		config = function(_, opts)
			require("codesnap").setup(opts)
		end,
	},
	{ -- vim-dadbod (DB, DBUI, DBCompletion)
		"kristijanhusak/vim-dadbod-ui",
		init = function()
			vim.g.dbs = {
				{
					name = "app",
					url = "sqlite3:" .. vim.fn.expand("~/lite/users.db"),
				},
				{
					name = "scratch",
					url = "sqlite3:" .. vim.fn.expand("~/lite/scratch.sqlite3"),
				},
			}
			vim.g.db_ui_use_nerd_fonts = 1
			-- db_ui removes these keys twice at startup (silently), so unless they are
			-- tables the second remove fails and leaves E716 "collapsed" in v:errmsg.
			-- A table only overrides the icons it names: these are its own defaults
			vim.g.db_ui_icons = {
				expanded = { db = "▾ 󰆼" },
				collapsed = { db = "▸ 󰆼" },
			}
		end,
		cmd = "DBUI",
		deps = {
			{ "tpope/vim-dadbod", ft = { "sql", "mysql", "plsql" } },
			{
				"kristijanhusak/vim-dadbod-completion",
				ft = { "sql", "mysql", "plsql" },
			},
			{ "kkharji/sqlite.lua" },
		},
		config = false,
	},
	{ -- vim-startuptime: analyze startup performance
		"dstein64/vim-startuptime",
		-- Its own trigger, so it does not inherit the group's BufReadPost: `nvim +StartupTime`
		-- (no file) never reads a buffer, and the command did not exist yet. The stub loads it.
		cmd = "StartupTime",
		-- In init, not config: config only runs once the plugin has loaded.
		init = function()
			-- Command for quick access to detailed startup analysis
			vim.api.nvim_create_user_command("BenchmarkStartup", function()
				vim.cmd.StartupTime()
			end, {
				desc = "Analyze VelocityNvim startup performance (detailed plugin breakdown)",
			})

			vim.keymap.set("n", "<leader>bs", "<cmd>StartupTime<CR>", {
				desc = Config.icons.info .. " Startup Benchmark",
				silent = true,
			})
		end,
		config = false,
	},
	{ -- color-picker: used to select colors
		"eero-lehtinen/oklch-color-picker.nvim",
		version = vim.version.range("*"),
		keys = {
			{
				"<leader>vc",
				function()
					require("oklch-color-picker").pick_under_cursor()
				end,
				desc = "Color pick under cursor",
			},
		},
		config = function()
			local cp = require("oklch-color-picker")
			cp.setup({
				highlight = {
					style = "virtual_left",
				},
			})
		end,
	},
	{ -- obsidian.nvim (Note taking)
		"obsidian-nvim/obsidian.nvim",
		version = vim.version.range("*"),
		cmd = { "Obsidian" },
		keys = {
			{ "<leader>no", "<cmd>Obsidian open<cr>", desc = "Obsidian Open" },
			{
				"<leader>nf",
				"<cmd>Obsidian quick_switch<cr>",
				desc = "Obsidian Find Files",
			},
			{
				"<leader>nn",
				"<cmd>Obsidian new<CR>",
				desc = "Obsidian New Note",
			},
			{
				"<leader>nw",
				"<cmd>Obsidian workspace<CR>",
				desc = "Obsidian Workspace",
			},
		},
		dependencies = { { "nvim-lua/plenary.nvim", branch = "master" } },
		opts = {
			legacy_commands = false,
			workspaces = {
				{
					name = "techdeus",
					path = "~/notes/techdeus",
				},
			},
			ui = {
				enable = false,
			},
		},
	},
}
