-- Plugin keymaps, one section per plugin, keyed by mode:
--   normal / visual / select / insert / operator / terminal / command
--   on_attach = { <mode> = {...} }   buffer-local, bound by keys.attach(name, buf)
-- Entries are tuples { lhs, rhs, desc, opts? }, the same shape as every other keymap section.
-- `opts.mode` (the 4th element) overrides the section; a nil rhs is a lazy-load trigger only.
-- Each plugin binds its own section:
--   keys = keys.spec(name)   on the spec: pep lazy-loads on the key, then maps it
--   keys.set(name)           in config/after/init: mapped once the plugin is set up
--   keys.attach(name, buf)   in a plugin's on_attach / buffer callback
-- Nothing under <leader> is a leaf: every key lives inside a which-key group.
local M = {}

M["snacks.nvim"] = {
	normal = {
		-- Top Pickers & Explorer
		-- {
		-- 	"<leader>ff",
		-- 	function()
		-- 		require("snacks").picker.smart()
		-- 	end,
		-- 	"Smart Find Files",
		-- },
		-- Buffers: <leader>fb
		-- Grep: <leader>sg
		-- Command History: <leader>sc
		{
			"<leader>nt",
			function()
				require("snacks").picker.notifications()
			end,
			"Notification History",
		},
		{
			"<leader>fc",
			function()
				require("snacks").picker.files({
					cwd = vim.fn.stdpath("config"),
				})
			end,
			"Find Config File",
		},
		{
			"<leader>fp",
			function()
				require("configs.session").projects()
			end,
			"Projects",
		},
		{
			"<leader>fr",
			function()
				require("snacks").picker.recent()
			end,
			"Recent",
		},
		-- git
		-- <leader>gb is blame.nvim's (see M["blame.nvim"])
		{
			"<leader>gl",
			function()
				require("snacks").picker.git_log()
			end,
			"Git Log",
		},
		{
			"<leader>gL",
			function()
				require("snacks").picker.git_log_line()
			end,
			"Git Log Line",
		},
		{
			"<leader>gs",
			function()
				require("snacks").picker.git_status()
			end,
			"Git Status",
		},
		{
			"<leader>gS",
			function()
				require("snacks").picker.git_stash()
			end,
			"Git Stash",
		},
		{
			"<leader>gd",
			function()
				require("snacks").picker.git_diff()
			end,
			"Git Diff (Hunks)",
		},
		{
			"<leader>gf",
			function()
				require("snacks").picker.git_log_file()
			end,
			"Git Log File",
		},
		-- gh
		{
			"<leader>gi",
			function()
				require("snacks").picker.gh_issue()
			end,
			"GitHub Issues (open)",
		},
		{
			"<leader>gI",
			function()
				require("snacks").picker.gh_issue({ state = "all" })
			end,
			"GitHub Issues (all)",
		},
		{
			"<leader>gp",
			function()
				require("snacks").picker.gh_pr()
			end,
			"GitHub Pull Requests (open)",
		},
		{
			"<leader>gP",
			function()
				require("snacks").picker.gh_pr({ state = "all" })
			end,
			"GitHub Pull Requests (all)",
		},
		-- Grep
		{
			"<leader>sb",
			function()
				require("snacks").picker.lines()
			end,
			"Buffer Lines",
		},
		{
			"<leader>sB",
			function()
				require("snacks").picker.grep_buffers()
			end,
			"Grep Open Buffers",
		},
		{
			"<leader>sg",
			function()
				require("snacks").picker.grep()
			end,
			"Grep",
		},
		{
			"<leader>sw",
			function()
				require("snacks").picker.grep_word()
			end,
			"Visual selection or word",
		},
		-- search
		{
			'<leader>s"',
			function()
				require("snacks").picker.registers()
			end,
			"Registers",
		},
		{
			"<leader>s/",
			function()
				require("snacks").picker.search_history()
			end,
			"Search History",
		},
		{
			"<leader>sa",
			function()
				require("snacks").picker.autocmds()
			end,
			"Autocmds",
		},
		{
			"<leader>sb",
			function()
				require("snacks").picker.lines()
			end,
			"Buffer Lines",
		},
		{
			"<leader>sc",
			function()
				require("snacks").picker.command_history()
			end,
			"Command History",
		},
		{
			"<leader>sC",
			function()
				require("snacks").picker.commands()
			end,
			"Commands",
		},
		{
			"<leader>sd",
			function()
				require("snacks").picker.diagnostics()
			end,
			"Diagnostics",
		},
		{
			"<leader>sD",
			function()
				require("snacks").picker.diagnostics_buffer()
			end,
			"Buffer Diagnostics",
		},
		{
			"<leader>sh",
			function()
				require("snacks").picker.help()
			end,
			"Help Pages",
		},
		{
			"<leader>sH",
			function()
				require("snacks").picker.highlights()
			end,
			"Highlights",
		},
		{
			"<leader>si",
			function()
				require("snacks").picker.icons()
			end,
			"Icons",
		},
		{
			"<leader>sj",
			function()
				require("snacks").picker.jumps()
			end,
			"Jumps",
		},
		{
			"<leader>sk",
			function()
				require("snacks").picker.keymaps()
			end,
			"Keymaps",
		},
		{
			"<leader>sl",
			function()
				require("snacks").picker.loclist()
			end,
			"Location List",
		},
		{
			"<leader>sm",
			function()
				require("snacks").picker.marks()
			end,
			"Marks",
		},
		{
			"<leader>sM",
			function()
				require("snacks").picker.man()
			end,
			"Man Pages",
		},
		{
			"<leader>sp",
			function()
				require("snacks").picker.lazy()
			end,
			"Search for Plugin Spec",
		},
		{
			"<leader>sq",
			function()
				require("snacks").picker.qflist()
			end,
			"Quickfix List",
		},
		{
			"<leader>sR",
			function()
				require("snacks").picker.resume()
			end,
			"Resume",
		},
		{
			"<leader>su",
			function()
				require("snacks").picker.undo()
			end,
			"Undo History",
		},
		{
			"<leader>uC",
			function()
				require("snacks").picker.colorschemes()
			end,
			"Colorschemes",
		},
		-- -- LSP
		-- {
		-- 	"gd",
		-- 	function()
		-- 		require("snacks").picker.lsp_definitions()
		-- 	end,
		-- 	"Goto Definition",
		-- },
		-- {
		-- 	"gD",
		-- 	function()
		-- 		require("snacks").picker.lsp_declarations()
		-- 	end,
		-- 	"Goto Declaration",
		-- },
		-- {
		-- 	"gr",
		-- 	function()
		-- 		require("snacks").picker.lsp_references()
		-- 	end,
		-- 	nowait = true,
		-- 	"References",
		-- },
		-- {
		-- 	"gI",
		-- 	function()
		-- 		require("snacks").picker.lsp_implementations()
		-- 	end,
		-- 	"Goto Implementation",
		-- },
		-- {
		-- 	"gy",
		-- 	function()
		-- 		require("snacks").picker.lsp_type_definitions()
		-- 	end,
		-- 	"Goto T[y]pe Definition",
		-- },
		-- {
		-- 	"gai",
		-- 	function()
		-- 		require("snacks").picker.lsp_incoming_calls()
		-- 	end,
		-- 	"C[a]lls Incoming",
		-- },
		-- {
		-- 	"gao",
		-- 	function()
		-- 		require("snacks").picker.lsp_outgoing_calls()
		-- 	end,
		-- 	"C[a]lls Outgoing",
		-- },
		-- {
		-- 	"<leader>ss",
		-- 	function()
		-- 		require("snacks").picker.lsp_symbols()
		-- 	end,
		-- 	"LSP Symbols",
		-- },
		-- {
		-- 	"<leader>sS",
		-- 	function()
		-- 		require("snacks").picker.lsp_workspace_symbols()
		-- 	end,
		-- 	"LSP Workspace Symbols",
		-- },
		-- Other
		{
			"<leader>zz",
			function()
				require("snacks").zen()
			end,
			"Toggle Zen Mode",
		},
		{
			"<leader>zZ",
			function()
				require("snacks").zen.zoom()
			end,
			"Toggle Zoom",
		},
		{
			"<leader>bS",
			function()
				require("snacks").scratch.select()
			end,
			"Select Scratch Buffer",
		},
		-- Notification History: <leader>nt
		{
			"<leader>cR",
			function()
				require("snacks").rename.rename_file()
			end,
			"Rename File",
		},
		-- <leader>gB is blame.nvim's (see M["blame.nvim"])
		{
			"<leader>gg",
			function()
				require("snacks").lazygit()
			end,
			"Lazygit",
		},
		{
			"<leader>un",
			function()
				require("snacks").notifier.hide()
			end,
			"Dismiss All Notifications",
		},
		{
			"<c-/>",
			function()
				require("snacks").terminal()
			end,
			"Toggle Terminal",
		},
		{
			"<c-_>",
			function()
				require("snacks").terminal()
			end,
			"which_key_ignore",
		},
		{
			"]]",
			function()
				require("snacks").words.jump(vim.v.count1)
			end,
			"Next Reference",
		},
		{
			"[[",
			function()
				require("snacks").words.jump(-vim.v.count1)
			end,
			"Prev Reference",
		},
		{
			"<leader>uN",
			function()
				require("snacks").win({
					file = vim.api.nvim_get_runtime_file("doc/news.txt", false)[1],
					width = 0.6,
					height = 0.6,
					wo = {
						spell = false,
						wrap = false,
						signcolumn = "yes",
						statuscolumn = " ",
						conceallevel = 3,
					},
				})
			end,
			"Neovim News",
		},
		{
			"<leader>us",
			function()
				require("snacks").toggle.option("spell", { name = "Spelling" })
			end,
			"Toggle Spelling",
		},
		{
			"<leader>uw",
			function()
				require("snacks").toggle.option("wrap", { name = "Wrap" })
			end,
			"Toggle Wrap",
		},
		{
			"<leader>uL",
			function()
				require("snacks").toggle.option("relativenumber", { name = "Relative Number" })
			end,
			"Toggle Relative Number",
		},
		{
			"<leader>ud",
			function()
				require("snacks").toggle.diagnostics()
			end,
			"Toggle Diagnostics",
		},
		{
			"<leader>ul",
			function()
				require("snacks").toggle.line_number()
			end,
			"Toggle Line Number",
		},
		{
			"<leader>uc",
			function()
				require("snacks").toggle.option("conceallevel", {
					off = 0,
					on = vim.o.conceallevel > 0 and vim.o.conceallevel or 2,
				})
			end,
			"Toggle Conceal",
		},
		{
			"<leader>uT",
			function()
				require("snacks").toggle.treesitter()
			end,
			"Toggle Treesitter",
		},
		{
			"<leader>ub",
			function()
				require("snacks").toggle.option("background", {
					{ off = "light", on = "dark", name = "Dark Background" },
				})
			end,
			"Toggle Background",
		},
		{
			"<leader>uh",
			function()
				require("snacks").toggle.inlay_hints()
			end,
			"Toggle Inlay Hints",
		},
		{
			"<leader>ug",
			function()
				require("snacks").toggle.indent()
			end,
			"Toggle Indent",
		},
		{
			"<leader>uD",
			function()
				require("snacks").toggle.dim()
			end,
			"Toggle Dim",
		},
	},
}

