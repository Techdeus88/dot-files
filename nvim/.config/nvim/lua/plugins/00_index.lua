local function has_open_file()
	for _, buf in ipairs(vim.api.nvim_list_bufs()) do
		if
			vim.bo[buf].buflisted
			and vim.bo[buf].buftype == ""
			and vim.api.nvim_buf_get_name(buf) ~= ""
		then
			return true
		end
	end
	return false
end

local function setup_mini(modules)
	local file_open = has_open_file()
	local now = {}
	for name, m in pairs(modules) do
		if m then
			m = m == true and {} or m
			local setup = function()
				if m.config then
					m.config()
				else
					require("mini." .. name).setup(m.opts)
				end
			end
			if m.event then
				local done = false
				local once = function()
					if done then
						return
					end
					done = true
					local ok, err = pcall(setup)
					if not ok then
						vim.notify(
							("mini.%s failed to set up:\n%s"):format(name, err),
							vim.log.levels.ERROR
						)
					end
				end
				if file_open then
					vim.schedule(once)
				end
				for _, ev in
					ipairs(type(m.event) == "table" and m.event or { m.event })
				do
					local opts = {
						once = true,
						callback = once,
						desc = "Set up mini." .. name,
					}
					vim.api.nvim_create_autocmd(ev, opts)
				end
			else
				if m.load == "later" then
					vim.schedule(setup)
				else
					now[#now + 1] = {
						name = name,
						priority = m.priority or 0,
						setup = setup,
					}
				end
			end
		end
	end
	table.sort(now, function(a, b)
		if a.priority ~= b.priority then
			return a.priority > b.priority
		end
		return a.name < b.name
	end)
	for _, n_mod in ipairs(now) do
		local ok, err = pcall(n_mod.setup)
		if not ok then
			vim.notify(
				("mini.%s failed to set up:\n%s"):format(n_mod.name, err),
				vim.log.levels.ERROR
			)
		end
	end
end

local opens_directory = require("configs.funcs.global").opens_directory()

