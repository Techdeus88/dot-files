-- ════════════════════════════════════════════════════════════════════════════════════════════
--  options
-- ════════════════════════════════════════════════════════════════════════════════════════════
local M = {}

M.global = function()
	-- ────────────────────────────────────────────────────────────────────────────────────────
	--  Netrw
	-- ────────────────────────────────────────────────────────────────────────────────────────
	vim.g.netrw_banner = 0 -- hide the help banner
	vim.g.netrw_hide = 1 -- hide files matching netrw_list_hide
	vim.g.netrw_browse_split = 0 -- open files in the current window
	vim.g.netrw_altv = 1 -- vertical splits open to the right
	vim.g.netrw_liststyle = 1 -- long listing (size + time)
	vim.g.netrw_winsize = 20 -- split size as a percentage
	vim.g.netrw_keepdir = 1 -- don't change cwd while browsing
	vim.g.netrw_list_hide = [[\(^\|\s\s\)\zs\.\S\+]] -- hide dotfiles
	vim.g.netrw_localcopydircmd = "cp -r"
	-- ────────────────────────────────────────────────────────────────────────────────────────
	--  General
	-- ────────────────────────────────────────────────────────────────────────────────────────
	vim.opt.encoding = "utf-8" -- (matches-default)
	vim.opt.fileformats = "unix,mac,dos"
	vim.opt.hidden = true -- allow switching away from modified buffers (matches-default)
	vim.opt.magic = true -- (matches-default)
	vim.opt.termguicolors = true
	-- Allow per-project .nvim.lua / .exrc files; enforce secure mode for them.
	vim.opt.exrc = true
	vim.opt.secure = true
	-- Allow blockwise virtual editing beyond line ends.
	vim.opt.virtualedit = "block"
	-- ────────────────────────────────────────────────────────────────────────────────────────
	--  Files: Backup, Swap, Undo & Sessions
	-- ────────────────────────────────────────────────────────────────────────────────────────
	-- Swap files and a temporary backup while writing protect against crashes.
	vim.opt.backup = false -- (matches-default)
	vim.opt.writebackup = true
	vim.opt.swapfile = true
	vim.opt.backupskip =
		"/tmp/*,$TMPDIR/*,$TMP/*,$TEMP/*,*/shm/*,/private/var/*,.vault.vim"
	-- Persist undo history across sessions.
	vim.opt.undofile = true
	-- local undodir = vim.fn.expand("~/.vim/undodir")
	-- vim.fn.mkdir(undodir, "p")
	-- vim.opt.undodir = undodir
	-- History & shada: globals, 300 marks, 50 register lines, 100 input-line entries, ~1 MB items,
	-- no hlsearch on load. Command and search history fall back to 'history'.
	vim.opt.history = 10000 -- (matches-default)
	vim.opt.shada = "!,'300,<50,@100,s1000,h"
	vim.opt.viewoptions = "folds,cursor,curdir,slash,unix"
	vim.opt.sessionoptions =
		"blank,buffers,curdir,folds,help,tabpages,winsize,winpos,terminal,localoptions"
	-- Alternative: store swap, undo, backup and view files under the unified cache path.
	-- vim.opt.directory = _G.techdeus.global.cache_path .. "/swag/"
	-- vim.opt.undodir = _G.techdeus.global.cache_path .. "/undo/"
	-- vim.opt.backupdir = _G.techdeus.global.cache_path .. "/backup/"
	-- vim.opt.viewdir = _G.techdeus.global.cache_path .. "/view/"
	-- ────────────────────────────────────────────────────────────────────────────────────────
	--  Completion & Wildmenu
	-- ────────────────────────────────────────────────────────────────────────────────────────
	-- Insert-mode completion.
	vim.opt.completeopt = { "menuone", "popup", "noinsert" }
	vim.opt.complete = ".,w,b,k" -- current buffer, windows, buffers, dictionary
	vim.opt.pumheight = 15
	-- Command-line completion: longest common prefix first, then cycle the full list in a popup.
	vim.opt.wildmenu = true -- (matches-default)
	vim.opt.wildmode = "longest:full,full"
	vim.opt.wildoptions = "pum,tagfile" -- (matches-default)
	vim.opt.wildignorecase = true
	-- Exclude generated files, binaries and dependency trees from the wildmenu.
	vim.opt.wildignore = table.concat({
		".git",
		".hg",
		".svn",
		"*.pyc",
		"*.o",
		"*.out",
		"*.jpg",
		"*.jpeg",
		"*.png",
		"*.gif",
		"*.zip",
		"**/tmp/**",
		"*.DS_Store",
		"**/node_modules/**",
		"**/bower_modules/**",
	}, ",")
	-- ────────────────────────────────────────────────────────────────────────────────────────
	--  Indentation & Formatting
	-- ────────────────────────────────────────────────────────────────────────────────────────
	vim.opt.expandtab = true
	vim.opt.tabstop = 4
	vim.opt.shiftwidth = 4
	vim.opt.softtabstop = -1 -- follow shiftwidth
	vim.opt.smarttab = true -- (matches-default)
	vim.opt.shiftround = true -- round indents to multiples of shiftwidth
	vim.opt.autoindent = true -- (matches-default)
	-- Auto-wrap comments, continue comment leaders, smart joins.
	vim.opt.formatoptions = "1jcroql"
	vim.opt.textwidth = 80
	-- ────────────────────────────────────────────────────────────────────────────────────────
	--  Wrapping
	-- ────────────────────────────────────────────────────────────────────────────────────────
	vim.opt.wrap = true -- (matches-default)
	vim.opt.linebreak = true -- break at word boundaries (see 'breakat')
	vim.opt.breakindent = true -- indent continuation lines (required for 'breakindentopt')
	vim.opt.breakat = " \t;:,!?"
	vim.opt.breakindentopt = "shift:2,min:20"
	vim.opt.showbreak = "↳  " -- indicator at the start of continuation lines
	-- ────────────────────────────────────────────────────────────────────────────────────────
	--  Movement & Editing
	-- ────────────────────────────────────────────────────────────────────────────────────────
	vim.opt.startofline = false -- don't jump to the first non-blank when moving between lines (matches-default)
	vim.opt.whichwrap = "h,l,<,>,[,],~" -- let these keys wrap to the previous/next line
	vim.opt.backspace = "indent,eol,start" -- (matches-default)
	vim.opt.jumpoptions = "stack" -- <C-o>/<C-i> behave like browser back/forward
	-- Keep context around the cursor.
	vim.opt.scrolloff = 2
	vim.opt.sidescrolloff = 5
	-- ────────────────────────────────────────────────────────────────────────────────────────
	--  Windows & Splits
	-- ────────────────────────────────────────────────────────────────────────────────────────
	vim.opt.splitbelow = true
	vim.opt.splitright = true
	vim.opt.splitkeep = "screen" -- keep text in place when splitting
	vim.opt.switchbuf = "useopen" -- reuse an already-open window when switching buffers
	vim.opt.equalalways = false -- don't equalize window sizes after split/close
	vim.opt.winwidth = 30
	vim.opt.winminwidth = 1 -- to match DiffBandit needs (matches-default)
	vim.opt.helpheight = 12
	vim.opt.previewheight = 12 -- (matches-default)
	vim.opt.cmdwinheight = 5
	-- ────────────────────────────────────────────────────────────────────────────────────────
	--  UI: Gutter & Columns
	-- ────────────────────────────────────────────────────────────────────────────────────────
	vim.opt.number = true
	vim.opt.relativenumber = false -- (matches-default)
	vim.opt.numberwidth = 1
	-- Hide the native sign column; statuscol.nvim renders signs in 'statuscolumn' instead.
	-- vim.opt.signcolumn = "no"
	vim.opt.cursorline = true
	vim.opt.cursorcolumn = true
	vim.opt.colorcolumn = "80"
	-- ────────────────────────────────────────────────────────────────────────────────────────
	--  UI: Statusline, Tabline & Command Line
	-- ────────────────────────────────────────────────────────────────────────────────────────
	vim.opt.laststatus = 3 -- one global status line for all windows
	vim.opt.showtabline = 1 -- tabline only when there are multiple tabs (matches-default)
	vim.opt.cmdheight = 0 -- hide the command line when not typing
	vim.opt.showmode = false -- mode is shown by the status line
	vim.opt.showcmd = false
	vim.opt.ruler = false
	vim.opt.shortmess = "ltToOCFIS" -- trim noisy messages
	vim.opt.display = "lastline" -- (matches-default)
	-- ────────────────────────────────────────────────────────────────────────────────────────
	--  UI: Floating Windows & Popups
	-- ────────────────────────────────────────────────────────────────────────────────────────
	vim.opt.winborder = "rounded"
	vim.opt.pumblend = 0 -- no popup-menu transparency (matches-default)
	vim.opt.winblend = 0 -- no floating-window transparency (matches-default)
	-- Bells: flash instead of beeping. 'belloff' defaults to "all", which silences every bell.
	vim.opt.belloff = ""
	vim.opt.errorbells = true
	vim.opt.visualbell = true
	-- Use the system clipboard for all yank/put operations (deferred to keep startup fast).
	vim.schedule(function()
		vim.o.clipboard = "unnamedplus"
	end)
	-- ────────────────────────────────────────────────────────────────────────────────────────
	--  Mouse & Cursor
	-- ────────────────────────────────────────────────────────────────────────────────────────
	vim.opt.mouse = "nv"
	vim.opt.mousemodel = "extend"
	vim.opt.guicursor = table.concat({
		"n-v-c:block", -- normal / visual / command: block
		"i-ci-ve:ver50", -- insert: vertical bar
		"r-cr:hor20", -- replace: underline
		"o:hor50", -- operator-pending: thick underline
		"t:block-TermCursor", -- terminal mode cursor
	}, ",")

	-- ────────────────────────────────────────────────────────────────────────────────────────
	--  Search & Grep
	-- ────────────────────────────────────────────────────────────────────────────────────────
	-- Live preview while typing, matches stay lit after <CR>, case-insensitive unless the
	-- pattern carries an uppercase letter, and wrap around at the end of the file.
	vim.opt.incsearch = true -- (matches-default)
	vim.opt.hlsearch = true -- (matches-default)
	vim.opt.ignorecase = true
	vim.opt.smartcase = true
	vim.opt.wrapscan = true -- (matches-default)
	vim.opt.infercase = true
	-- Show substitution results live without a split window.
	vim.opt.inccommand = "nosplit" -- (matches-default)
	vim.opt.grepformat = "%f:%l:%c:%m" -- (matches-default)
	-- Use ripgrep as the :grep backend; include dotfiles but skip the .git directory.
	vim.opt.grepprg = "rg --hidden --glob=!.git --vimgrep --smart-case --"
	-- ────────────────────────────────────────────────────────────────────────────────────────
	--  UI: Characters, Whitespace & Conceal
	-- ────────────────────────────────────────────────────────────────────────────────────────
	-- Whitespace hidden by default — matches the Control Center "Show whitespace characters"
	-- toggle (the 'list' vim.option, which defaults to off). Enabling it reveals the glyphs below.
	vim.opt.list = false -- (matches-default)

	-- Visible glyphs for whitespace, so enabling 'list' actually reveals tabs / trailing / nbsp /
	-- spaces instead of rendering them as blanks.
	vim.opt.listchars =
		"tab:» ,nbsp:␣,trail:·,space:·,extends:→,precedes:←"

	vim.opt.fillchars = {
		diff = "╱", -- diagonal slash for removed diff regions
		eob = " ", -- hide the ~ end-of-buffer markers
		-- Window separators: a space instead of the box-drawing glyph, so each separator cell is a
		-- SOLID bar of the WinSeparator background with no thin line rendered inside it.
		vert = " ",
		horiz = " ",
		horizup = " ",
		horizdown = " ",
		vertleft = " ",
		vertright = " ",
		verthoriz = " ",
	}
	-- Conceal level 2: replace concealed text with cchar, hides markup in Markdown etc.
	vim.opt.conceallevel = 2
	-- ────────────────────────────────────────────────────────────────────────────────────────
	--  Diff
	-- ────────────────────────────────────────────────────────────────────────────────────────
	-- Histogram algorithm with aggressive line-matching and full context.
	vim.opt.diffopt = {
		"internal", -- (matches-default)
		"filler", -- (matches-default)
		"closeoff", -- (matches-default)
		"vertical",
		"context:100",
		"algorithm:histogram",
		"linematch:100",
		"indent-heuristic", -- (matches-default)
	}
	-- ────────────────────────────────────────────────────────────────────────────────────────
	--  Folding
	-- ────────────────────────────────────────────────────────────────────────────────────────
	-- Fold column visible, everything starts open. No 'foldmethod' / 'foldexpr' / 'foldtext' is
	-- set anywhere in this config, so folds are manual (the default).
	vim.opt.foldenable = true -- (matches-default)
	vim.opt.foldcolumn = "1"
	vim.opt.foldlevel = 99
	vim.opt.foldlevelstart = 99
	-- ────────────────────────────────────────────────────────────────────────────────────────
	--  Performance & Timing
	-- ────────────────────────────────────────────────────────────────────────────────────────
	vim.opt.updatetime = 100 -- fast CursorHold events and plugin refresh
	vim.opt.redrawtime = 1500 -- max ms spent on syntax/search highlighting per redraw
	vim.opt.synmaxcol = 2500 -- stop syntax highlighting on very long lines
end
--
return M
