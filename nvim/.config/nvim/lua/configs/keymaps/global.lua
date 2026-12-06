-- ═══════════════════════════════════════════════════════════
-- GLOBAL KEYMAPS
-- ═══════════════════════════════════════════════════════════
-- Tuple shape: { lhs, rhs, desc, opts }
-- Each tuple lives in the section for its mode (normal, visual, insert, terminal).
-- A tuple bound to several modes goes in the section of its first mode and lists
-- the rest in opts.mode, e.g. { "n", "x" } -> global.normal with opts.mode = { "n", "x" }.
-- Operator-pending (o) maps live in normal with opts.mode = "o".
local global = {}

-- ── Helpers used by rhs values ─────────────────────────────

-- A value as one table cell: lists joined, tables inline, `|` escaped
-- Longest a table cell gets: a whole `opts` table would otherwise be thousands of columns
-- wide, and the table would wrap into a block of lines per row.
local cell_max = 80
local pack_win

-- Cut `s` to cell_max columns, with an ellipsis when it is cut.
local function clip(s)
	if vim.fn.strdisplaywidth(s) > cell_max then
		return vim.fn.strcharpart(s, 0, cell_max - 1) .. "…"
	end
	return s
end

local function cell(v)
	if type(v) == "table" then
		v = vim.islist(v) and table.concat(vim.tbl_map(tostring, v), ", ")
			or vim.inspect(v, { newline = " ", indent = "" })
	end
	return (clip(tostring(v)):gsub("|", "\\|"))
end

-- A value as inline code, for paths, URLs and hashes
local function code(v)
	return v and ("`%s`"):format(clip(tostring(v))) or "-"
end