return {
	group = "start",
	load = "now",
	order = 10,
	{ -- colorscheme: oxidescheme
		"oxidescheme/nvim",
		name = "oxide",
		load = "now",
		cond = true,
		config = function()
			require("oxide").setup()
			vim.cmd.colorscheme("oxide")
		end,
	},
	{ -- dotenv: manage and load env variables
		"ellisonleao/dotenv.nvim",
		load = "now",
		opts = { enable_on_load = true, verbose = false },
	},
	{ -- auto-session: auto save/load session
		"rmagatti/auto-session",
		load = opens_directory and "now" or "later", -- a directory can turn auto-save off
		init = function()
			vim.api.nvim_create_autocmd("StdinReadPre", {
				callback = function()
					vim.g.piped_input = true
				end,
			})
		end,
		opts = {
			enabled = true,
			pre_save_cmds = { "cclose" },
			auto_restore = false,
			lazy_support = false, -- skips a search for lazy.nvim at startup
			auto_save = true,
			git_use_branch_name = false,
			git_auto_restore_on_branch_change = false,
			bypass_save_filetypes = { "alpha", "dashboard", "snacks_dashboard" },
		},
		after = function()
			vim.g.in_pager_mode = vim.g.piped_input == true -- never save piped input
			vim.keymap.set(
				"n",
				"<leader>sL",
				"<cmd>silent AutoSession restore<cr>",
				{ desc = "Restore session" }
			)
			vim.keymap.set(
				"n",
				"<leader>sS",
				"<cmd>AutoSession save<cr>",
				{ desc = "Save session" }
			)
		end,
	},
	{ -- Rneal-icons.nvim (All SVG and real icons)
		"Mirsmog/real-icons.nvim",
		load = "later",
		build = ":RealIcons install",
		deps = { "nvim-mini/mini.nvim", "folke/snacks.nvim" },
		config = function()
			require("real-icons").setup({
				integrations = {
					mini_files = true,
					snacks_picker = true,
					neo_tree = true,
				},
			})
		end,
	},
	{ -- mini.nvim: mini modules 45+
		"nvim-mini/mini.nvim",
		load = "later",
		-- One entry per module, set up by `setup_mini` (top of this file)
		config = function(_, modules)
			setup_mini(modules)
		end,
		opts = {
			animate = false,
			icons = false,
			sessions = false,
			misc = {
				load = "later",
				config = function()
					local MiniMisc = require("mini.misc")
					MiniMisc.setup()
					MiniMisc.setup_auto_root(
						{ ".git", "go.mod", "package.json" },
						function(path)
							return vim.fs.dirname(path)
						end
					)
					-- -- Restore latest cursor position on file open
					-- MiniMisc.setup_restore_cursor()
					-- Synchronize terminal emulator background with Neovim's background to remove
					-- possibly different color padding around Neovim instance
					MiniMisc.setup_termbg_sync()

					local ext3_blocklist =
						{ scm = true, txt = true, yml = true }
					local ext4_blocklist = { json = true, yaml = true }
					local MiniIcons = require("mini.icons")
					MiniIcons.setup({
						use_file_extension = function(ext, _)
							return not (
								ext3_blocklist[ext:sub(-3)]
								or ext4_blocklist[ext:sub(-4)]
							)
						end,
					})
					Config.later(MiniIcons.mock_nvim_web_devicons)
					Config.later(MiniIcons.tweak_lsp_kind)
				end,
			},
			-- smart-splits owns `<C-hjkl>`/`<M-hjkl>`; options live in 'plugin/10_options.lua'
			basics = {
				priority = 1000,
				load = "later",
				config = function()
					require("mini.basics").setup({
						options = {
							basic = true,
							extra_ui = true,
							mappings = true,
						},
					})
				end,
			},
			extra = true,
			statuscolumn = {
				event = "BufReadPre",
				config = function()
					vim.o.signcolumn = "yes:2"
					local MiniStatusColumn = require("mini.statuscolumn")
					-- Right-align every number, including the cursor line (built-in `%l`
					-- left-aligns it with 'relativenumber'). Returns "ln "; the leading space
					-- lives in the spec because `%{%...%}` drops leading whitespace.
					Config.ui.statuscolumn_lnum = function()
						local wo = vim.wo
						if not (wo.number or wo.relativenumber) then
							return ""
						end
						local digits = #tostring(vim.api.nvim_buf_line_count(0))
						local width = math.max(wo.numberwidth - 1, digits)
						-- Wrapped and virtual lines keep the width but show no number
						if vim.v.virtnum ~= 0 then
							return string.rep(" ", width + 1)
						end
						local relnum = vim.v.relnum
						local show_rel = wo.relativenumber and relnum ~= 0
						local lnum = show_rel and relnum
							or (wo.number and vim.v.lnum or 0)
						return string.format("%" .. width .. "d ", lnum)
					end
					-- Layout " ln <icon> ": number, then the 2-cell sign column (icon plus
					-- padding), so no extra separator is needed
					local spec = {
						{
							format = "ls",
							lnum = " %{%v:lua.Config.ui.statuscolumn_lnum()%}",
							sep = "",
						},
					}

					MiniStatusColumn.setup({
						content = MiniStatusColumn.gen_content.main(spec),
					})
				end,
			},
			indentscope = false,
			pick = {
				event = "BufReadPre",
				config = function()
					require("mini.pick").setup({})
				end,
			},
			files = {
				load = "later",
				config = function()
					local MiniFiles = require("mini.files")
					MiniFiles.setup({ windows = { preview = false } })

					local add_marks = function()
						MiniFiles.set_bookmark(
							"c",
							vim.fn.stdpath("config"),
							{ desc = "Config" }
						)
						local cinch_plugins = vim.fn.stdpath("data")
							.. "/site/pack/core/opt"
						MiniFiles.set_bookmark(
							"p",
							cinch_plugins,
							{ desc = "Plugins" }
						)
						MiniFiles.set_bookmark(
							"w",
							vim.fn.getcwd,
							{ desc = "Working directory" }
						)
					end

					Config.new_autocmd(
						"User",
						"MiniFilesExplorerOpen",
						add_marks,
						"Add bookmarks"
					)

					-- Shift+Enter opens a file in a split to the right; directories open as usual
					local open_vsplit = function()
						local entry = MiniFiles.get_fs_entry()
						if not entry or entry.fs_type ~= "file" then
							return MiniFiles.go_in()
						end
						local target =
							MiniFiles.get_explorer_state().target_window
						local new_win = vim.api.nvim_win_call(target, function()
							vim.cmd("belowright vsplit")
							return vim.api.nvim_get_current_win()
						end)
						MiniFiles.set_target_window(new_win)
						MiniFiles.go_in({ close_on_file = true })
					end
					local map_vsplit = function(args)
						vim.keymap.set("n", "<S-CR>", open_vsplit, {
							buffer = args.data.buf_id,
							desc = "Open in right split",
						})
					end
					Config.new_autocmd(
						"User",
						"MiniFilesBufferCreate",
						map_vsplit,
						"Map Shift+Enter to vsplit"
					)
					vim.keymap.set("n", "-", function()
						require("mini.files").open(nil, true)
					end, { desc = "Open Mini Files" })

					vim.keymap.set("n", "<leader>-", function()
						require("mini.files").open(
							vim.api.nvim_buf_get_name(0),
							true
						)
					end, { desc = "Open Mini Files" })
				end,
			},
			-- gitsigns owns git hunks and signs
			diff = {
				event = { "BufReadPost", "BufNewFile" },
				config = function()
					local mini_diff = require("mini.diff")

					mini_diff.setup({ view = { style = "number" } })
					vim.keymap.set("n", "<leader>uo", function()
						mini_diff.toggle_overlay(0)
					end, { desc = "Toggle diff" })
				end,
			},
			-- blink.cmp owns cmdline completion; the native wildmenu would fight it
			cmdline = {
				load = "later",
				opts = { autocomplete = { enable = false } },
			},
			-- pairs = {
			--     event = { "InsertEnter", "CmdlineEnter" },
			--     opts = {
			--         modes = { command = true },
			--         mappings = {
			--             ["("] = { neigh_pattern = "[^\\][^%w_]" },
			--             ["["] = { neigh_pattern = "[^\\][^%w_]" },
			--             ["{"] = { neigh_pattern = "[^\\][^%w_]" },
			--             ["\""] = { neigh_pattern = "[^\\][^%w_]" },
			--             ["'"] = { neigh_pattern = "[^%a\\][^%w_]" },
			--             ["`"] = { neigh_pattern = "[^\\][^%w_]" },
			--         },
			--     },
			-- },
			git = {
				event = "BufReadPre",
				config = function()
					require("mini.git").setup()
				end,
			},
			align = {
				event = "BufReadPre",
				config = function()
					require("mini.align").setup()
				end,
			},
			bracketed = {
				event = "BufReadPre",
				config = function()
					require("mini.bracketed").setup({
						conflict = { suffix = "" },
					})
					vim.keymap.set("n", "[n", function()
						require("mini.bracketed").conflict("backward")
					end, { desc = "Previous conflict" })
					vim.keymap.set("n", "]n", function()
						require("mini.bracketed").conflict("forward")
					end, { desc = "Next conflict" })
				end,
			},
			bufremove = {
				event = "BufReadPre",
				config = function()
					require("mini.bufremove").setup()
				end,
			},
			trailspace = {
				event = "BufReadPre",
				config = function()
					require("mini.trailspace").setup()
				end,
			},
			comment = {
				event = "BufReadPre",
				opts = {
					mappings = {
						comment = "<a-//>",
						comment_line = "<C-c>",
						comment_visual = "gc",
						textobject = "gc",
					},
				},
			},
			input = {
				event = "BufReadPre",
				config = function()
					require("mini.input").setup()
				end,
			},
			jump = {
				event = "BufReadPre",
				config = function()
					require("mini.jump").setup()
				end,
			},
			jump2d = { opts = {}, load = "later" },
			-- Shifted so `<M-hjkl>` stays with smart-splits resizing
			move = {
				load = "later",
				opts = {
					mappings = {
						left = "<M-H>",
						right = "<M-L>",
						down = "<M-J>",
						up = "<M-K>",
						line_left = "<M-H>",
						line_right = "<M-L>",
						line_down = "<M-J>",
						line_up = "<M-K>",
					},
				},
			},
			hipatterns = {
				event = "BufReadPre",
				config = function()
					local hipatterns = require("mini.hipatterns")
					local hi_words = require("mini.extra").gen_highlighter.words
					hipatterns.setup({
						highlighters = {
							-- Highlight a fixed set of common words. Will be highlighted in any place,
							-- not like "only in comments".
							fixme = hi_words(
								{ "FIXME", "Fixme", "fixme" },
								"MiniHipatternsFixme"
							),
							hack = hi_words(
								{ "HACK", "Hack", "hack" },
								"MiniHipatternsHack"
							),
							todo = hi_words(
								{ "TODO", "Todo", "todo" },
								"MiniHipatternsTodo"
							),
							note = hi_words(
								{ "NOTE", "Note", "note" },
								"MiniHipatternsNote"
							),

							-- Highlight hex color string (#aabbcc) with that color as a background
							hex_color = hipatterns.gen_highlighter.hex_color(),
						},
					})
				end,
			},
			ai = {
				load = "later",
				keys = {
					{ "ga", mode = { "n", "v" }, desc = "Align" },
					{ "gA", mode = { "n", "v" }, desc = "Align Preview" },
				},
				config = function()
					local MiniAi = require("mini.ai")
					MiniAi.setup({

						-- 'mini.ai' can be extended with custom textobjects
						custom_textobjects = {
							-- Make `aB` / `iB` act on around/inside whole *b*uffer
							B = require("mini.extra").gen_ai_spec.buffer(),
							-- For more complicated textobjects that require structural awareness,
							-- use tree-sitter. This example makes `aF`/`iF` mean around/inside function
							-- definition (not call). See `:h MiniAi.gen_spec.treesitter()` for details.
							F = MiniAi.gen_spec.treesitter({
								a = "@function.outer",
								i = "@function.inner",
							}),
						},

						-- 'mini.ai' by default mostly mimics built-in search behavior: first try
						-- to find textobject covering cursor, then try to find to the right.
						-- Although this works in most cases, some are confusing. It is more robust to
						-- always try to search only covering textobject and explicitly ask to search
						-- for next (`an`/`in`) or last (`al`/`il`).
						-- Try this. If you don't like it - delete next line and this comment.
						search_method = "cover",
					})
				end,
			},
			operators = {
				load = "later",
				opts = {},
				config = function()
					require("mini.operators").setup()
					-- Create mappings for swapping adjacent arguments. Notes:
					-- - Relies on `a` argument textobject from 'mini.ai'.
					-- - It is not 100% reliable, but mostly works.
					-- - It overrides `:h (` and `:h )`.
					-- Explanation: `gx`-`ia`-`gx`-`ila` <=> exchange current and last argument
					-- Usage: when on `a` in `(aa, bb)` press `)` followed by `(`.
					vim.keymap.set(
						"n",
						"(",
						"gxiagxila",
						{ remap = true, desc = "Swap arg left" }
					)
					vim.keymap.set(
						"n",
						")",
						"gxiagxina",
						{ remap = true, desc = "Swap arg right" }
					)
				end,
			},
			splitjoin = { load = "later", opts = {} },
			surround = {
				load = "later",
				opts = {},
				-- Example usage (this may feel intimidating at first, but after practice it
				-- becomes second nature during text editing):
				-- - `saiw)` - *s*urround *a*dd for *i*nside *w*ord parenthesis (`)`)
				-- - `sdf`   - *s*urround *d*elete *f*unction call (like `f(var)` -> `var`)
				-- - `srb[`  - *s*urround *r*eplace *b*racket (any of [], (), {} with padded `[`
				-- - `sf*`   - *s*urround *f*ind right part of `*` pair (like bold in markdown)
				-- - `shf`   - *s*urround *h*ighlight current *f*unction call
				-- - `srn{{` - *s*urround *r*eplace *n*ext curly bracket `{` with padded `{`
				-- - `sdl'`  - *s*urround *d*elete *l*ast quote pair (`'`)
				-- end,
				-- - `vaWsa<Space>` - *v*isually select *a*round *W*ORD and *s*urround *a*dd
				--                    spaces (`<Space>`)
			},
			keymap = {
				load = "later",
				config = function()
					local MiniKeymap = require("mini.keymap")
					MiniKeymap.setup()
					-- On `<CR>` try to accept current completion item, fall back to accounting
					-- for pairs from nvim-autopairs
					MiniKeymap.map_multistep(
						"i",
						"<CR>",
						{ "blink_accept", "nvimautopairs_cr" }
					)
					-- On `<BS>` just try to account for pairs from nvim-autopairs
					MiniKeymap.map_multistep(
						"i",
						"<BS>",
						{ "nvimautopairs_bs" }
					)
				end,
			},
			map = {
				event = "BufReadPost",
				config = function()
					local map = require("mini.map")
					map.setup({
						-- Use Braille dots to encode text
						symbols = { encode = map.gen_encode_symbols.dot("4x2") },
						-- Show built-in search matches, gitsigns hunks, and diagnostic entries
						integrations = {
							map.gen_integration.builtin_search(),
							map.gen_integration.gitsigns(),
							map.gen_integration.diagnostic(),
						},
					})

					-- Keep built-in navigation characters, but force a map refresh and center
					-- the cursor (open enough folds) when jumping to a match
					for _, key in ipairs({ "n", "N" }) do
						local rhs = key
							.. "zzzv"
							.. "<Cmd>lua MiniMap.refresh({}, { lines = false, scrollbar = false })<CR>"
						vim.keymap.set("n", key, rhs, {
							desc = "Search " .. key .. " (centered)",
						})
					end

					local map_map = function(suffix, call, desc)
						vim.keymap.set(
							"n",
							"<Leader>uM" .. suffix,
							"<Cmd>lua MiniMap." .. call .. "<CR>",
							{ desc = desc }
						)
					end
					map_map("f", "toggle_focus()", "Map Focus (toggle)")
					map_map("r", "refresh()", "Map Refresh")
					map_map("s", "toggle_side()", "Map Side (toggle)")
					map_map("t", "toggle()", "Map Toggle")
				end,
			},
			visits = {
				load = "later",
				config = function()
					-- Track and reuse file system visits. Every file/directory visit is persistently
					-- tracked on disk to later reuse: show in special frecency order, etc. It also
					-- supports adding labels to visited paths to quickly navigate between them.
					-- Example usage:
					-- - `<Leader>fv` - find across all visits
					-- - `<Leader>vv` / `<Leader>vV` - add/remove special "core" label to current file
					-- - `<Leader>vc` / `<Leader>vC` - show files with "core" label; all or added within
					--   current working directory
					--
					-- See also:
					-- - `:h MiniVisits-overview` - overview of how module works
					-- - `:h MiniVisits-examples` - examples of common setups
					local MiniVisits = require("mini.visits")
					MiniVisits.setup()

					local map_vis = function(keys, call, desc)
						vim.keymap.set(
							"n",
							"<Leader>" .. keys,
							"<Cmd>lua MiniVisits." .. call .. "<CR>",
							{ desc = "MiniVisits: " .. desc }
						)
					end

					-- Manual labels
					map_vis("va", "add_label()", "Add label")
					map_vis("vA", "remove_label()", "Remove label")
					map_vis("vl", 'select_label("", "")', "Select label (all)")
					map_vis("vL", "select_label()", "Select label (cwd)")

					-- Sort selects
					local map_select = function(
						keys,
						desc,
						select_global,
						recency_weight
					)
						vim.keymap.set("n", "<Leader>" .. keys, function()
							local cwd = select_global and "" or vim.fn.getcwd()
							local sort = MiniVisits.gen_sort.default({
								recency_weight = recency_weight,
							})
							MiniVisits.select_path(cwd, { sort = sort })
						end, { desc = desc })
					end
					map_select("vr", "Select recent (all)", true, 1)
					map_select("vR", "Select recent (cwd)", false, 1)
					map_select("vf", "Select frequent (all)", true, 0)
					map_select("vF", "Select frequent (cwd)", false, 0)
				end,
			},
			cursorword = false,
			--     event = 'BufReadPre',
			--     config = function() require('mini.cursorword').setup() end,
			-- },
			statusline = false,
			tabline = false,
			starter = false,
			notify = false,
			hues = false,
			colors = false,
			clue = false,
			base16 = false,
			completion = false,
			snippets = false,
			test = false,
			deps = false,
			doc = false,
			fuzzy = false,
		},
	},
	{ -- snacks.nvim: snacks modules 30+
		"folke/snacks.nvim",
		load = "later",
		opts = {
			animate = { enabled = false },
			bigfile = { enabled = true },
			bufdelete = { enabled = false },
			compat = { enabled = false },
			debug = { enabled = true }, -- Snacks.debug.inspect/backtrace/log (cheap, always on)
			gh = { enabled = false },
			git = { enabled = false },
			gitbrowse = { enabled = false },
			health = { enabled = false },
			keymap = { enabled = false },
			lazygit = { enabled = false },
			meta = { enabled = false },
			notify = { enabled = false },
			-- Call tracing slows nvim down, so it only loads with `NVIM_PROFILE=1 nvim`
			profiler = {
				enabled = vim.env.PROF ~= nil or vim.env.NVIM_PROFILE == "1",
			},
			rename = { enabled = false },
			win = { enabled = false },
			explorer = { enabled = false, replace_netrw = false },
			dim = { enabled = true },
			words = { enabled = false },
			image = {
				enabled = true,
				doc = {
					inline = false, -- Set to true if you want inline instead of a floating popup
				},
			},
			indent = { enabled = false },
			input = { enabled = false },
			layout = { enabled = false },
			notifier = {
				enabled = true,
				style = "minimal",
				top_down = true,
				-- Keep a row above the statusline free for ui2 messages ('cmdheight' is 0)
				margin = { top = 3, right = 1, bottom = 0 },
				-- tobira reports each key you already remapped at DEBUG on every start;
				-- it has no option to stop, so hide those here (other debug output stays)
				filter = function(notif)
					local debug = notif.level == "debug"
						or notif.level == vim.log.levels.DEBUG
					return not (debug and tostring(notif.msg):find("^tobira:"))
				end,
			},
			quickfile = { enabled = true },
			scope = { enabled = false },
			picker = { enabled = true },
			scratch = { enabled = true },
			scroll = { enabled = false },
			statuscolumn = { enabled = false },
			terminal = { enabled = true },
			toggle = { enabled = true },
			zen = {
				enabled = true,
				-- Name the zen window (the label lives in plugin/00_globals.lua)
				on_open = function(win)
					if Config.zen_winbar then
						vim.wo[win.win].winbar = Config.zen_winbar
					end
				end,
				width = 85,
				backdrop = { transparent = true, blend = 20 },
				toggles = {
					dim = false,
					git_signs = true,
					diagnostics = true,
					inlay_hints = true,
				},
			},
			grep_buffers = {},
			dashboard = { enabled = false },
		},
	},
	{ -- which-key.nvim: a keymapper
		"folke/which-key.nvim",
		load = "later",
		opts = {
			preset = "helix",
			-- <auto> adds a trigger for every prefix that has mappings: <leader>, g, z, [, ], s, <c-w>...
			triggers = { { "<auto>", mode = "nxso" } },
			spec = {
				-- ── <leader> groups (one per letter) ─────────────
				{
					mode = { "n", "x" },
					{ "<leader><tab>", group = "tabs" },
					{
						"<leader>b",
						group = "buffer",
						expand = function()
							return require("which-key.extras").expand.buf()
						end,
					},
					{ "<leader>c", group = "code/cinch" },
					{ "<leader>d", group = "debug" },
					{ "<leader>f", group = "file" },
					{ "<leader>fC", group = "copy path" },
					{ "<leader>g", group = "git" },
					{ "<leader>gh", group = "hunks" },
					{ "<leader>G", group = "gitsigns" },
					{ "<leader>l", group = "lsp" },
					{ "<leader>lw", group = "workspace" },
					{ "<leader>m", group = "marks/multicursor" },
					{ "<leader>n", group = "notes" },
					{ "<leader>p", group = "pomodoro", mode = "n" },
					{ "<leader>P", group = "profiler" },
					{ "<leader>q", group = "quit" },
					{ "<leader>s", group = "session/scratch/split" },
					{ "<leader>t", group = "toggle" },
					{
						"<leader>u",
						group = "ui",
						icon = { icon = "󰙵 ", color = "cyan" },
					},
					{ "<leader>uM", group = "minimap" },
					{ "<leader>v", group = "visits" },
					{
						"<leader>w",
						group = "windows",
						expand = function()
							return require("which-key.extras").expand.win()
						end,
					},
					{ "<leader>W", group = "AI diagnostics" },
					{
						"<leader>x",
						group = "diagnostics/quickfix",
						icon = { icon = "󱖫 ", color = "green" },
					},
					{ "<leader>z", group = "dashboard" },
				},

				-- ── built-in prefixes ────────────────────────────
				{ "[", group = "prev" },
				{ "]", group = "next" },
				{ "g", group = "goto" },
				{ "gc", group = "comment" },
				{ "s", group = "surround", mode = { "n", "x" } },
				{ "z", group = "fold" },

				-- ── which-key helpers ────────────────────────────
				{
					"<leader>?",
					function()
						require("which-key").show({ global = false })
					end,
					desc = "Buffer keymaps (which-key)",
				},
				{
					"<c-w><space>",
					function()
						require("which-key").show({
							keys = "<c-w>",
							loop = true,
						})
					end,
					desc = "Window hydra mode (which-key)",
				},

				-- ── copy path ────────────────────────────────────
				{
					"<leader>fCf",
					function()
						local path = vim.fn.expand("%:p")
						vim.fn.setreg("+", path)
						vim.notify("Copied full file path: " .. path)
					end,
					desc = "Copy full file path",
				},
				{
					"<leader>fCn",
					function()
						local name = vim.fn.expand("%:t")
						vim.fn.setreg("+", name)
						vim.notify("Copied file name: " .. name)
					end,
					desc = "Copy file name",
				},
				{
					"<leader>fCr",
					function()
						local rel_path = vim.fn.expand("%:.")
						vim.fn.setreg("+", rel_path)
						vim.notify("Copied relative file path: " .. rel_path)
					end,
					desc = "Copy relative file path",
				},
			},
		},
		config = function(_, opts)
			require("which-key").setup(opts)
		end,
	},
	{ -- miniharp.nvim: mark files & view them
		"vieitesss/miniharp.nvim",
		load = "later",
		config = function()
			require("miniharp").setup({ show_on_autoload = true })
		end,
	},
}