-- ── git (modules/git.lua) ────────────────────────────────────────────
-- Handed to pep with `keys = require("configs.keys").spec(<name>)`, so a key also
-- lazy-loads its plugin.

M["vdiff.nvim"] = {
	normal = {
		-- The ref list, its sections and its diffstat preview live in vdiff
		{
			"<leader>gc",
			"<Cmd>VDiffComparePick<CR>",
			"Git: compare with a ref",
		},
		{
			"<leader>gC",
			"<Cmd>VDiffCompareRefsPick<CR>",
			"Git: compare two refs",
		},
		-- <leader>gd and <leader>gf are snacks' (Git Diff (Hunks) / Git Log File); these
		-- were never live, vdiff only mapped them after a :VDiff* command had loaded it
		-- { "<leader>gd", "<Cmd>VDiffCompare<CR>", "Git: working tree (all files)" },
		-- { "<leader>gf", "<Cmd>VDiff<CR>", "Git: diff file vs HEAD" },
		{
			"<leader>gD",
			"<Cmd>VDiffCompare --staged<CR>",
			"Git: staged (all files)",
		},
		{ "<leader>gV", "<Cmd>VDiffHistory<CR>", "Git: file history" },
		{ "<leader>gx", "<Cmd>VDiffClose<CR>", "Git: close all" },
		-- 3-way merge view (LOCAL | RESULT | REMOTE)
		{ "<leader>gm", "<Cmd>VMerge<CR>", "Git: merge conflicts" },
		{ "<leader>gF", "<Cmd>VDiffPick<CR>", "Git: diff file (universal)" },
		{ "<leader>g2", "<Cmd>VDiffFiles<CR>", "Git: compare 2 files" },
		{
			"<leader>gy",
			"<Cmd>VDiffClipboard<CR>",
			"Git: diff clipboard vs file",
		},

		-- REVIEW: MR/PR review on top of vdiff (gitlab/github). <leader>gr is a prefix
		-- only: binding it too would make it wait for timeoutlen on every press.
		{
			"<leader>gro",
			"<Cmd>VDiffReview<CR>",
			"Git: review current branch MR/PR",
		},
		{
			"<leader>gR",
			"<Cmd>VDiffReviewList<CR>",
			"Git: pick MR/PR to review",
		},
		{ "<leader>grr", "<Cmd>VDiffReviewReload<CR>", "Git: reload review" },
		{ "<leader>grx", "<Cmd>VDiffReviewClose<CR>", "Git: close review" },
		{
			"<leader>grc",
			"<Cmd>VDiffReviewComment<CR>",
			"Git: comment on line",
		},
		{ "<leader>gra", "<Cmd>VDiffReviewActions<CR>", "Git: review actions" },
		{ "<leader>grs", "<Cmd>VDiffReviewSummary<CR>", "Git: review summary" },
		-- Review a specific MR/PR: number, pasted URL, or a colleague's branch name
		{
			"<leader>grg",
			function()
				vim.ui.input({ prompt = "Review (number / URL / branch): " }, function(target)
					if target and target ~= "" then
						vim.cmd("VDiffReview " .. target)
					end
				end)
			end,
			"Git: review MR/PR by number, URL or branch",
		},
	},
	visual = {
		{ "<leader>gv", ":VDiffRange<CR>", "Git: line history" },
	},
}

