-- ═══════════════════════════════════════════════════════════
-- GLOBAL KEYMAPS
-- ═══════════════════════════════════════════════════════════
-- Tuple shape: { lhs, rhs, desc, opts }
-- Each tuple lives in the section for its mode (normal, visual, insert, terminal).
-- A tuple bound to several modes goes in the section of its first mode and lists
-- the rest in opts.mode, e.g. { "n", "x" } -> global.normal with opts.mode = { "n", "x" }.
-- Operator-pending (o) maps live in normal with opts.mode = "o".
local global = {}

local session = require("configs.session")
-- ── Helpers used by rhs values ─────────────────────────────
local function toggle_conceal()
	vim.wo.conceallevel = vim.wo.conceallevel == 0 and 2 or 0
end

global.normal = {
	-- ── Smart line movement (the VSCode experience) ─────────
	-- j/k move by visual lines when no count, real lines with count
	{
		"j",
		"v:count == 0 ? 'gj' : 'j'",
		"Down",
		{ expr = true, silent = true, mode = { "n", "x" } },
	},
	{
		"<Down>",
		"v:count == 0 ? 'gj' : 'j'",
		"Down",
		{ expr = true, silent = true, mode = { "n", "x" } },
	},
	{
		"k",
		"v:count == 0 ? 'gk' : 'k'",
		"Up",
		{ expr = true, silent = true, mode = { "n", "x" } },
	},
	{
		"<Up>",
		"v:count == 0 ? 'gk' : 'k'",
		"Up",
		{ expr = true, silent = true, mode = { "n", "x" } },
	},
	-- Move lines up/down (Alt+j/k like VSCode)
	{
		"<A-j>",
		"<cmd>execute 'move .+' . v:count1<cr>==",
		"Move Down",
		{},
	},
	{
		"<A-k>",
		"<cmd>execute 'move .-' . (v:count1 + 1)<cr>==",
		"Move Up",
		{},
	},
	{ "<A-Down>", ":m .+1<CR>", "Move Down", { silent = true } },
	{ "<A-Up>", ":m .-2<CR>", "Move Up", { silent = true } },

	-- ── Search & navigation ────────────────────────────────
	-- Better line start/end (more comfortable than $ and ^)
	{ "gl", "$", "Go to end of line", {} },
	{ "gh", "^", "Go to start of line", {} },
	{ "<A-h>", "^", "Go to start of line", { silent = true } },
	{ "<A-l>", "$", "Go to end of line", { silent = true } },
	-- Select all content
	{ "==", "gg<S-v>G", "Select all", {} },
	{ "<A-a>", "ggVG", "Select all", { silent = true } },
	-- Smart search navigation (n always goes forward, N always backward)
	{
		"n",
		"'Nn'[v:searchforward].'zv'",
		"Next Search Result",
		{ expr = true, mode = "n" },
	},
	{
		"n",
		"'Nn'[v:searchforward]",
		"Next Search Result",
		{ expr = true, mode = "o" },
	},
	{
		"N",
		"'nN'[v:searchforward].'zv'",
		"Prev Search Result",
		{ expr = true, mode = "n" },
	},
	{
		"N",
		"'nN'[v:searchforward]",
		"Prev Search Result",
		{ expr = true, mode = "o" },
	},
	-- Clear search highlighting
	{
		"<leader>ur",
		"<Cmd>nohlsearch<Bar>diffupdate<Bar>normal! <C-L><CR>",
		"Redraw / Clear hlsearch / Diff Update",
		{},
	},

	-- ── File operations ────────────────────────────────────
	{ "<leader>fn", "<cmd>enew<cr>", "New File", {} },
	{ "<leader>qq", "<cmd>qa<cr>", "Quit All", {} },

	-- ── Copy / clipboard ───────────────────────────────────
	{
		"<C-c>",
		":%y+<CR>",
		"Copy whole file to clipboard",
		{ silent = true },
	},

	-- ── Development tools ──────────────────────────────────
	-- Commenting (add comment above/below current line)
	{
		"gco",
		"o<esc>Vcx<esc><cmd>normal gcc<cr>fxa<bs>",
		"Add Comment Below",
		{},
	},
	{
		"gcO",
		"O<esc>Vcx<esc><cmd>normal gcc<cr>fxa<bs>",
		"Add Comment Above",
		{},
	},
	-- Quickfix and location lists
	{
		"<leader>xl",
		function()
			local success, err =
				pcall(vim.fn.getloclist(0, { winid = 0 }).winid ~= 0 and vim.cmd.lclose or vim.cmd.lopen)
			if not success and err then
				vim.notify(err, vim.log.levels.ERROR)
			end
		end,
		"Location List",
		{},
	},
	{
		"<leader>xq",
		function()
			local success, err = pcall(vim.fn.getqflist({ winid = 0 }).winid ~= 0 and vim.cmd.cclose or vim.cmd.copen)
			if not success and err then
				vim.notify(err, vim.log.levels.ERROR)
			end
		end,
		"Quickfix List",
		{},
	},
	{
		"[q",
		vim.cmd.cprev,
		"Previous Quickfix",
		{},
	},
	{
		"]q",
		vim.cmd.cnext,
		"Next Quickfix",
		{},
	},
	-- Inspection tools (useful for debugging highlights and treesitter)
	{
		"<leader>ui",
		vim.show_pos,
		"Inspect Pos",
		{},
	},
	{
		"<leader>uI",
		"<cmd>InspectTree<cr>",
		"Inspect Tree",
		{},
	},
	-- Keyword program (K for help on word under cursor)
	{
		"<leader>lK",
		"<cmd>norm! K<cr>",
		"Keywordprg",
		{},
	},

	-- ── Folding navigation ─────────────────────────────────
	-- Close all folds except current one (great for focus)
	{
		"zv",
		"zMzvzz",
		"Close all folds except the current one",
		{},
	},
	-- Smart fold navigation (closes current, opens next/previous)
	{
		"zj",
		"zcjzOzz",
		"Close current fold when open. Always open next fold.",
		{},
	},
	{
		"zk",
		"zckzOzz",
		"Close current fold when open. Always open previous fold.",
		{},
	},

	-- ── Utilities ──────────────────────────────────────────
	{
		"<leader>tw",
		"<cmd>set wrap!<CR>",
		"Toggle Wrap",
		{ silent = true },
	},
	-- Fix spelling (picks first suggestion)
	{ "z0", "1z=", "Fix word under cursor", {} },
	{ "<leader>bD", "<cmd>g/^$/d<CR>", "Delete Blank Lines", {} },
	-- Multicursor keymaps live in configs/multicursor.lua (<leader>m…)
	-------------------------
	-- VS Code style: Shift+arrows start a charwise selection
	{ "<S-Left>", "v<Left>", "Select left", { silent = true } },
	{ "<S-Right>", "v<Right>", "Select right", { silent = true } },
	{ "<S-Up>", "v<Up>", "Select up", { silent = true } },
	{ "<S-Down>", "v<Down>", "Select down", { silent = true } },

	-- Join keys for select and LSP operations
	{ "H", "vh", "Select h", { silent = true } },
	{ "J", "vj", "Select j", { silent = true } },
	{ "K", "vk", "Select k", { silent = true } },
	{ "L", "vl", "Select l", { silent = true } },

	-- Move line/selection up/down
	{
		"<M-S-Up>",
		"<M-K>",
		"Move line/selection up",
		{ remap = true, mode = { "n", "x" } },
	},
	{
		"<M-S-Down>",
		"<M-J>",
		"Move line/selection down",
		{ remap = true, mode = { "n", "x" } },
	},

	-- Leader key mappings
	{ "<Leader>fs", "<cmd>w!<CR>", "Force write file", { silent = true } },
	{ "<Leader>qw", "<cmd>q<CR>", "Quit window", { silent = true } },
	{ "<Leader>te", "<cmd>tabnew<CR>", "New tab", { silent = true } },
	{
		"<Leader>fe",
		"<Cmd>Ex %:p:h<CR>",
		"Open netrw in file directory",
		{},
	},
	{
		"<Leader>cd",
		function()
			vim.fn.chdir(vim.fn.expand("%:p:h"))
		end,
		"Change cwd to file directory",
		{},
	},
	{ "<Leader>cu", "<Cmd>Pep update<CR>", "Update Pep", {} },

	-- MiniHarp
	{
		"<Leader>mt",
		function()
			require("miniharp").toggle_file()
		end,
		"Toggle MiniHarp file",
		{},
	},
	{
		"<Leader>ml",
		function()
			require("miniharp").show_list()
		end,
		"Show MiniHarp list",
		{},
	},
	{
		"<C-n>",
		function()
			require("miniharp").next()
		end,
		"Next MiniHarp file",
		{ silent = true },
	},
	{
		"<C-p>",
		function()
			require("miniharp").prev()
		end,
		"Previous MiniHarp file",
		{ silent = true },
	},
	{ "<C-s>", "<cmd>update<cr>", "Save", { silent = true } },

	-- Git
	-- <leader>gs / <leader>gp are snacks' Git Status / GitHub PRs (plugins.lua), which have
	-- always won them: these never ran.
	-- { "<Leader>gs", "<Cmd>Git<CR>", "Git status", {} },
	-- { "<Leader>gp", "<Cmd>Git push<CR>", "Git push", {} },
	{ "<Leader>pp", "<Cmd>Pep<CR>", "Pep", { silent = true } },
	{ "U", "<C-r>", "Redo", { silent = true } },
	{ "<A-a>", "ggVG", "Select all", { silent = true } },
	{
		"<leader>yd",
		'"_d',
		"Delete without yanking",
		{ silent = true, mode = { "n", "x" } },
	},
	{
		"<Leader>ss",
		"<Cmd>Session save<CR>",
		"Save session",
		{ silent = true },
	},
	-- Pep / vim.pack report
	{ "<leader>pP", ":PackReport<CR>", "Print Plugin vim.pack", {} },
	{ "<leader>ps", ":PackReportSplit<CR>", "Print Plugin vim.pack split", {} },
	{
		"<leader>pt",
		function()
			local t = require("core.pack").get_startup_time()
			if t then
				vim.notify(("Startup time: %.1fms"):format(t), vim.log.levels.INFO, { title = "Pep.nvim" })
			else
				vim.notify("Startup time not recorded", vim.log.levels.INFO, { title = "Pep.nvim" })
			end
		end,
		"Show startup time",
		{},
	},

	-- Windows
	-- Close Window: <leader>wq

	-- Toggles
	{ [[\o]], toggle_conceal, "Toggle conceal", { silent = true } },

	{
		"<leader>lr",
		function()
			local file = vim.fn.expand("%:p")
			local lines = {}
			local orig_print = print
			_G.print = function(...)
				local parts = {}
				for i = 1, select("#", ...) do
					parts[i] = tostring((select(i, ...)))
				end
				vim.list_extend(lines, vim.split(table.concat(parts, "\t"), "\n"))
			end

			local ok, res = pcall(dofile, file)
			if ok and type(res) == "table" and type(res.pwait) == "function" then
				ok, res = res:pwait(10000) -- a vim.async task: wait for it, at most 10s
			end
			_G.print = orig_print

			if not ok then
				vim.list_extend(lines, vim.split("Error: " .. tostring(res), "\n"))
			elseif res ~= nil then
				vim.list_extend(lines, vim.split("=> " .. vim.inspect(res), "\n"))
			end

			local buf = vim.api.nvim_create_buf(false, true) -- scratch: nofile, no swap file
			vim.api.nvim_buf_set_lines(buf, 0, -1, false, lines)
			vim.api.nvim_open_win(buf, true, { split = "right", win = -1 }) -- far right, full height
		end,
		"Run Lua file - scratch output",
		{},
	},

	{
		"<leader>qn",
		function()
			session.ask_name(session.cwd())
		end,
		"Name session",
		{},
	},

	{
		"<leader>qr",
		function()
			session.restore(session.cwd())
		end,
		"Restore session",
		{},
	},

	{
		"<leader>qd",
		function()
			session.remove(session.cwd())
		end,
		"Delete session",
		{},
	},

	{
		"<leader>qs",
		function()
			session.save()
		end,
		"Save session",
		{},
	},
}

