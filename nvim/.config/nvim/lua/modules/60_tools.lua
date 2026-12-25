local keys = require("configs.keys")

return {
	{ -- tiny-cmdline.nvim: center the cmd line
		"rachartier/tiny-cmdline.nvim",
		load = "later",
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
		load = "later",
		keys = keys.spec("fff"), -- configs/keymaps/plugins.lua
		-- Downloads a prebuilt binary, else falls back to cargo build. With `done`, pep
		-- runs it in the background: download_or_build_binary() blocks Neovim until it ends.
		build = function()
			require("fff.download").download_or_build_binary()
		end,
		-- build = function(_, done)
		-- 	local dl = require("fff.download")
		-- 	dl.download_binary(function(ok)
		-- 		if ok then
		-- 			return done(true)
		-- 		end
		-- 		-- Called from vim.system's callback, where vim.fn is off limits.
		-- 		vim.schedule(function()
		-- 			dl.build_binary(function(built, err)
		-- 				done(built, err)
		-- 			end)
		-- 		end)
		-- 	end)
		-- end,
		-- fff's setup(opts) is just `vim.g.fff = opts`, so the table must be whole: set
		-- in init (read by plugin/fff.lua) and repeated in opts, or setup drops lazy_sync.
		init = function(p)
			vim.g.fff = p.spec.opts
		end,
		opts = {
			lazy_sync = true,
			debug = { enabled = true, show_scores = true },
		},
	},
	{ -- codesnap.nvim take pictures of code
		"mistricky/codesnap.nvim",
		build = "make build_generator", -- Requires 'make' and 'rust' to compile locally
		keys = keys.spec("codesnap.nvim"), -- configs/keymaps/plugins.lua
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
				desc = "Analyze DeusNVIM startup performance (detailed plugin breakdown)",
			})

			-- Its <leader>bs key is commented out in configs/keymaps/plugins.lua (taken by buffer.lua)
		end,
		config = false,
	},
	{ -- color-picker: used to select colors
		"eero-lehtinen/oklch-color-picker.nvim",
		version = vim.version.range("*"),
		keys = keys.spec("oklch-color-picker.nvim"), -- configs/keymaps/plugins.lua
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
		keys = keys.spec("obsidian.nvim"), -- configs/keymaps/plugins.lua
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