M["blame.nvim"] = {
	normal = {
		{ "<leader>gb", "<cmd>BlameToggle virtual<CR>", "Git blame" },
		{ "<leader>gB", "<cmd>BlameToggle window<CR>", "Git blame (window)" },
	},
}

-- <leader>ug is snacks' Toggle Indent, which has always won it (the Neogit key was dead)
-- M["neogit"] = {
-- 	normal = { { "<leader>ug", "<cmd>Neogit<cr>", "Toogle Neogit UI" } },
-- }

-- Buffer-local, bound by gitsigns' on_attach through `keys.attach("gitsigns.nvim", buf)`
M["gitsigns.nvim"] = {
	on_attach = {
		normal = {
			{
				"]h",
				function()
					if vim.wo.diff then
						vim.cmd.normal({ "]c", bang = true })
					else
						require("gitsigns").nav_hunk("next")
					end
				end,
				"Next Hunk",
			},
			{
				"[h",
				function()
					if vim.wo.diff then
						vim.cmd.normal({ "[c", bang = true })
					else
						require("gitsigns").nav_hunk("prev")
					end
				end,
				"Prev Hunk",
			},
			{
				"]H",
				function()
					require("gitsigns").nav_hunk("last")
				end,
				"Last Hunk",
			},
			{
				"[H",
				function()
					require("gitsigns").nav_hunk("first")
				end,
				"First Hunk",
			},
			{
				"<leader>ghs",
				":Gitsigns stage_hunk<CR>",
				"Stage Hunk",
				{ mode = { "n", "x" } },
			},
			{
				"<leader>ghr",
				":Gitsigns reset_hunk<CR>",
				"Reset Hunk",
				{ mode = { "n", "x" } },
			},
			{
				"<leader>ghS",
				function()
					require("gitsigns").stage_buffer()
				end,
				"Stage Buffer",
			},
			{
				"<leader>ghu",
				function()
					require("gitsigns").undo_stage_hunk()
				end,
				"Undo Stage Hunk",
			},
			{
				"<leader>ghR",
				function()
					require("gitsigns").reset_buffer()
				end,
				"Reset Buffer",
			},
			{
				"<leader>ghp",
				function()
					require("gitsigns").preview_hunk_inline()
				end,
				"Preview Hunk Inline",
			},
			{
				"<leader>ghb",
				function()
					require("gitsigns").blame_line({ full = true })
				end,
				"Blame Line",
			},
			{
				"<leader>ghB",
				function()
					require("gitsigns").blame()
				end,
				"Blame Buffer",
			},
			{
				"<leader>ghd",
				function()
					require("gitsigns").diffthis()
				end,
				"Diff This",
			},
			{
				"<leader>ghD",
				function()
					require("gitsigns").diffthis("~")
				end,
				"Diff This ~",
			},
		},
		operator = {
			{
				"ih",
				":<C-U>Gitsigns select_hunk<CR>",
				"GitSigns Select Hunk",
				{ mode = { "o", "x" } },
			},
		},
	},
}

