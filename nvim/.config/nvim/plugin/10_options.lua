-- ============================================================================
-- OPTIONS
-- ============================================================================
-- Leaders are set by packman in 'init.lua'
vim.o.mouse = 'a' -- Enable mouse support
vim.o.clipboard = 'unnamedplus' -- Use system clipboard
vim.opt.path:append('**') -- include subdirectories in search

-- Cursor settings
vim.o.guicursor = {
    'n-v:block-blinkon100-blinkoff400', -- Normal/Visual: Solid block (no blinking)
    -- 'n-c:block-Cursor', -- Normal/Cmdline: Block
    -- 'v-ve:ver35-vCursor', -- Visual: Medium vertical bar
    'i-ci:hor20-blinkon200-blinkoff200', -- Insert: Fast blinking underline
    -- 'i-ci:ver15-iCursor', -- Insert: Thin vertical bar
    'c-cr-o:block', -- Command/Replace: Standard block
    -- 'r-cr:hor20-rCursor', -- Replace: Thin underline
    'sm:block-blinkwait100-blinkoff100-blinkon100', -- Showmatch: Ultra-fast blink
    -- 'o:hor50-oCursor', -- Operator-pending: Thick underline
}

vim.o.autowrite = true
vim.o.confirm = true

vim.o.inccommand = 'nosplit'
vim.o.jumpoptions = 'view'

vim.o.shada = "'100,<50,s10,:1000,/100,@100,h" -- Limit ShaDa file (for startup)
vim.o.scrolloff = 4 -- Keep 4 lines above/below cursor
vim.o.sessionoptions =
    { 'buffers', 'curdir', 'tabpages', 'winsize', 'help', 'globals', 'skiprtp', 'folds' }

vim.o.number = true --  show line numbers
vim.o.relativenumber = false -- show relative line numbers
vim.o.wrap = false -- dont wrap lines

vim.o.expandtab = true -- Use spaces instead of tabs
vim.o.tabstop = 4 -- Tab width
vim.o.softtabstop = 4 -- Soft tab stop
vim.o.shiftwidth = 4 -- Indent width
vim.o.shiftround = true

vim.o.smartindent = true -- Smart auto-indenting
vim.o.ignorecase = true -- Case-insensitive search...
vim.o.smartcase = true -- ...unless the pattern has uppercase
vim.o.smoothscroll = true

-- Search: live preview while typing, matches stay lit after <CR>, case-insensitive unless the
-- pattern carries an uppercase letter, and wrapping at the end of the file.
vim.opt.incsearch = true
vim.opt.hlsearch = true

vim.o.grepprg = 'rg --vimgrep --smart-case --hidden' -- `:grep` / `<Leader>fg`
vim.o.grepformat = '%f:%l:%c:%m'

vim.o.list = true -- Show helpful text indicators (see 'listchars')
vim.o.ruler = false
vim.o.fillchars = 'eob: ,fold:╌'
vim.o.listchars = 'extends:…,nbsp:␣,tab:> '

vim.o.pumblend = 10
vim.o.pumheight = 10

vim.o.foldmethod = 'expr'
vim.o.foldexpr = 'v:lua.vim.treesitter.foldexpr()' -- Falls back to no folds without a parser
vim.o.foldlevel = 10
vim.o.foldnestmax = 10

vim.opt.shortmess:remove('S') -- Ensure the search index count (e.g., [3/12]) is visible
vim.opt.shortmess:append('ltToOFWIcC')

vim.o.splitbelow = true -- Horizontal splits will be below
vim.o.splitkeep = 'screen' -- Reduce scroll during window split
vim.o.splitright = true -- Vertical splits will be to the right

vim.o.virtualedit = 'block'

-- File handling
vim.o.undofile = true -- Persistent undo
vim.o.undolevels = 10000

vim.o.updatetime = 300 -- Faster completion
vim.o.timeoutlen = 500 -- Key timeout duration
vim.o.ttimeoutlen = 10 -- Key code timeout

vim.o.spelllang = { 'en' }
vim.g.netrw_liststyle = 3 -- tree view
vim.g.netrw_banner = 0 -- hide the top banner
vim.g.netrw_winsize = 25 -- fix the left split width
vim.g.netrw_browse_split = 0 -- open files in the previous window
vim.g.netrw_altfile = 1 -- keep the alternate file correct

--End-of-file
