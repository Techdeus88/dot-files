-- ================================
-- KEYMAPS
-- ================================

Config.leader_group_clues = {
    { mode = 'n', keys = '<Leader>b', desc = '+Buffer' },
    { mode = 'n', keys = '<Leader>e', desc = '+Explore' },
    { mode = 'n', keys = '<Leader>f', desc = '+Find' },
    { mode = 'n', keys = '<Leader>g', desc = '+Git' },
    { mode = 'n', keys = '<Leader>l', desc = '+Language' },
    { mode = 'n', keys = '<Leader>m', desc = '+Map' },
    { mode = 'n', keys = '<Leader>o', desc = '+Other' },
    { mode = 'n', keys = '<Leader>p', desc = '+Path' },
    { mode = 'n', keys = '<Leader>r', desc = '+Config/Rename' },
    { mode = 'n', keys = '<Leader>s', desc = '+Session' },
    { mode = 'n', keys = '<Leader>t', desc = '+Tab' },
    { mode = 'n', keys = '<Leader>v', desc = '+Visits' },
    { mode = 'n', keys = '<Leader>x', desc = '+Diagnostics' },
    { mode = 'n', keys = '<Leader>z', desc = '+Zen' },

    { mode = 'x', keys = '<Leader>g', desc = '+Git' },
    { mode = 'x', keys = '<Leader>l', desc = '+Language' },
}

local nmap = function(lhs, rhs, desc)
    -- See `:h vim.keymap.set()`
    vim.keymap.set('n', lhs, rhs, { desc = desc })
end

nmap('[p', '<Cmd>exe "iput! " . v:register<CR>', 'Paste Above')
nmap(']p', '<Cmd>exe "iput "  . v:register<CR>', 'Paste Below')

local nmap_leader = function(suffix, rhs, desc)
    vim.keymap.set('n', '<Leader>' .. suffix, rhs, { desc = desc })
end

local xmap_leader = function(suffix, rhs, desc)
    vim.keymap.set('x', '<Leader>' .. suffix, rhs, { desc = desc })
end