-- Append a two-column markdown table
local function add_table(lines, rows, start)
	if start then
		vim.list_extend(lines, { "| Property | Value |", "| --- | --- |" })
	end
	for _, r in ipairs(rows) do
		lines[#lines + 1] = ("| %s | %s |"):format(r[1], r[2])
	end
end

-- Cinch fields worth showing, in display order
local cinch_keys = {
	"build",
	"load",
	"init",
	"opts",
	"config",
	"after",
	"priority",
	"event",
	"ft",
	"cmd",
	"keys",
	"deps",
	"main",
	"cond",
}

local function pack_report()
	local plugs = vim.pack.get(nil, { info = false })
	table.sort(plugs, function(a, b)
		return a.spec.name:lower() < b.spec.name:lower()
	end)

	local lines = {
		("# vim.pack plugins (%d)"):format(#plugs),
		"",
		("_Snapshot %s_"):format(os.date("%Y-%m-%d %H:%M")),
		"",
		"| Plugin | Active | Load | Revision |",
		"| --- | --- | --- | --- |",
	}
	-- Overview first: one row per plugin
	for _, p in ipairs(plugs) do
		local pm = p.spec.data or {}
		lines[#lines + 1] = ("| %s | %s | %s | %s |"):format(
			p.spec.name,
			p.active and "yes" or "no",
			pm.load == nil and "trigger"
				or (
					pm.load == "later" and "later"
					or pm.load == "now" and "now"
					or "-"
				),
			code(p.rev and p.rev:sub(1, 7))
		)
	end

	-- Then each plugin: what vim.pack knows, then how Cinch handles it
	for _, p in ipairs(plugs) do
		vim.list_extend(lines, { "", "## " .. p.spec.name, "" })
		add_table(lines, {
			{ "src", code(p.spec.src) },
			{ "version", cell(p.spec.version or "default branch") },
			{ "rev", code(p.rev) },
			{ "active", p.active and "yes" or "no" },
			{ "path", code(vim.fn.fnamemodify(p.path, ":~")) },
		}, true)

		local pm = p.spec.data
		local rows = {}
		for _, key in ipairs(cinch_keys) do
			local v = pm and pm[key]
			-- Empty lists say nothing; leave them out
			if v ~= nil and not (type(v) == "table" and vim.tbl_isempty(v)) then
				rows[#rows + 1] = { key, cell(v) }
			end
		end
		if pm == nil then
			lines[#lines + 1] = "_Not in your config (lockfile only)._"
		elseif #rows == 0 then
			lines[#lines + 1] = "_No stored data._"
		else
			add_table(lines, rows, false)
		end
	end
	return lines
end

-- The width the report's text takes once rendered: markdown markers are hidden (backticks,
-- the `\|` escapes of a table cell), so they do not count. Plus a gutter each side, and
-- never wider than the screen, so a table does not wrap to fit it.
local function content_width(lines)
	local widest = 0
	for _, line in ipairs(lines) do
		local shown = line:gsub("`", ""):gsub("\\|", "|")
		widest = math.max(widest, vim.fn.strdisplaywidth(shown))
	end
	return math.min(math.max(widest + 4, 40), vim.o.columns - 4)
end

local function send_to_scratch()
	if pack_win and pack_win:valid() then
		return pack_win:close()
	end
	local lines = pack_report()
	local buf = vim.api.nvim_create_buf(false, true)
	vim.api.nvim_buf_set_lines(buf, 0, -1, false, lines)
	vim.bo[buf].modifiable = false
	vim.bo[buf].bufhidden = "wipe"
	vim.bo[buf].filetype = "markdown"

	pack_win = require("snacks").win({
		buf = buf,
		style = "scratch",
		title = " Cinch.nvim / vim.pack ",
		width = content_width(lines),
		bo = { buftype = "nofile", bufhidden = "wipe", buflisted = false },
		wo = {
			number = false,
			relativenumber = false,
			signcolumn = "no",
			foldcolumn = "0",
			statuscolumn = "",
			spell = false,
			wrap = false,
		},
		keys = { q = "close" },
	})
end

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
			local success, err = pcall(
				vim.fn.getloclist(0, { winid = 0 }).winid ~= 0
						and vim.cmd.lclose
					or vim.cmd.lopen
			)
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
			local success, err = pcall(
				vim.fn.getqflist({ winid = 0 }).winid ~= 0 and vim.cmd.cclose
					or vim.cmd.copen
			)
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
		"<leader>K",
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
	-- Multicursors
	-- VS Code-ish "select all occurrences" of word under cursor, then change
	{ "<leader>ma", "zq*", "Cursor at every match of word", { remap = true } },
	-- Cursor on every match of the last search
	{ "<leader>mn", "zqgn", "Cursor at every search match", { remap = true } },
	-- Add cursor and step to next match (like Ctrl-D in VS Code)
	{ "<leader>md", "1Qn", "Add cursor, go to next match" },
	-- Follow mode / restore
	{ "<leader>mf", "q=", "Toggle multicursor follow mode", { remap = true } },
	{ "<leader>mr", "gQ", "Restore last multicursors", { remap = true } },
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
	{ "<Leader>cu", "<Cmd>Cinch update<CR>", "Update Cinch", {} },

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
	{ "<Leader>gs", "<Cmd>Git<CR>", "Git status", {} },
	{ "<Leader>gp", "<Cmd>Git push<CR>", "Git push", {} },
	{ "<Leader>cc", "<Cmd>Cinch<CR>", "Cinch", { silent = true } },
	{ "U", "<C-r>", "Redo", { silent = true } },
	{ "<A-a>", "ggVG", "Select all", { silent = true } },
	{
		"<Leader>D",
		'"_d',
		"Delete without yanking",
		{ silent = true, mode = { "n", "x" } },
	},
	{
		"<Leader>ss",
		"<Cmd>AutoSession save<CR>",
		"Save session",
		{ silent = true },
	},
	-- Cinch / vim.pack report
	{ "<leader>cC", send_to_scratch, "Print Plugin vim.pack", {} },

	-- Windows
	{ "<Leader><C-w>", "<Cmd>close<CR>", "Close Window", { silent = true } },

	-- Toggles
	{ [[\o]], toggle_conceal, "Toggle conceal", { silent = true } },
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

	{ "<Leader>p", '"_dP', "Paste without yanking", {} },
	{
		"<leader>ma",
		"zq*",
		"Cursor at every match in selection",
		{ remap = true },
	},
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