-- ── modules/ai.lua (spec keys) ──────────────────────────────────────────────────────

M["claude-code.nvim"] = {
	normal = { { "<C-,>", nil, "Toggle Claude Code" } },
}

M["avante.nvim"] = {
	normal = {
		{ "<leader>aa", "<cmd>AvanteAsk<CR>", "Ask Avante" },
		{ "<leader>ac", "<cmd>AvanteChat<CR>", "Chat with Avante" },
		{ "<leader>ae", "<cmd>AvanteEdit<CR>", "Edit Avante" },
		{ "<leader>af", "<cmd>AvanteFocus<CR>", "Focus Avante" },
		{ "<leader>ah", "<cmd>AvanteHistory<CR>", "Avante History" },
		{
			"<leader>am",
			"<cmd>AvanteModels<CR>",
			"Select Avante Model",
		},
		{
			"<leader>an",
			"<cmd>AvanteChatNew<CR>",
			"New Avante Chat",
		},
		{
			"<leader>ap",
			"<cmd>AvanteSwitchProvider<CR>",
			"Switch Avante Provider",
		},
		{ "<leader>ar", "<cmd>AvanteRefresh<CR>", "Refresh Avante" },
		{ "<leader>as", "<cmd>AvanteStop<CR>", "Stop Avante" },
		{ "<leader>at", "<cmd>AvanteToggle<CR>", "Toggle Avante" },
	},
}

-- ── modules/coding.lua (spec keys) ──────────────────────────────────────────────────

M["nvim-treesitter-context"] = {
	normal = {
		{
			"[x",
			function()
				require("treesitter-context").go_to_context(vim.v.count1)
			end,
			"Jump to context",
		},
		{
			"<leader>tc",
			"<cmd>TSContext toggle<cr>",
			"Toggle Treesitter context",
		},
	},
}

-- ── modules/dap.lua (spec keys) ─────────────────────────────────────────────────────

M["nvim-dap"] = {
	normal = {
		{
			"<leader>db",
			function()
				require("configs.dap").init()
				require("dap").toggle_breakpoint()
			end,
			"Toggle Breakpoint",
		},
		{
			"<leader>dB",
			function()
				require("configs.dap").init()
				require("dap").list_breakpoints()
				vim.cmd("copen")
			end,
			"List Breakpoints",
		},
		{
			"<leader>dc",
			function()
				require("configs.dap").init()
				require("dap").continue()
			end,
			"Run/Continue",
		},
		{
			"<leader>dC",
			function()
				require("configs.dap").init()
				require("dap").run_to_cursor()
			end,
			"Run to Cursor",
		},
		{
			"<leader>dg",
			function()
				require("configs.dap").init()
				require("dap").goto_()
			end,
			"Go to Line (No Execute)",
		},
		{
			"<leader>di",
			function()
				require("configs.dap").init()
				require("dap").step_into()
			end,
			"Step Into",
		},
		{
			"<leader>dj",
			function()
				require("configs.dap").init()
				require("dap").down()
			end,
			"Down",
		},
		{
			"<leader>dk",
			function()
				require("configs.dap").init()
				require("dap").up()
			end,
			"Up",
		},
		{
			"<leader>dl",
			function()
				require("configs.dap").init()
				require("dap").run_last()
			end,
			"Run Last",
		},
		{
			"<leader>do",
			function()
				require("configs.dap").init()
				require("dap").step_out()
			end,
			"Step Out",
		},
		{
			"<leader>dO",
			function()
				require("configs.dap").init()
				require("dap").step_over()
			end,
			"Step Over",
		},
		{
			"<leader>dP",
			function()
				require("configs.dap").init()
				require("dap").pause()
			end,
			"Pause",
		},
		{
			"<leader>dr",
			function()
				require("configs.dap").init()
				vim.cmd("DapViewJump repl")
			end,
			"Toggle REPL",
		},
		{
			"<leader>ds",
			function()
				require("configs.dap").init()
				require("dap").session()
			end,
			"Session",
		},
		{
			"<leader>dt",
			function()
				require("configs.dap").init()
				require("dap").terminate()
			end,
			"Terminate",
		},
		{
			"<leader>dh",
			function()
				require("configs.dap").init()
				require("dap-view").hover()
			end,
			"DAP Hover",
		},
		{
			"<leader>du",
			function()
				require("configs.dap").init()
				vim.cmd("DapViewToggle")
			end,
			"DAP View Toggle",
		},
		{
			"<leader>dw",
			function()
				require("configs.dap").init()
				vim.cmd("DapViewWatch")
			end,
			"DAP Watch Selection",
			{ mode = "x" },
		},
	},
}

