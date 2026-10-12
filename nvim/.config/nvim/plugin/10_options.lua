-- ================================
-- OPTIONS
-- ================================

-- Basic settings
vim.o.number = true -- Line numbers
vim.o.relativenumber = true -- Relative line numbers
vim.o.cursorline = true -- Highlight current line
vim.o.wrap = false -- Don't wrap lines
vim.o.scrolloff = 10 -- Keep 10 lines above/below cursor
vim.o.sidescrolloff = 8 -- Keep 8 columns left/right of cursor

vim.o.shada = "'100,<50,s10,:1000,/100,@100,h" -- Limit ShaDa file (for startup)

-- Editing ====================================================================
vim.o.formatoptions = 'rqnl1j' -- Improve comment editing
vim.o.spelloptions = 'camel' -- Treat camelCase word parts as separate words
vim.o.virtualedit = 'block' -- Allow going past end of line in blockwise mode

vim.o.iskeyword = '@,48-57,_,192-255,-' -- Treat dash as `word` textobject part

-- Pattern for a start of numbered list (used in `gw`). This reads as
-- "Start of list item is: at least one special character (digit, -, +, *)
-- possibly followed by punctuation (. or `)`) followed by at least one space".
vim.o.formatlistpat = [[^\s*[0-9\-\+\*]\+[\.\)]*\s\+]]

-- Indentation
vim.o.tabstop = 4 -- Tab width
vim.o.softtabstop = 4 -- Soft tab stop
vim.o.shiftwidth = 4 -- Indent width
vim.o.expandtab = true -- Use spaces instead of tabs
vim.o.smartindent = true -- Smart auto-indenting

-- Search settings
vim.o.ignorecase = true -- Case insensitive search
vim.o.smartcase = true -- Case sensitive if uppercase in search
vim.o.hlsearch = false -- Don't highlight search results

-- Visual settings
vim.o.laststatus = 3 -- Statusline 1, 2, 3
vim.o.signcolumn = 'yes' -- Always show sign column
vim.o.colorcolumn = '100' -- Show column at 100 characters
vim.o.showmatch = true -- Highlight matching brackets
vim.o.matchtime = 2 -- How long to show matching bracket
vim.o.showmode = false -- Don't show mode in command line
vim.o.pumheight = 10 -- Popup menu height
vim.o.pumblend = 10 -- Popup menu transparency
vim.o.synmaxcol = 300 -- Syntax highlighting limit
vim.o.winborder = 'rounded'

-- Special UI symbols. More is set via 'mini.basics' later.
vim.o.list = true -- Show helpful text indicators (see 'listchars')
vim.o.fillchars = 'eob: ,fold:╌'
vim.o.listchars = 'extends:…,nbsp:␣,precedes:…,tab:> '

-- File handling
vim.o.undofile = true -- Persistent undo
vim.o.updatetime = 300 -- Faster completion
vim.o.timeoutlen = 500 -- Key timeout duration
vim.o.ttimeoutlen = 10 -- Key code timeout

-- Behavior settings
vim.opt.path:append('**') -- include subdirectories in search
vim.o.mouse = 'a' -- Enable mouse support
vim.opt.clipboard:append('unnamedplus') -- Use system clipboard

-- Cursor settings
vim.o.guicursor = {
    'n-v-c:block',
    'i-ci-ve:block',
    'r-cr:hor20',
    'o:hor50',
    'a:blinkwait700-blinkoff400-blinkon250-Cursor/lCursor',
    'sm:block-blinkwait175-blinkoff150-blinkon175',
}

-- Don't auto-wrap comments and don't insert comment leader after hitting 'o'.
-- Do on `FileType` to always override these changes from filetype plugins.
local f = function() vim.cmd('setlocal formatoptions-=c formatoptions-=o') end
Config.new_autocmd('FileType', nil, f, "Proper 'formatoptions'")

-- Folds (see `:h fold-commands`, `:h zM`, `:h zR`, `:h zA`, `:h zj`)
vim.o.foldlevel = 10 -- Fold nothing by default; set to 0 or 1 to fold
vim.o.foldmethod = 'expr' -- Fold with tree-sitter (see 'foldexpr')
vim.o.foldexpr = 'v:lua.vim.treesitter.foldexpr()'
vim.o.foldnestmax = 10 -- Limit number of fold levels
vim.o.foldtext = '' -- Show text under fold with its highlighting

-- Split behavior
vim.o.splitbelow = true -- Horizontal splits will be below
vim.o.splitkeep = 'screen' -- Reduce scroll during window split
vim.o.splitright = true -- Vertical splits will be to the right

-- Command-line completion
vim.opt.wildignore:append('*.o,*.obj,*.yc,*.class,*.jar')

-- Better diff options
vim.opt.diffopt:append('linematch:60')

-- Performance improvements
vim.o.redrawtime = 10000
vim.o.maxmempattern = 20000

-- Grep
vim.o.grepprg = 'rg --vimgrep --smart-case --hidden'
vim.o.grepformat = '%f:%l:%c:%m'

-- File options
vim.g.netrw_liststyle = 3 -- tree view
vim.g.netrw_banner = 0 -- hide the top banner
vim.g.netrw_winsize = 25 -- fix the left split width
vim.g.netrw_browse_split = 0 -- open files in the previous window
vim.g.netrw_altfile = 1 -- keep the alternate file correct
