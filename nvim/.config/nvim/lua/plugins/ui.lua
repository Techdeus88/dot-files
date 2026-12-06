return {
	group = "ui",
	event = { "BufReadPost", "BufNewFile" },
	onrder = 50,
	{
		"NMAC427/guess-indent.nvim",
		opts = {},
		after = function() -- files opened before it loaded
			for _, buf in ipairs(vim.api.nvim_list_bufs()) do
				if
					vim.api.nvim_buf_is_loaded(buf)
					and vim.bo[buf].buftype == ""
				then
					require("guess-indent").set_from_buffer(buf, true, true)
				end
			end
		end,
	},
	{ -- visual-whitespace.nvim: whitespace
		"mcauley-penney/visual-whitespace.nvim",
		version = "main",
		event = "ModeChanged *:[vV\22]",
		config = function()
			require("visual-whitespace").setup({
				whitespace = { " ", "\t" },
				highlight = { link = "LineNr" },
			})
		end,
		after = function()
			vim.keymap.set({ "n", "v" }, "<leader>tW", function()
				require("visual-whitespace").toggle()
			end, { desc = "Toggle visual whitespace" })
		end,
	},
	{ -- incline.nvim floating statusline, winbar or simple bar
		"b0o/incline.nvim",
		config = function()
			local Incline = require("incline")
			vim.api.nvim_create_autocmd("User", {
				pattern = "CinchLater",
				callback = function()
					Incline.refresh()
				end,
			})
			local function session_status()
				if vim.v.this_session == "" then
					return "  No session" -- no session loaded or saved yet
				end
				local ok, lib = pcall(require, "auto-session.lib")
				if not ok then
					return "  No session"
				end

				return "󰌶 " .. lib.current_session_name(true)
			end

			local bit = require("bit")
			-- Segment colours, left to right. The last segment (ft) always takes the
			-- final entry; earlier ones step back through the list. Swap in
			-- "#000000" as the last entry to end the pill at black instead of white.
			local PALETTE = { "#9b9b9b", "#6a6a6a", "#383838", "#201f1f" } -- Red, Light Red, Gray, White

			local function hl_color(name, attr)
				return vim.api.nvim_get_hl(0, { name = name, link = false })[attr]
			end

			local function is_light(c)
				local r = bit.rshift(c, 16)
				local g = bit.band(bit.rshift(c, 8), 0xff)
				local b = bit.band(c, 0xff)
				return 0.299 * r + 0.587 * g + 0.114 * b > 140
			end

			-- Pick each segment's background from PALETTE, right-aligned so the
			-- last segment always gets the final colour. Text colour is chosen
			-- from the background's luminance against the colorscheme's bg/fg.
			local function shades(count)
				local dark = hl_color("Normal", "bg") or 0x000000
				local light = hl_color("Normal", "fg") or 0xffffff
				if is_light(dark) then
					dark, light = light, dark
				end
				local out = {}
				for i = 1, count do
					local idx = math.max(1, #PALETTE - (count - i))
					local bg = PALETTE[idx]
					local c = tonumber(bg:sub(2), 16)
					out[i] = {
						bg = bg,
						fg = string.format(
							"#%06x",
							is_light(c) and dark or light
						),
					}
				end
				return out
			end

			-- Plain text of a statusline-format string (`%#Group#text%*`), trimmed
			local function widget_text(str, win)
				if str == "" then
					return ""
				end
				local res = vim.api.nvim_eval_statusline(str, { winid = win })
				return vim.trim(res.str)
			end

			-- Same text as `widget_text`, split into parts `{ text, hl = group }` so each
			-- piece keeps its own highlight colour; outer whitespace is trimmed
			local function widget_parts(str, win)
				if str == "" then
					return {}
				end
				local res = vim.api.nvim_eval_statusline(str, {
					winid = win,
					highlights = true,
				})
				local parts, hls = {}, res.highlights or {}
				for i, h in ipairs(hls) do
					local stop = hls[i + 1] and hls[i + 1].start or #res.str
					local text = res.str:sub(h.start + 1, stop)
					if text ~= "" then
						parts[#parts + 1] = { text, hl = h.group }
					end
				end
				if parts[1] then
					parts[1][1] = (parts[1][1]:gsub("^%s+", ""))
				end
				if parts[#parts] then
					parts[#parts][1] = (parts[#parts][1]:gsub("%s+$", ""))
				end
				local out = {}
				for _, p in ipairs(parts) do
					if p[1] ~= "" then
						out[#out + 1] = p
					end
				end
				return out
			end

			-- Segments chained by rounded caps: each left cap sits on the previous
			-- segment's colour, and one right cap closes the pill on the window bg
			-- A segment is a string or a list of parts `{ text, hl = group }`; a
			-- part's text takes its group's fg, else the segment's
			local function pill(segments)
				local colors = shades(#segments)
				local out, prev = {}, nil
				for i, seg in ipairs(segments) do
					local c = colors[i]
					local parts = type(seg) == "table" and seg or { { seg } }
					out[#out + 1] = { "\u{E0B6}", guifg = c.bg, guibg = prev }
					out[#out + 1] = { " ", guibg = c.bg }
					for _, p in ipairs(parts) do
						local fg = p.hl and hl_color(p.hl, "fg")
						out[#out + 1] = {
							p[1],
							guifg = fg and string.format("#%06x", fg) or c.fg,
							guibg = c.bg,
						}
					end
					out[#out + 1] = { " ", guibg = c.bg }
					prev = c.bg
				end
				-- if prev then
				-- out[#out + 1] = { "\u{E0B4}", guifg = prev }
				-- end
				return out
			end
			local Winline = getmetatable(require("incline.winline")(0)).__index
			Winline.get_win_geom_row = function(self)
				return math.floor(
					vim.api.nvim_win_get_height(self.target_win) / 2
				)
			end
			Incline.setup({
				hide = {
					cursorline = "smart",
				},
				render = function(props)
					local segments = { session_status() }

					-- Git branch/state, moved here from the statusline
					local git =
						widget_parts(Config.sl_git_for(props.buf), props.win)
					if #git > 0 then
						segments[#segments + 1] = git
					end

					-- Diagnostic counts, moved here from the statusline
					local diag =
						widget_parts(Config.sl_diag_for(props.buf), props.win)
					if #diag > 0 then
						segments[#segments + 1] = diag
					end

					local ft = vim.bo[props.buf].filetype
					if ft ~= "" then
						local MiniIcons = package.loaded["mini.icons"]
						segments[#segments + 1] = MiniIcons
								and (MiniIcons.get("filetype", ft) .. " " .. ft)
							or ft
					end

					return pill(segments)
				end,
				ignore = {
					-- only real files: no special buftype, a name, and not a scheme:// buffer
					buftypes = function(bufnr, buftype)
						local name = vim.api.nvim_buf_get_name(bufnr)
						return buftype ~= ""
							or name == ""
							or name:match("^%w[%w+.-]*://") ~= nil
					end,
					filetypes = { "help", "qf", "outline" },
					floating_wins = true,
					unlisted_buffers = true,
					-- edgy panels are never the editor, even when they hold a file
					wintypes = function(winid, wintype)
						if wintype ~= "" then
							return true
						end
						local edgy = package.loaded["edgy.editor"]
						return edgy ~= nil and edgy.get_win(winid) ~= nil
					end,
				},
				window = {
					margin = {
						horizontal = 0,
						vertical = 0,
					},
					options = {
						signcolumn = "no",
						wrap = false,
					},
					overlap = {
						borders = true,
						statusline = false,
						tabline = false,
						winbar = false,
					},
					-- No padding: it would draw a bg-coloured cell outside the caps
					padding = 0,
					padding_char = " ",
					-- Float bg = editor bg, so the area around the caps disappears
					winhighlight = {
						active = {
							Normal = "Normal",
							EndOfBuffer = "None",
							Search = "None",
						},
						inactive = {
							Normal = "Normal",
							EndOfBuffer = "None",
							Search = "None",
						},
					},
					placement = {
						horizontal = "right",
						vertical = "top",
					},
					width = "fit",
				},
			})
		end,
	},
	{ -- neo-tree: file explorer
		"nvim-neo-tree/neo-tree.nvim",
		version = vim.version.range("3"),
		cmd = "Neotree",
		keys = {
			{
				"<leader>e",
				function()
					local path = vim.fn.expand("%:p")
					require("neo-tree.command").execute({
						action = "focus",
						source = "filesystem",
						position = "left",
						reveal_file = vim.uv.fs_stat(path) and path
							or vim.fn.getcwd(),
						reveal_force_cwd = true,
					})
				end,
				desc = "Open neo-tree at current file or working directory",
			},
		},
		deps = { "nvim-lua/plenary.nvim", "MunifTanjim/nui.nvim" },
		config = function()
			-- Define Vim global for LSP
			---@diagnostic disable-next-line: undefined-global
			local vim = vim
			-- Neo-tree Setup
			local options = {
				close_if_last_window = true,
				popup_border_style = "rounded",
				enable_git_status = true,
				enable_diagnostics = true,
				sort_case_insensitive = true,
				log_level = "info", -- Fix: String instead of number (trace|debug|info|warn|error|fatal)
				log_to_file = false,
				-- Define sources
				sources = { "filesystem", "buffers", "git_status" },
				source_selector = {
					winbar = true, -- Enables the source selector in the window bar
					statusline = false, -- Disables the source selector in the statusline
					content_layout = "center",
					sources = { -- Defines the displayed tabs
						{
							source = "filesystem",
							display_name = Config.icons.document .. " Files ",
						},
						{
							source = "buffers",
							display_name = Config.icons.formatter
								.. " Buffers ",
						},
						{
							source = "git_status",
							display_name = Config.icons.branch .. " Git ",
						},
					},
				},
				default_component_configs = {
					container = { enable_character_fade = true },
					indent = {
						indent_size = 2,
						padding = 1,
						with_markers = true,
						-- indent_marker = icons.get("indent"),
						-- last_indent_marker = icons.get("indent"),
						highlight = "NeoTreeIndentMarker",
						with_expanders = true,
						-- expander_collapsed = icons.ui.arrow_right,
						-- expander_expanded = icons.ui.arrow_down,
						expander_highlight = "NeoTreeExpander",
					},
					icon = {
						-- folder_closed = icons.files.folder.default,
						-- folder_open = icons.files.folder.open,
						-- folder_empty = icons.files.folder.empty,
						-- folder_empty_open = icons.files.folder.empty_open,
						-- default = icons.files.default,
						highlight = "NeoTreeFileIcon",
					},
					modified = {
						symbol = Config.icons.bullet,
						highlight = "NeoTreeModified",
					},
					diagnostics = {
						symbols = {
							-- error = icons.diagnostics.error .. " ",
							-- warn = icons.diagnostics.warn .. " ",
							-- info = icons.diagnostics.info .. " ",
							-- hint = icons.diagnostics.hint .. " ",
						},
						highlights = {
							error = "DiagnosticSignError",
							warn = "DiagnosticSignWarn",
							info = "DiagnosticSignInfo",
							hint = "DiagnosticSignHint",
						},
					},
					name = {
						trailing_slash = false,
						use_git_status_colors = true,
						highlight = "NeoTreeFileName",
						highlight_opened_files = true, -- Highlight opened files
						highlight_diagnostics = true,
					},
					git_status = {
						symbols = {
							-- added = icons.git.addedsymbol,
							-- modified = icons.git.changesymbol,
							-- deleted = icons.git.deletesymbol,
							-- renamed = icons.git.renamed,
							-- untracked = icons.git.untracked,
							-- ignored = icons.git.ignored,
							-- unstaged = icons.git.unstaged,
							-- staged = icons.git.staged,
							-- conflict = icons.git.unmerged,
						},
					},
				},
				window = {
					position = "right",
					width = 40,
					mapping_options = { noremap = true, nowait = true },
					mappings = {
						["<space>"] = { "toggle_node", nowait = false },
						["<2-LeftMouse>"] = "open",
						["<cr>"] = "open",
						["S"] = "open_split",
						["s"] = "open_vsplit",
						["t"] = "open_tabnew",
						["w"] = "open_with_window_picker",
						["C"] = "close_node",
						["a"] = "add",
						["A"] = "add_directory",
						["d"] = "delete",
						["r"] = "rename",
						["y"] = "copy_to_clipboard",
						["x"] = "cut_to_clipboard",
						["p"] = "paste_from_clipboard",
						["c"] = "copy",
						["m"] = "move",
						["q"] = "close_window",
						["R"] = "refresh",
						["?"] = "show_help",
						["<"] = "prev_source",
						[">"] = "next_source",
					},
				},
				filesystem = {
					filtered_items = {
						visible = false,
						hide_dotfiles = false,
						hide_gitignored = false,
						hide_hidden = true,
						hide_by_name = { "node_modules" },
						hide_by_pattern = { "*.meta" },
						always_show = { ".gitignored" },
						never_show = { ".DS_Store", "thumbs.db" },
						never_show_by_pattern = { "*.meta" },
					},
					follow_current_file = { enabled = true },
					hijack_netrw_behavior = "open_default",
					use_libuv_file_watcher = true, -- Enables file watcher for automatic updates
				},
				buffers = {
					follow_current_file = { enabled = true },
					group_empty_dirs = true,
					show_unloaded = true,
				},
				git_status = { window = { position = "float" } },
			}

			require("neo-tree").setup(options)

			-- Custom colors for Neo-tree
			vim.api.nvim_create_autocmd("ColorScheme", {
				callback = function()
					-- Neon-orange color for indent lines
					vim.api.nvim_set_hl(
						0,
						"NeoTreeIndentMarker",
						{ fg = "#ff9e64" }
					) -- Neon-orange
					vim.api.nvim_set_hl(
						0,
						"NeoTreeExpander",
						{ fg = "#ff9e64" }
					) -- Neon-orange
				end,
			})

			-- Execute the function immediately (not only on ColorScheme event)
			vim.api.nvim_set_hl(0, "NeoTreeIndentMarker", { fg = "#ff9e64" })
			vim.api.nvim_set_hl(0, "NeoTreeExpander", { fg = "#ff9e64" })
		end,
	},
	{ -- screenkey.nvim (Key presses seen)
		"NStefan002/screenkey.nvim",
		version = "main",
		cmd = "Screenkey",
		opts = {
			win_opts = { row = 8, border = "rounded" },
			keys = {
				["<ESC>"] = "⎋",
				["<BS>"] = "󰌥",
				["<DEL>"] = "⌦",
				["CTRL"] = "⌃",
				["ALT"] = "⌥",
				["SUPER"] = "⌘",
			},
		},
	},
}