-- ── modules/diff.lua (spec keys) ────────────────────────────────────────────────────

M["codediff.nvim"] = {
	normal = {
		{ "<leader>ua", "<cmd>CodeDiff<cr>", "Toggle CodeDiff" },
	},
}

-- ── modules/editor.lua (spec keys) ──────────────────────────────────────────────────

M["grug-far.nvim"] = {
	normal = {
		{
			"<leader>uG",
			function()
				local grug = require("grug-far")
				local ext = vim.bo.buftype == "" and vim.fn.expand("%:e")
				grug.open({
					transient = true,
					prefills = {
						filesFilter = ext and ext ~= "" and "*." .. ext or nil,
					},
				})
			end,
			"Search and Replace",
			{ mode = { "n", "x" } },
		},
	},
}

M["dial.nvim"] = {
	normal = {
		{
			"<C-i>",
			function()
				require("dial.map").manipulate("increment", "normal")
			end,
			"Increment",
		},
		{
			"<C-d>",
			function()
				require("dial.map").manipulate("decrement", "normal")
			end,
			"Decrement",
		},
		{
			"g<C-i>",
			function()
				require("dial.map").manipulate("increment", "gnormal")
			end,
			"Increment (g)",
		},
		{
			"g<C-d>",
			function()
				require("dial.map").manipulate("decrement", "gnormal")
			end,
			"Decrement (g)",
		},
		{
			"<C-i>",
			function()
				require("dial.map").manipulate("increment", "visual")
			end,
			"Increment",
			{ mode = "v" },
		},
		{
			"<C-d>",
			function()
				require("dial.map").manipulate("decrement", "visual")
			end,
			"Decrement",
			{ mode = "v" },
		},
		{
			"g<C-i>",
			function()
				require("dial.map").manipulate("increment", "gvisual")
			end,
			"Increment (g)",
			{ mode = "v" },
		},
		{
			"g<C-d>",
			function()
				require("dial.map").manipulate("decrement", "gvisual")
			end,
			"Decrement (g)",
			{ mode = "v" },
		},
	},
}

-- ── modules/lsp.lua (spec keys) ─────────────────────────────────────────────────────

M["wtf.nvim"] = {
	normal = {
		{
			"<leader>Wd",
			function()
				require("wtf").diagnose()
			end,
			"Debug diagnostic with AI",
			{ mode = { "n", "x" } },
		},
		{
			"<leader>Wf",
			function()
				require("wtf").fix()
			end,
			"Fix diagnostic with AI",
			{ mode = { "n", "x" } },
		},
		{
			"<leader>Ws",
			function()
				require("wtf").search()
			end,
			"Search diagnostic with Google",
			{ mode = { "n" } },
		},
		{
			"<leader>Wp",
			function()
				require("wtf").pick_provider()
			end,
			"Pick provider",
			{ mode = { "n" } },
		},
		{
			"<leader>Wh",
			function()
				require("wtf").history()
			end,
			"Populate the quickfix list with previous chat history",
			{ mode = { "n" } },
		},
		{
			"<leader>Wg",
			function()
				require("wtf").grep_history()
			end,
			"Grep previous chat history with Telescope",
			{ mode = { "n" } },
		},
		{
			"<leader>Wy",
			function()
				require("wtf").yank()
			end,
			"Yank diagnostic to clipboard",
			{ mode = { "n", "x" } },
		},
	},
}

-- ── modules/tools.lua (spec keys) ───────────────────────────────────────────────────

M["fff"] = {
	normal = {
		{
			"ff",
			function()
				require("fff").find_files()
			end,
			"FFFind files",
		},
		{
			"fg",
			function()
				require("fff").live_grep()
			end,
			"LiFFFe grep",
		},
		{
			"fz",
			function()
				require("fff").live_grep({
					grep = { modes = { "fuzzy", "plain" } },
				})
			end,
			"Live fffuzy grep",
		},
		{
			"fw",
			function()
				require("fff").live_grep_under_cursor()
			end,
			"Search current word / selection",
			{ mode = { "n", "x" } },
		},
	},
}

M["codesnap.nvim"] = {
	normal = {
		{
			"<leader>cs",
			"<cmd>CodeSnap<cr>",
			"Copy code snapshot",
			{ mode = "x" },
		},
		{
			"<leader>cS",
			"<cmd>CodeSnapSave<cr>",
			"Save code snapshot",
			{ mode = "x" },
		},
	},
}

M["oklch-color-picker.nvim"] = {
	normal = {
		{
			"<leader>vc",
			function()
				require("oklch-color-picker").pick_under_cursor()
			end,
			"Color pick under cursor",
		},
	},
}