function _G.native_find(text, _)
    local ignore_patterns = {
        'node_modules',
        '%.git',
        '%.cache',
        'dist',
        'build',
        '%.tmp',
        '%.log',
    }

    local files = vim.fn.glob('**/*', true, true)
    local result = {}
    for _, f in ipairs(files) do
        if vim.fn.isdirectory(f) == 0 then
            local skip = false
            for _, pat in ipairs(ignore_patterns) do
                if f:match(pat) then
                    skip = true
                    break
                end
            end
            if not skip then result[#result + 1] = f end
        end
    end
    return vim.fn.matchfuzzy(result, text)
end

vim.opt.findfunc = 'v:lua.native_find'

-- Provided elsewhere, so not mapped here:
-- - `Y` (yank to end of line) and visual `P` (paste without yanking) are built-in
-- - `<C-hjkl>`, `<C-arrows>`, `<C-s>`, `\h` (toggle hlsearch) from 'mini.basics'
-- - `n`/`N`/`*`/`#` centering lives with 'mini.map' in 'plugin/40_plugins.lua'
-- - `[b`/`]b` buffer navigation from 'mini.bracketed'
vim.keymap.set('n', '<C-d>', '<C-d>zz', { desc = 'Half page down (centered)' })
vim.keymap.set('n', '<C-u>', '<C-u>zz', { desc = 'Half page up (centered)' })

-- Delete without yanking
vim.keymap.set({ 'n', 'x' }, '<leader>d', '"_d', { desc = 'Delete without yanking' })

vim.keymap.set('n', '<leader>bb', '<Cmd>Pick buffers<CR>', { desc = 'List buffers' })
vim.keymap.set('n', '<leader>ee', '<Cmd>Lexplore<CR>', { desc = 'Explore (netrw)' })

-- Splitting (`<C-w>s`/`<C-w>v` are the built-in splits)
vim.keymap.set('n', '|', '<Cmd>vsplit<CR>', { desc = 'Split window vertically' })

-- Better indenting in visual mode
vim.keymap.set('x', '<', '<gv', { desc = 'Indent left and reselect' })
vim.keymap.set('x', '>', '>gv', { desc = 'Indent right and reselect' })

local function mini_files_open()
    local files = require('mini.files')
    files.open(nil, false)
end

local function mini_files_open_curr_dir()
    local files = require('mini.files')
    files.open(vim.api.nvim_buf_get_name(0), false)
end

-- File tree ('mini.files')
vim.keymap.set('n', '<leader>ef', mini_files_open, { desc = 'Open file tree' })
vim.keymap.set(
    'n',
    '<leader>ec',
    mini_files_open_curr_dir,
    { desc = 'Open file tree at current file' }
)

-- Better J behavior
vim.keymap.set('n', 'J', 'mzJ`z', { desc = 'Join lines and keep cursor position' })

-- Quick config editing
-- Reload is `<Leader>sR` ('mini.sessions' restart); sourcing init.lua skips 'plugin/'
vim.keymap.set('n', '<leader>rc', '<Cmd>edit $MYVIMRC<CR>', { desc = 'Edit config' })
-- Line-number toggles live on 'mini.basics' `\n` and `\r`
-- `jj` exits Insert mode via 'mini.keymap' combo in 'plugin/40_plugins.lua'
vim.keymap.set('i', '<esc>', '<nop>')
vim.keymap.set('x', 'J', ":m '>+1<CR>gv=gv", { desc = 'Move selection down' })
vim.keymap.set('x', 'K', ":m '<-2<CR>gv=gv", { desc = 'Move selection up' })

-- ============================================================================
-- BUFFER/FILE UTILITIES
-- ============================================================================
-- Scratch Buffer
local new_scratch_buffer = function()
    vim.api.nvim_win_set_buf(0, vim.api.nvim_create_buf(true, true))
end

nmap_leader('bs', new_scratch_buffer, 'Scratch')

-- `q` closes quickfix, help and other special (non-file) windows. Buffer-local,
-- so macro recording with `q` keeps working in regular buffers.
local q_close_skip_ft = {
    ministarter = true, -- `q` is a query character
    minipick = true,
    netrw = true, -- Has `q*` mappings
}

local close_window = function()
    -- `:close` fails on the last window, so delete the buffer instead
    if not pcall(vim.cmd.close) then vim.cmd.bdelete() end
end

local map_q_close = function(ev)
    local bo = vim.bo[ev.buf]
    if q_close_skip_ft[bo.filetype] then return end

    local special = bo.buftype == 'help'
        or bo.buftype == 'quickfix'
        or bo.filetype == 'nvim-pack'
        -- Read-only or unlisted output (`:Git`, `:checkhealth`, ...), but not
        -- editable scratch buffers like `<Leader>bs`
        or (
            (bo.buftype == 'nofile' or bo.buftype == 'nowrite')
            and not (bo.modifiable and bo.buflisted)
        )
    if not special then return end

    -- Keep `q` mappings set by the buffer's owner (checkhealth, mini.files, ...)
    for _, map in ipairs(vim.api.nvim_buf_get_keymap(ev.buf, 'n')) do
        if map.lhs == 'q' then return end
    end

    vim.keymap.set(
        'n',
        'q',
        close_window,
        { buffer = ev.buf, nowait = true, desc = 'Close window' }
    )
end

-- `BufWinEnter` catches buffers whose 'buftype' is set after their filetype
Config.new_autocmd(
    { 'FileType', 'BufWinEnter' },
    '*',
    map_q_close,
    'Map `q` to close special windows'
)

-- Close all buffers except current
vim.keymap.set(
    'n',
    '<leader>bo',
    '<Cmd>%bd|e#|bd#<CR>',
    { desc = 'Close all buffers except current' }
)

-- Rename current file
vim.keymap.set('n', '<leader>rn', function()
    local old_name = vim.fn.expand('%')
    local new_name = vim.fn.input('New file name: ', old_name)
    if new_name ~= '' and new_name ~= old_name then
        vim.cmd('saveas ' .. new_name)
        vim.fn.delete(old_name)
        print('File renamed to: ' .. new_name)
    end
end, { desc = 'Rename current file' })

-- Copy file path variations
vim.keymap.set('n', '<leader>pf', function()
    local path = vim.fn.expand('%:p')
    vim.fn.setreg('+', path)
    print('Full path: ' .. path)
end, { desc = 'Copy full file path' })

vim.keymap.set('n', '<leader>pr', function()
    local path = vim.fn.expand('%')
    vim.fn.setreg('+', path)
    print('Relative path: ' .. path)
end, { desc = 'Copy relative file path' })

nmap_leader('f/', '<Cmd>Pick history scope="/"<CR>', '"/" history')
nmap_leader('f:', '<Cmd>Pick history scope=":"<CR>', '":" history')
nmap_leader('fF', '<Cmd>Pick files<CR>', 'Files (pick)')
nmap_leader('fG', '<Cmd>Pick grep_live<CR>', 'Grep live (pick)')
nmap_leader('fh', '<Cmd>Pick help<CR>', 'Help tags')
nmap_leader('fk', '<Cmd>Pick keymaps<CR>', 'Keymaps')
nmap_leader('fo', '<Cmd>Pick oldfiles<CR>', 'Old files')
nmap_leader('fr', '<Cmd>Pick resume<CR>', 'Resume picker')
nmap_leader('fw', '<Cmd>Pick grep pattern="<cword>"<CR>', 'Grep word under cursor')
-- g is for 'Git'. Common usage:
-- - `<Leader>gs` - show information at cursor
-- - `<Leader>go` - toggle 'mini.diff' overlay to show in-buffer unstaged changes
-- - `<Leader>gd` - show unstaged changes as a patch in separate tabpage
-- - `<Leader>gL` - show Git log of current file
local git_log_cmd = [[Git log --pretty=format:\%h\ \%as\ │\ \%s --topo-order]]
local git_log_buf_cmd = git_log_cmd .. ' --follow -- %'

nmap_leader('ga', '<Cmd>Git diff --cached<CR>', 'Added diff')
nmap_leader('gA', '<Cmd>Git diff --cached -- %<CR>', 'Added diff buffer')
nmap_leader('gc', '<Cmd>Git commit<CR>', 'Commit')
nmap_leader('gC', '<Cmd>Git commit --amend<CR>', 'Commit amend')
nmap_leader('gd', '<Cmd>Git diff<CR>', 'Diff')
nmap_leader('gD', '<Cmd>Git diff -- %<CR>', 'Diff buffer')
nmap_leader('gl', '<Cmd>' .. git_log_cmd .. '<CR>', 'Log')
nmap_leader('gL', '<Cmd>' .. git_log_buf_cmd .. '<CR>', 'Log buffer')
nmap_leader('go', '<Cmd>lua MiniDiff.toggle_overlay()<CR>', 'Toggle overlay')
nmap_leader('gs', '<Cmd>lua MiniGit.show_at_cursor()<CR>', 'Show at cursor')

xmap_leader('gs', '<Cmd>lua MiniGit.show_at_cursor()<CR>', 'Show at selection')
-- o is for 'Other'. Common usage:
-- - `<Leader>oz` - toggle between "zoomed" and regular view of current buffer
nmap_leader('or', '<Cmd>lua MiniMisc.resize_window()<CR>', 'Resize to default width')
nmap_leader('ot', '<Cmd>lua MiniTrailspace.trim()<CR>', 'Trim trailspace')
nmap_leader('oz', '<Cmd>lua MiniMisc.zoom()<CR>', 'Zoom toggle')

local session_new = 'vim.ui.input({ prompt = "Session name: " }, MiniSessions.write)'

nmap_leader('sd', '<Cmd>lua MiniSessions.select("delete")<CR>', 'Delete')
nmap_leader('sn', '<Cmd>lua ' .. session_new .. '<CR>', 'New')
nmap_leader('sr', '<Cmd>lua MiniSessions.select("read")<CR>', 'Read')
nmap_leader('sR', '<Cmd>lua MiniSessions.restart()<CR>', 'Restart')
nmap_leader('sw', '<Cmd>lua MiniSessions.write()<CR>', 'Write current')

nmap_leader('fg', function()
    vim.ui.input({ prompt = 'Grep: ' }, function(pattern)
        if pattern then
            vim.cmd('silent grep! ' .. vim.fn.fnameescape(pattern))
            vim.cmd('copen')
        end
    end)
end, 'Grep (project)')

nmap_leader('ff', ':find ', 'Find file')