global.visual = {
	-- Move selected block up/down (Alt+j/k like VSCode)
	{
		"<A-j>",
		":<C-u>execute \"'<,'>move '>+\" . v:count1<cr>gv=gv",
		"Move Down",
		{},
	},
	{
		"<A-k>",
		":<C-u>execute \"'<,'>move '<-\" . (v:count1 + 1)<cr>gv=gv",
		"Move Up",
		{},
	},
	{ "<A-Down>", ":m '>+1<CR>gv=gv", "Move Down", { silent = true } },
	{ "<A-Up>", ":m '<-2<CR>gv=gv", "Move Up", { silent = true } },
	-- Alternative block movement (for terminals that don't support Alt)
	{ "J", ":move '>+1<CR>gv=gv", "Move Block Down", {} },
	{ "K", ":move '<-2<CR>gv=gv", "Move Block Up", {} },

	-- Search navigation without the zv, so the selection is kept
	{
		"n",
		"'Nn'[v:searchforward]",
		"Next Search Result",
		{ expr = true },
	},
	{
		"N",
		"'nN'[v:searchforward]",
		"Prev Search Result",
		{ expr = true },
	},

	-- Better indenting (stay in visual mode)
	{ "<", "<gv", "Outdent and reselect", {} },
	{ ">", ">gv", "Indent and reselect", {} },
	-- Better paste (doesn't replace clipboard with deleted text)
	{ "p", '"_dP', "Paste without yanking", { silent = true } },
	--------------------------------
	-- VS Code style: Shift+arrows extend the selection
	{ "<S-Left>", "<Left>", "Select left", { silent = true } },
	{ "<S-Right>", "<Right>", "Select right", { silent = true } },
	{ "<S-Up>", "<Up>", "Select up", { silent = true } },
	{ "<S-Down>", "<Down>", "Select down", { silent = true } },

	-- Join keys for select and LSP operations
	{ "H", "h", "Select h", { silent = true } },
	{ "J", "j", "Select j", { silent = true } },
	{ "K", "k", "Select k", { silent = true } },
	{ "L", "l", "Select l", { silent = true } },

	-- Move line/selection up/down
	{
		"<M-S-Up>",
		"<M-K>",
		"Move line/selection up",
		{ remap = true, mode = { "n", "x" } },
	},
	{
		"<M-S-Down>",
		"<M-J>",
		"Move line/selection down",
		{ remap = true, mode = { "n", "x" } },
	},

	{ "<leader>yp", '"_dP', "Paste without yanking", {} },
	{ "y", [["+y]], "Yank to system clipboard", {} },
}

global.insert = {
	{ "jj", "<esc>`^", "Exit to Normal (keep cursor)" },
	-- Clear search highlighting on Escape
	{
		"<esc>",
		"<cmd>noh<cr><esc>",
		"Escape and Clear hlsearch",
		{ mode = { "i", "n" } },
	},
	-- Move lines up/down (Alt+j/k like VSCode)
	{
		"<A-j>",
		"<esc><cmd>m .+1<cr>==gi",
		"Move Down",
		{},
	},
	{
		"<A-k>",
		"<esc><cmd>m .-2<cr>==gi",
		"Move Up",
		{},
	},
	{
		"<A-Down>",
		"<Esc>:m .+1<CR>==gi",
		"Move Down",
		{ silent = true },
	},
	{
		"<A-Up>",
		"<Esc>:m .-2<CR>==gi",
		"Move Up",
		{ silent = true },
	},

	-- Smart undo break-points (create undo points at logical stops)
	{
		",",
		",<c-g>u",
		"Undo break-point on comma",
		{},
	},
	{
		".",
		".<c-g>u",
		"Undo break-point on period",
		{},
	},
	{
		";",
		";<c-g>u",
		"Undo break-point on semicolon",
		{},
	},

	-- Auto-close pairs (simple, no plugin needed)
	{
		"`",
		"``<left>",
		"Auto-close backtick",
		{},
	},
	{
		'"',
		'""<left>',
		"Auto-close double quote",
		{},
	},
	{
		"(",
		"()<left>",
		"Auto-close parenthesis",
		{},
	},
	{
		"[",
		"[]<left>",
		"Auto-close bracket",
		{},
	},
	{
		"{",
		"{}<left>",
		"Auto-close brace",
		{},
	},
	{
		"<",
		"<><left>",
		"Auto-close angle bracket",
		{},
	},
	{
		"'",
		"''<left>",
		"Auto-close single quote",
		{},
	},

	-- Save file (works in all modes)
	{
		"<C-s>",
		"<cmd>w<cr><esc>",
		"Save File",
		{ mode = { "i", "x", "n", "s" } },
	},

	-- VS Code style: Shift+arrows start a selection from insert
	{ "<S-Left>", "<C-o>v<Left>", "Select left", { silent = true } },
	{ "<S-Right>", "<C-o>v<Right>", "Select right", { silent = true } },
	{ "<S-Up>", "<C-o>v<Up>", "Select up", { silent = true } },
	{ "<S-Down>", "<C-o>v<Down>", "Select down", { silent = true } },
}

global.terminal = {
	-- Terminal mode navigation
	{ "<C-h>", "<cmd>wincmd h<cr>", "Go to Left Window", {} },
	{ "<C-j>", "<cmd>wincmd j<cr>", "Go to Lower Window", {} },
	{ "<C-k>", "<cmd>wincmd k<cr>", "Go to Upper Window", {} },
	{ "<C-l>", "<cmd>wincmd l<cr>", "Go to Right Window", {} },
	{ "<C-/>", "<cmd>close<cr>", "Hide Terminal", {} },
	{ "<c-_>", "<cmd>close<cr>", "which_key_ignore", {} },

	----------------
	{ "<Esc>", [[<C-\><C-N>]], "Exit terminal mode", {} },
}

-- ── Snacks profiler, only when profiling was requested ────
if vim.env.PROF or vim.env.NVIM_PROFILE == "1" then
	vim.list_extend(global.normal, {
		{
			"<Leader>PP",
			function()
				require("snacks").profiler.toggle()
			end,
			"Toggle profiler",
			{},
		},
		{
			"<Leader>Ps",
			function()
				require("snacks").profiler.scratch()
			end,
			"Profiler options",
			{},
		},
		{
			"<Leader>Pf",
			function()
				require("snacks").profiler.pick()
			end,
			"Profiler results",
			{},
		},
		{
			"<Leader>Ph",
			function()
				require("snacks").profiler.highlight()
			end,
			"Toggle slow-line highlights",
			{},
		},
	})
end

return global