M["obsidian.nvim"] = {
	normal = {
		{
			"<leader>no",
			"<cmd>Obsidian open<cr>",
			"Obsidian Open",
		},
		{
			"<leader>nf",
			"<cmd>Obsidian quick_switch<cr>",
			"Obsidian Find Files",
		},
		{
			"<leader>nn",
			"<cmd>Obsidian new<CR>",
			"Obsidian New Note",
		},
		{
			"<leader>nw",
			"<cmd>Obsidian workspace<CR>",
			"Obsidian Workspace",
		},
	},
}

-- ── modules/ui.lua (spec keys) ──────────────────────────────────────────────────────

M["neo-tree.nvim"] = {
	normal = {
		{
			"<leader>fE",
			function()
				local path = vim.fn.expand("%:p")
				require("neo-tree.command").execute({
					action = "focus",
					source = "filesystem",
					position = "left",
					reveal_file = vim.uv.fs_stat(path) and path or vim.fn.getcwd(),
					reveal_force_cwd = true,
				})
			end,
			"Open neo-tree at current file or working directory",
		},
	},
}

-- ── modules/windows.lua (spec keys) ─────────────────────────────────────────────────

M["nvim-window"] = {
	normal = {
		{
			"<leader>WJ",
			function()
				require("nvim-window").pick()
			end,
			"nvim-window: Jump to window",
		},
	},
}

-- ── modules/00_index.lua: mini.nvim (each module binds in its own config) ─────

M["mini.files"] = {
	normal = {
		{
			"-",
			function()
				require("mini.files").open(nil, true)
			end,
			"Open Mini Files",
		},
		{
			"<leader>-",
			function()
				require("mini.files").open(vim.api.nvim_buf_get_name(0), true)
			end,
			"Open Mini Files (current file)",
		},
	},
	-- In each explorer buffer (User MiniFilesBufferCreate)
	on_attach = {
		normal = {
			{
				"<S-CR>",
				function()
					-- Shift+Enter opens a file in a split to the right; directories open as usual
					local MiniFiles = require("mini.files")
					local entry = MiniFiles.get_fs_entry()
					if not entry or entry.fs_type ~= "file" then
						return MiniFiles.go_in()
					end
					local target = MiniFiles.get_explorer_state().target_window
					local new_win = vim.api.nvim_win_call(target, function()
						vim.cmd("belowright vsplit")
						return vim.api.nvim_get_current_win()
					end)
					MiniFiles.set_target_window(new_win)
					MiniFiles.go_in({ close_on_file = true })
				end,
				"Open in right split",
			},
		},
	},
}

M["mini.diff"] = {
	normal = {
		{
			"<leader>uo",
			function()
				require("mini.diff").toggle_overlay(0)
			end,
			"Toggle diff",
		},
	},
}

M["mini.bracketed"] = {
	normal = {
		{
			"[n",
			function()
				require("mini.bracketed").conflict("backward")
			end,
			"Previous conflict",
		},
		{
			"]n",
			function()
				require("mini.bracketed").conflict("forward")
			end,
			"Next conflict",
		},
	},
}

-- Swap adjacent arguments. Relies on the `a` argument textobject from mini.ai; overrides
-- `:h (` and `:h )`. `gx`-`ia`-`gx`-`ila` <=> exchange current and last argument.
M["mini.operators"] = {
	normal = {
		{ "(", "gxiagxila", "Swap arg left", { remap = true } },
		{ ")", "gxiagxina", "Swap arg right", { remap = true } },
	},
}

local function minimap(call)
	return "<Cmd>lua MiniMap." .. call .. "<CR>"
end
-- Keep built-in navigation characters, but force a map refresh and center the cursor
-- (open enough folds) when jumping to a match
local function search_centered(key)
	return key .. "zzzv" .. minimap("refresh({}, { lines = false, scrollbar = false })")
end
M["mini.map"] = {
	normal = {
		{ "n", search_centered("n"), "Search n (centered)" },
		{ "N", search_centered("N"), "Search N (centered)" },
		{ "<leader>uMf", minimap("toggle_focus()"), "Map Focus (toggle)" },
		{ "<leader>uMr", minimap("refresh()"), "Map Refresh" },
		{ "<leader>uMs", minimap("toggle_side()"), "Map Side (toggle)" },
		{ "<leader>uMt", minimap("toggle()"), "Map Toggle" },
	},
}

-- Visits: `:h MiniVisits-overview`. Sorted selects: global (all) or cwd; recency 1 = recent,
-- 0 = frequent.
local function visits_select(global, recency_weight)
	return function()
		local MiniVisits = require("mini.visits")
		local cwd = global and "" or vim.fn.getcwd()
		local sort = MiniVisits.gen_sort.default({ recency_weight = recency_weight })
		MiniVisits.select_path(cwd, { sort = sort })
	end
end
M["mini.visits"] = {
	normal = {
		{
			"<leader>va",
			"<Cmd>lua MiniVisits.add_label()<CR>",
			"MiniVisits: Add label",
		},
		{
			"<leader>vA",
			"<Cmd>lua MiniVisits.remove_label()<CR>",
			"MiniVisits: Remove label",
		},
		{
			"<leader>vl",
			'<Cmd>lua MiniVisits.select_label("", "")<CR>',
			"MiniVisits: Select label (all)",
		},
		{
			"<leader>vL",
			"<Cmd>lua MiniVisits.select_label()<CR>",
			"MiniVisits: Select label (cwd)",
		},
		{ "<leader>vr", visits_select(true, 1), "Select recent (all)" },
		{ "<leader>vR", visits_select(false, 1), "Select recent (cwd)" },
		{ "<leader>vf", visits_select(true, 0), "Select frequent (all)" },
		{ "<leader>vF", visits_select(false, 0), "Select frequent (cwd)" },
	},
}

