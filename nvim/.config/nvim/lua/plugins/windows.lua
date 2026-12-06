local terminal = require("configs.funcs.global").terminal()
local is_rex = terminal == "rex"
local is_ghostty = terminal == "ghostty"
local backend = is_ghostty
		and {
			src = "smart-splits-nvim/backend-ghostty",
			mod = "smart-splits-backend-ghostty",
		}
	or is_rex and {
		src = "rawnly/smart-splits-backend-rex",
		mod = "smart-splits-backend-rex",
	}
	or nil

return {
	-- group = "windows",
	-- order = 50,
	-- load = "later",
	{ -- rex-navigator: navigate windows in tmux and neovim
		"baggiponte/rex-navigator.nvim",
		-- cond = vim.env.TMUX ~= nil and vim.env.TMUX ~= "",
		load = "later",
		config = function()
			require("rex-navigator").setup({
				mappings = true, -- install Ctrl-h/j/k/l in normal mode
				terminal = true, -- also install terminal-mode navigation
				wrap = true,
			})
		end,
	},
	{ -- Smart Splits: manage windows
		"smart-splits-nvim/smart-splits.nvim",
		-- event = "BufWinEnter",
		load = "later",
		version = vim.version.range("3"),
		-- optional: install a backend
		deps = backend and { backend.src } or nil,
		config = function()
			if backend then
				require(backend.mod).setup({})
			end
			require("smart-splits").setup({
				mux = backend and { backend = { backend.mod } } or nil,
				move = { at_edge = "stop" },
			})
		end,
	},
	{ -- edgy.nvim (Window/Layout management)
		"folke/edgy.nvim",
		load = "later",
		opts = function()
			local function trouble(mode, pos)
				return function(_, win)
					local t = vim.w[win].trouble
					return t
						and t.mode == mode
						and t.position == pos
						and t.type == "split"
						and t.relative == "editor"
						and not vim.w[win].trouble_preview
				end
			end
			return {
				-- sizes below 1 are a fraction of the editor
				options = { bottom = { size = 10 }, left = { size = 0.35 } },
				animate = { enabled = false },
				left = {
					{
						title = "Claude",
						ft = "claude-code",
						open = "ClaudeCode",
					},
					{
						title = "Copilot",
						ft = "copilot-chat",
						open = "CopilotChat",
					},
					{ title = "Database", ft = "dbui", open = "DBUI" },
					{
						title = "Grug Far",
						ft = "grug-far",
						open = function()
							require("grug-far").open()
						end,
					},
					{
						title = "Symbols",
						ft = "trouble",
						filter = trouble("symbols", "left"),
						open = "Trouble symbols toggle win.position=left",
					},
					{ title = "Outline", ft = "aerial", open = "AerialToggle" },
				},
				bottom = {
					{
						title = "Diagnostics",
						ft = "trouble",
						filter = trouble("diagnostics", "bottom"),
						open = "Trouble diagnostics toggle win.position=bottom",
					},
					{
						title = "References",
						ft = "trouble",
						filter = trouble("lsp", "bottom"),
						open = "Trouble lsp toggle win.position=bottom",
					},
					{ title = "QuickFix", ft = "qf", open = "copen" },
					{ title = "DB Results", ft = "dbout" },
					{
						title = "Help",
						ft = "help",
						filter = function(buf)
							return vim.bo[buf].buftype == "help"
						end,
						open = "help",
					},
					{
						title = "Terminal",
						ft = "snacks_terminal",
						filter = function(_, win)
							local s = vim.w[win].snacks_win
							return s
								and s.position == "bottom"
								and s.relative == "editor"
						end,
						open = function()
							require("snacks").terminal.toggle()
						end,
					},
				},
				keys = {
					["<c-Right>"] = function(win)
						win:resize("width", 2)
					end,
					["<c-Left>"] = function(win)
						win:resize("width", -2)
					end,
					["<c-Up>"] = function(win)
						win:resize("height", 2)
					end,
					["<c-Down>"] = function(win)
						win:resize("height", -2)
					end,
				},
			}
		end,
		after = function()
			-- edgy only titles its own panels; label the main editor windows ourselves
			local label_main_windows = vim.schedule_wrap(function()
				local ok, editor = pcall(require, "edgy.editor")
				if not ok then
					return
				end
				local navic_expr =
					"%{%v:lua.require'nvim-navic'.get_location()%}"
				-- same pieces as edgy's panel winbar: open icon, then ' ' .. title
				-- local label = '%#EdgyWinBar#%=%#EdgyIconActive#'
				--     .. require('edgy.config').icons.open
				--     .. '%#EdgyTitle# Techdeus%#EdgyWinBar#%='
				local label = "%#EdgyWinBar#%#EdgyIconActive#"
					.. require("edgy.config").icons.open
					.. "%#EdgyTitle# Techdeus%#EdgyWinBar#"
				local full = label .. " " .. navic_expr
				for win in pairs(editor.list_wins().main) do
					local wo = vim.wo[win]
					if
						vim.bo[vim.api.nvim_win_get_buf(win)].buftype
						== ""
					then
						wo.winbar = full
					elseif wo.winbar == full then
						wo.winbar = ""
					end
				end
			end)
			vim.api.nvim_create_autocmd({ "BufWinEnter", "WinNew", "WinClosed" }, {
				group = vim.api.nvim_create_augroup("edgy-main-winbar", {}),
				callback = label_main_windows,
			})
			label_main_windows()
			vim.keymap.set("n", "<leader>ue", function()
				require("edgy").toggle()
			end, { desc = "Edgy Toggle" })
			vim.keymap.set("n", "<leader>uE", function()
				require("edgy").select()
			end, { desc = "Edgy Select Window" })
		end,
	},
	{ -- edgy-group.nvim (Window Management with Groupings)
		"lucobellic/edgy-group.nvim",
		deps = { "folke/edgy.nvim" },
		-- event = "BufWinEnter",
		load = "later",
		after = function()
			local follow = {
				dbout = "d",
				qf = "s",
				["grug-far"] = "s",
				["claude-code"] = "a",
			}
			vim.api.nvim_create_autocmd("FileType", {
				group = vim.api.nvim_create_augroup("edgy-group-follow", {}),
				pattern = vim.tbl_keys(follow),
				callback = function(ev)
					vim.schedule(function()
						require("edgy-group").open_groups_by_key(
							follow[ev.match],
							{ toggle = false }
						)
					end)
				end,
			})

			local function mode(key, desc)
				return vim.keymap.set("n", "<leader>w" .. key, function()
					require("edgy-group").open_groups_by_key(key)
				end, { desc = "Mode: " .. desc })
			end
			mode("a", "AI") -- Claude left
			mode("c", "Copilot") -- Copilot left
			mode("d", "Data lab") -- DBUI right + results bottom
			mode("o", "Code nav") -- symbols right + references bottom
			mode("x", "Triage") -- diagnostics bottom
			mode("s", "Search") -- grug-far right + quickfix bottom
			mode("t", "Terminal")
			vim.keymap.set(
				"n",
				"<a-]>",
				"<cmd>EdgyGroupNext left<cr>",
				{ desc = "Next left group" }
			)
			vim.keymap.set(
				"n",
				"<A-[>",
				"<cmd>EdgyGroupPrev left<cr>",
				{ desc = "Prev right group" }
			)
			vim.keymap.set(
				"n",
				"<A-}>",
				"<cmd>EdgyGroupNext bottom<cr>",
				{ desc = "Next bottom group" }
			)
			vim.keymap.set(
				"n",
				"<A-{>",
				"<cmd>EdgyGroupPrev bottom<cr>",
				{ desc = "Prev bottom group" }
			)
			vim.keymap.set(
				"n",
				"<leader>wg",
				"<cmd>EdgyGroupSelect<cr>",
				{ desc = "Pick group" }
			)
			vim.keymap.set("n", "<leader>wz", function()
				require("edgy").close()
			end, { desc = "Close all edgebars" })
		end,
		opts = {
			groups = {
				left = {
					{ icon = "󰚩", titles = { "Claude" }, pick_key = "a" },
					{ icon = "", titles = { "Copilot" }, pick_key = "c" },
					{ icon = "", titles = { "Database" }, pick_key = "d" },
					{ icon = "", titles = { "Grug Far" }, pick_key = "s" },
					{ icon = "", titles = { "Symbols" }, pick_key = "o" },
				},
				bottom = {
					-- a title must belong to one group per edge: opening a group closes every other group's titles
					{ icon = "", titles = { "Diagnostics" }, pick_key = "x" },
					{ icon = "", titles = { "QuickFix" }, pick_key = "s" },
					{ icon = "", titles = { "References" }, pick_key = "o" },
					{ icon = "", titles = { "DB Results" }, pick_key = "d" },
					{ icon = "", titles = { "Terminal" }, pick_key = "t" },
					{ icon = "󰋖", titles = { "Help" }, pick_key = "h" },
				},
			},
			statusline = {
				clickable = true,
				colored = true,
				separators = { " ", " " },
			},
		},
	},
	{ -- detour.nvim: special floats
		"carbon-steel/detour.nvim",
		-- event = "BufWinEnter",
		load = "later",
		config = function()
			require("detour").setup({})
		end,
		after = function()
			local detour_moves = require("detour.movements")
			vim.keymap.set("n", "<enter>,", ":Detour<cr>")
			vim.keymap.set("n", "<enter>.", ":DetourCurrentWindow<cr>")
			vim.keymap.set("n", "<A-><enter>", function()
				vim.cmd("vsplit")
				require("detour").DetourCurrentWindow()
			end, { desc = "Detour Special" })
			vim.keymap.set({ "n", "t" }, "<C-j>", detour_moves.DetourWinCmdJ)
			vim.keymap.set({ "n", "t" }, "<C-w>j", detour_moves.DetourWinCmdJ)
			vim.keymap.set(
				{ "n", "t" },
				"<C-w><C-j>",
				detour_moves.DetourWinCmdJ
			)

			vim.keymap.set({ "n", "t" }, "<C-h>", detour_moves.DetourWinCmdH)
			vim.keymap.set({ "n", "t" }, "<C-w>h", detour_moves.DetourWinCmdH)
			vim.keymap.set(
				{ "n", "t" },
				"<C-w><C-h>",
				detour_moves.DetourWinCmdH
			)

			vim.keymap.set({ "n", "t" }, "<C-k>", detour_moves.DetourWinCmdK)
			vim.keymap.set({ "n", "t" }, "<C-w>k", detour_moves.DetourWinCmdK)
			vim.keymap.set(
				{ "n", "t" },
				"<C-w><C-k>",
				detour_moves.DetourWinCmdK
			)

			vim.keymap.set({ "n", "t" }, "<C-l>", detour_moves.DetourWinCmdL)
			vim.keymap.set({ "n", "t" }, "<C-w>l", detour_moves.DetourWinCmdL)
			vim.keymap.set(
				{ "n", "t" },
				"<C-w><C-l>",
				detour_moves.DetourWinCmdL
			)

			vim.keymap.set({ "n", "t" }, "<C-w>w", detour_moves.DetourWinCmdW)
			vim.keymap.set(
				{ "n", "t" },
				"<C-w><C-w>",
				detour_moves.DetourWinCmdW
			)

			vim.api.nvim_create_autocmd("BufWinEnter", {
				group = vim.api.nvim_create_augroup(
					"MarkdownDetour",
					{ clear = true }
				),
				pattern = "*.md",
				desc = "Open markdown files in a Detour window",
				callback = function(args)
					local win = vim.api.nvim_get_current_win()
					-- Already in a float (a Detour, picker or preview): leave it there.
					if vim.api.nvim_win_get_config(win).relative ~= "" then
						return
					end
					-- Out of the autocmd, so the window is done switching buffers.
					vim.schedule(function()
						if
							not vim.api.nvim_win_is_valid(win)
							or vim.api.nvim_win_get_buf(win) ~= args.buf
						then
							return
						end
						local ok, detour = pcall(require, "detour")
						if not ok then
							return
						end
						vim.api.nvim_set_current_win(win)
						vim.cmd("vsplit")
						local popup = detour.DetourCurrentWindow()
						if not popup then
							return
						end -- no room for one
						-- Give the window underneath its old buffer back, if it had one.
						local alt = vim.fn.bufnr("#")
						vim.api.nvim_win_call(win, function()
							if
								alt > 0
								and alt ~= args.buf
								and vim.api.nvim_buf_is_valid(alt)
							then
								vim.api.nvim_win_set_buf(win, alt)
							end
						end)
					end)
				end,
			})
		end,
	},
	{ -- nvim-window: jump to window by letter
		src = "https://codeberg.org/yorickpeterse/nvim-window",
		keys = {
			{
				"<leader>WJ",
				function()
					require("nvim-window").pick()
				end,
				desc = "nvim-window: Jump to window",
			},
		},
		config = function()
			require("nvim-window").setup({
				-- The characters available for hinting windows.
				chars = {
					"a",
					"b",
					"c",
					"d",
					"e",
					"f",
					"g",
					"h",
					"i",
					"j",
					"k",
					"l",
					"m",
					"n",
					"o",
					"p",
					"q",
					"r",
					"s",
					"t",
					"u",
					"v",
					"w",
					"x",
					"y",
					"z",
				},
				normal_hl = "Normal",
				border = "single",
				render = "float",
			})
		end,
	},
}
