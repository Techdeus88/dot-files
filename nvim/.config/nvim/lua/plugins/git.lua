local is_git = require("configs.funcs.git").is_git_repo()
return {
	group = "git",
	order = 50,
	event = { "BufRead", "BufNewFile" },
	{ -- blame.nvim: gg
		"FabijanZulj/blame.nvim",
		load = "later",
		cond = is_git,
		config = function(_, opts)
			require("blame").setup(opts)
		end,
		opts = { blame_options = { "-w" } },
	},
	{ -- gitsigns.nvim: signs in the gutter
		"lewis6991/gitsigns.nvim",
		load = "later",
		cond = is_git,
		config = function()
			local signs = require("gitsigns")

			local function gitsigns_visual_op(op)
				return function()
					return require("gitsigns")[op]({
						vim.fn.line("."),
						vim.fn.line("v"),
					})
				end
			end

			signs.setup({
				signs = {
					add = { text = "▎" },
					change = { text = "▎" },
					delete = { text = "_" },
					topdelete = { text = "‾" },
					changedelete = { text = "~" },
					untracked = { text = "┆" },
				},
				signcolumn = true, -- Toggle with `:Gitsigns toggle_signs`
				numhl = false, -- Toggle with `:Gitsigns toggle_numhl`
				linehl = false, -- Toggle with `:Gitsigns toggle_linehl`
				word_diff = false, -- Toggle with `:Gitsigns toggle_word_diff`
				watch_gitdir = { interval = 700, follow_files = true },
				attach_to_untracked = true,
				-- current_line_blame = EcoVim.plugins.git.blame_line, -- Toggle with `:Gitsigns toggle_current_line_blame`
				current_line_blame_opts = {
					virt_text = true,
					virt_text_pos = "eol", -- 'eol' | 'overlay' | 'right_align'
					delay = 700,
					ignore_whitespace = false,
				},
				current_line_blame_formatter = "<author>, <author_time:%Y-%m-%d> - <summary>",
				sign_priority = 6,
				update_debounce = 100,
				status_formatter = nil, -- Use default
				max_file_length = 40000,
				preview_config = {
					-- Options passed to nvim_open_win
					-- border = EcoVim.ui.float.border,
					style = "minimal",
					relative = "cursor",
					row = 0,
					col = 1,
				},
				on_attach = function(bufnr)
					local gs = package.loaded["gitsigns"]

					local function map(mode, l, r, opts)
						opts = opts or {}
						opts.buffer = bufnr
						vim.keymap.set(mode, l, r, opts)
					end

					-- ╭──────────────────────────────────────────────────────────╮
					-- │ Keymappings                                              │
					-- ╰──────────────────────────────────────────────────────────╯

					-- Navigation
					map("n", "]c", function()
						if vim.wo.diff then
							return "]c"
						end
						vim.schedule(function()
							gs.next_hunk()
						end)
						return "<Ignore>"
					end, { expr = true })

					map("n", "[c", function()
						if vim.wo.diff then
							return "[c"
						end
						vim.schedule(function()
							gs.prev_hunk()
						end)
						return "<Ignore>"
					end, { expr = true })

					-- Actions
					map(
						"n",
						"<leader>ghs",
						gs.stage_hunk,
						{ desc = "stage hunk" }
					)
					map(
						"n",
						"<leader>ghr",
						gs.reset_hunk,
						{ desc = "reset hunk" }
					)
					map(
						"v",
						"<leader>ghs",
						gitsigns_visual_op("stage_hunk"),
						{ desc = "stage selected hunk" }
					)
					map(
						"v",
						"<leader>ghr",
						gitsigns_visual_op("reset_hunk"),
						{ desc = "reset selected hunk" }
					)
					map(
						"n",
						"<leader>ghS",
						gs.stage_buffer,
						{ desc = "stage buffer" }
					)
					map(
						"n",
						"<leader>ghu",
						gs.undo_stage_hunk,
						{ desc = "undo stage" }
					)
					map(
						"n",
						"<leader>ghR",
						gs.reset_buffer,
						{ desc = "reset buffer" }
					)
					map(
						"n",
						"<leader>ghp",
						gs.preview_hunk,
						{ desc = "preview hunk" }
					)
					map("n", "<leader>gm", function()
						gs.blame_line({ full = true })
					end, { desc = "blame line" })
					map("n", "<leader>ghd", gs.diffthis, { desc = "diff hunk" })
					map(
						"n",
						"<leader>ght",
						gs.toggle_deleted,
						{ desc = "toggle deleted" }
					)

					-- Text object
					map({ "o", "x" }, "ih", ":<C-U>Gitsigns select_hunk<CR>")
				end,
			})
		end,
	},
	{ "tpope/vim-fugitive" },
	{ -- neogit (A git interface)
		"NeogitOrg/neogit",
		cmd = "Neogit",
		keys = {
			{ "<leader>ug", "<cmd>Neogit<cr>", desc = "Toogle Neogit UI" },
		},
		config = function()
			require("neogit").setup({
				disable_context_highlighting = true,
				disable_insert_on_commit = "auto",

				filewatcher = { interval = 1000, enabled = true },

				graph_style = "unicode",
				process_spinner = false,
				kind = "replace",

				floating = {
					relative = "editor",
					width = 0.6,
					height = 0.4,
					style = "minimal",
					border = "rounded",
				},

				disable_line_numbers = true,
				disable_relative_line_numbers = true,
				console_timeout = 2000,
				auto_show_console = true,
				auto_close_console = true,
				notification_icon = "󰊢 ",

				status = {
					show_head_commit_hash = true,
					recent_commit_count = 10,
					HEAD_padding = 10,
					HEAD_folded = false,
					mode_padding = 3,
					mode_text = {
						M = "modified",
						N = "new file",
						A = "added",
						D = "deleted",
						C = "copied",
						U = "updated",
						R = "renamed",
						T = "changed",
						DD = "unmerged",
						AU = "unmerged",
						UD = "unmerged",
						UA = "unmerged",
						DU = "unmerged",
						AA = "unmerged",
						UU = "unmerged",
						["?"] = "",
					},
				},

				commit_editor = {
					kind = "floating",
					show_staged_diff = true,
					staged_diff_split_kind = "split",
					spell_check = false,
				},

				commit_select_view = { kind = "tab" },
				commit_view = {
					kind = "vsplit",
					verify_commit = vim.fn.executable("gpg") == 1,
				},
				log_view = { kind = "tab" },
				rebase_editor = { kind = "auto" },
				reflog_view = { kind = "tab" },
				merge_editor = { kind = "auto" },
				preview_buffer = { kind = "floating_console" },
				popup = { kind = "split", show_title = false },
				stash = { kind = "tab" },
				refs_view = { kind = "tab" },

				signs = {
					hunk = { "", "" },
					item = { "", "" },
					section = { "", "" },
				},

				integrations = {
					telescope = false,
					fzf_lua = false,
					mini_pick = false,
					snacks = true,
				},

				sections = {
					sequencer = { folded = false, hidden = false },
					untracked = { folded = false, hidden = false },
					unstaged = { folded = false, hidden = false },
					staged = { folded = false, hidden = false },
					stashes = { folded = true, hidden = false },
					recent = { folded = true, hidden = false },
					rebase = { folded = true, hidden = false },
				},

				mappings = {
					commit_editor = {
						["q"] = "Close",
						["C"] = "Submit",
						["X"] = "Abort",
					},
					status = {
						["q"] = "Close",
						["s"] = "Stage",
						["u"] = "Unstage",
					},
					popup = {
						["c"] = "CommitPopup",
						["P"] = "PushPopup",
						["p"] = "PullPopup",
					},
				},
			})
		end,
	},
}