-- which-key's own keys; its group labels stay in its spec (modules/00_index.lua)
local function copy(expand, what)
	return function()
		local value = vim.fn.expand(expand)
		vim.fn.setreg("+", value)
		vim.notify("Copied " .. what .. ": " .. value)
	end
end
M["which-key.nvim"] = {
	normal = {
		{
			"<leader>sK",
			function()
				require("which-key").show({ global = false })
			end,
			"Buffer keymaps (which-key)",
		},
		{
			"<c-w><space>",
			function()
				require("which-key").show({ keys = "<c-w>", loop = true })
			end,
			"Window hydra mode (which-key)",
		},
		{ "<leader>fCf", copy("%:p", "full file path"), "Copy full file path" },
		{ "<leader>fCn", copy("%:t", "file name"), "Copy file name" },
		{
			"<leader>fCr",
			copy("%:.", "relative file path"),
			"Copy relative file path",
		},
	},
}

-- ── modules/coding.lua (config-time keys) ──────────────────────────────────

-- Bound from nvim-treesitter's config, once the textobjects module is set up
local function ts_select(obj)
	return function()
		require("nvim-treesitter-textobjects.select").select_textobject(obj, "textobjects")
	end
end
local function ts_move(fn, obj)
	return function()
		require("nvim-treesitter-textobjects.move")[fn](obj, "textobjects")
	end
end
local nxo = { mode = { "n", "x", "o" } }
M["nvim-treesitter-textobjects"] = {
	-- Text objects: use with d, c, y, v  (e.g. daf, cif, vac)
	operator = {
		{
			"af",
			ts_select("@function.outer"),
			"Around function",
			{ mode = { "x", "o" } },
		},
		{
			"if",
			ts_select("@function.inner"),
			"Inside function",
			{ mode = { "x", "o" } },
		},
		{
			"ac",
			ts_select("@class.outer"),
			"Around class",
			{ mode = { "x", "o" } },
		},
		{
			"ic",
			ts_select("@class.inner"),
			"Inside class",
			{ mode = { "x", "o" } },
		},
		{
			"aa",
			ts_select("@parameter.outer"),
			"Around parameter",
			{ mode = { "x", "o" } },
		},
		{
			"ia",
			ts_select("@parameter.inner"),
			"Inside parameter",
			{ mode = { "x", "o" } },
		},
	},
	normal = {
		-- Motions
		{
			"]f",
			ts_move("goto_next_start", "@function.outer"),
			"Next function",
			nxo,
		},
		{
			"[f",
			ts_move("goto_previous_start", "@function.outer"),
			"Previous function",
			nxo,
		},
		{ "]c", ts_move("goto_next_start", "@class.outer"), "Next class", nxo },
		{
			"[c",
			ts_move("goto_previous_start", "@class.outer"),
			"Previous class",
			nxo,
		},
		{
			"]a",
			ts_move("goto_next_start", "@parameter.inner"),
			"Next parameter",
			nxo,
		},
		{
			"[a",
			ts_move("goto_previous_start", "@parameter.inner"),
			"Previous parameter",
			nxo,
		},
		-- Swap arguments
		{
			"<leader>ai",
			function()
				require("nvim-treesitter-textobjects.swap").swap_next("@parameter.inner")
			end,
			"Swap with next parameter",
		},
		{
			"<leader>ap",
			function()
				require("nvim-treesitter-textobjects.swap").swap_previous("@parameter.inner")
			end,
			"Swap with previous parameter",
		},
		{
			"[T",
			function()
				require("treesitter-context").go_to_context(vim.v.count1)
			end,
			"Jump to upper context",
		},
	},
}

M["nvim-ufo"] = {
	normal = {
		{
			"zR",
			function()
				require("ufo").openAllFolds()
			end,
			"Open all folds",
		},
		{
			"zM",
			function()
				require("ufo").closeAllFolds()
			end,
			"Close all folds",
		},
	},
}

M["substitute.nvim"] = {
	normal = {
		{
			"s",
			function()
				require("substitute").operator()
			end,
			"Substitute (operator)",
		},
		{
			"ss",
			function()
				require("substitute").line()
			end,
			"Substitute line",
		},
		{
			"S",
			function()
				require("substitute").eol()
			end,
			"Substitute to end of line",
		},
	},
	visual = {
		{
			"s",
			function()
				require("substitute").visual()
			end,
			"Substitute selection",
		},
	},
}

-- ── modules/editor.lua (config-time keys) ──────────────────────────────────

M["edit-code-block.nvim"] = {
	normal = {
		{
			"<leader>me",
			"<cmd>EditCodeBlockSelection<cr>",
			"Edit Code Block",
			{ mode = { "n", "v" } },
		},
	},
}

-- Bound in pomodoro's config, so only after `:Pomodoro` has loaded it. <leader>pp is also
-- global "Pep" (configs/keymaps/global.lua) until then.
M["pomodoro.nvim"] = {
	normal = {
		{ "<leader>ps", "<Plug>(PomodoroStart)", "Pomodoro: start" },
		{ "<leader>pp", "<Plug>(PomodoroPause)", "Pomodoro: pause" },
		{ "<leader>pr", "<Plug>(PomodoroResume)", "Pomodoro: resume" },
		{ "<leader>px", "<Plug>(PomodoroStop)", "Pomodoro: stop" },
		{ "<leader>pw", "<Plug>(PomodoroStatus)", "Pomodoro: window" },
		{ "<leader>pS", "<Plug>(PomodoroStats)", "Pomodoro: stats" },
	},
}

-- ── modules/lsp.lua ────────────────────────────────────────────────────────

-- Buffer-local, from rust-analyzer's on_attach. <leader>ca is the general Code Actions key;
-- in rust buffers it is RustLsp's richer version.
M["rustaceanvim"] = {
	on_attach = {
		normal = {
			{
				"<leader>ca",
				function()
					vim.cmd.RustLsp("codeAction")
				end,
				"Rust code actions",
			},
			{
				"K",
				function()
					vim.cmd.RustLsp({ "hover", "actions" })
				end,
				"Rust hover actions",
			},
		},
	},
}

-- ── modules/misc.lua ───────────────────────────────────────────────────────

M["vimwiki"] = {
	normal = {
		{ "<leader>zo", "<Cmd>VimwikiIndex<CR>", "Wiki index" },
	},
}

-- ── modules/tools.lua ──────────────────────────────────────────────────────

-- vim-startuptime: <leader>bs is buffer.lua's "New scratch buffer", which is bound later and
-- has always won it. Give it a free key and add keys.set("vim-startuptime") to its init to use it.
-- M["vim-startuptime"] = {
-- 	normal = { { "<leader>bs", "<cmd>StartupTime<CR>", "Startup Benchmark" } },
-- }

-- ── modules/ui.lua ─────────────────────────────────────────────────────────

M["visual-whitespace.nvim"] = {
	normal = {
		{
			"<leader>tW",
			function()
				require("visual-whitespace").toggle()
			end,
			"Toggle visual whitespace",
			{ mode = { "n", "v" } },
		},
	},
}

-- ── modules/windows.lua (config/after-time keys) ───────────────────────────

M["edgy.nvim"] = {
	normal = {
		{
			"<leader>ue",
			function()
				require("edgy").toggle()
			end,
			"Edgy Toggle",
		},
		{
			"<leader>uE",
			function()
				require("edgy").select()
			end,
			"Edgy Select Window",
		},
	},
}

local function edgy_mode(key, desc)
	return {
		"<leader>w" .. key,
		function()
			require("edgy-group").open_groups_by_key(key)
		end,
		"Mode: " .. desc,
	}
end
M["edgy-group.nvim"] = {
	normal = {
		edgy_mode("a", "AI"), -- Claude left
		edgy_mode("c", "Copilot"), -- Copilot left
		edgy_mode("d", "Data lab"), -- DBUI right + results bottom
		edgy_mode("o", "Code nav"), -- symbols right + references bottom
		edgy_mode("x", "Triage"), -- diagnostics bottom
		edgy_mode("s", "Search"), -- grug-far right + quickfix bottom
		edgy_mode("t", "Terminal"),
		{ "<a-]>", "<cmd>EdgyGroupNext left<cr>", "Next left group" },
		{ "<A-[>", "<cmd>EdgyGroupPrev left<cr>", "Prev right group" },
		{ "<A-}>", "<cmd>EdgyGroupNext bottom<cr>", "Next bottom group" },
		{ "<A-{>", "<cmd>EdgyGroupPrev bottom<cr>", "Prev bottom group" },
		{ "<leader>wg", "<cmd>EdgyGroupSelect<cr>", "Pick group" },
		{
			"<leader>wz",
			function()
				require("edgy").close()
			end,
			"Close all edgebars",
		},
	},
}

local function detour_move(fn)
	return function()
		require("detour.movements")[fn]()
	end
end
local nt = { mode = { "n", "t" } }

M["detour.nvim"] = {
	normal = {
		{ "<enter>,", ":Detour<cr>", "Detour", { silent = false } },
		{
			"<enter>.",
			":DetourCurrentWindow<cr>",
			"Detour current window",
			{ silent = false },
		},
		{
			"<A-><enter>",
			function()
				vim.cmd("vsplit")
				require("detour").DetourCurrentWindow()
			end,
			"Detour Special",
		},
		{ "<C-j>", detour_move("DetourWinCmdJ"), "Window down (detour)", nt },
		{ "<C-w>j", detour_move("DetourWinCmdJ"), "Window down (detour)", nt },
		{ "<C-w><C-j>", detour_move("DetourWinCmdJ"), "Window down (detour)", nt },
		{ "<C-h>", detour_move("DetourWinCmdH"), "Window left (detour)", nt },
		{ "<C-w>h", detour_move("DetourWinCmdH"), "Window left (detour)", nt },
		{ "<C-w><C-h>", detour_move("DetourWinCmdH"), "Window left (detour)", nt },
		{ "<C-k>", detour_move("DetourWinCmdK"), "Window up (detour)", nt },
		{ "<C-w>k", detour_move("DetourWinCmdK"), "Window up (detour)", nt },
		{ "<C-w><C-k>", detour_move("DetourWinCmdK"), "Window up (detour)", nt },
		{ "<C-l>", detour_move("DetourWinCmdL"), "Window right (detour)", nt },
		{ "<C-w>l", detour_move("DetourWinCmdL"), "Window right (detour)", nt },
		{ "<C-w><C-l>", detour_move("DetourWinCmdL"), "Window right (detour)", nt },
		{ "<C-w>w", detour_move("DetourWinCmdW"), "Next window (detour)", nt },
		{ "<C-w><C-w>", detour_move("DetourWinCmdW"), "Next window (detour)", nt },
	},
}

return M
