-- ============================================================================
-- KEYMAPS
-- ============================================================================
-- Every mapping goes through `map()`: description first, `silent` by default,
-- extra `opts` (like `{ silent = false }` or `{ remap = true }`) override.

---@param mode string|string[]
---@param lhs string
---@param rhs string|function
---@param desc string
---@param opts? vim.keymap.set.Opts
local map = function(mode, lhs, rhs, desc, opts)
    opts = vim.tbl_extend('force', { desc = desc, silent = true }, opts or {})
    vim.keymap.set(mode, lhs, rhs, opts)
end

local nmap = function(lhs, rhs, desc, opts) map('n', lhs, rhs, desc, opts) end
local xmap = function(lhs, rhs, desc, opts) map('x', lhs, rhs, desc, opts) end
local nmap_leader = function(suffix, rhs, desc, opts) nmap('<Leader>' .. suffix, rhs, desc, opts) end
-- local xmap_leader = function(suffix, rhs, desc, opts) xmap('<Leader>' .. suffix, rhs, desc, opts) end

-- Packman
map('n', '<leader>pm', '<CMD>Packman<cr>', 'Packman')

-- Editing --------------------------------------------------------------------
nmap('[p', '<Cmd>exe "iput! " . v:register<CR>', 'Paste above')
nmap(']p', '<Cmd>exe "iput "  . v:register<CR>', 'Paste below')
-- nmap('<C-d>', '<C-d>zz', 'Half page down (centered)')
-- nmap('<C-u>', '<C-u>zz', 'Half page up (centered)')
-- nmap('J', 'mzJ`z', 'Join lines (keep cursor)')

-- Base editor functions
nmap('U', '<C-r>', 'Redo')
nmap('<A-a>', 'ggVG', 'Select all')
nmap('<C-a>', 'ggVG', 'Select all')
map({ 'n', 'x' }, '<Leader>D', '"_d', 'Delete without yanking')

-- Indent
xmap('<', '<gv', 'Indent left (reselect)')
xmap('>', '>gv', 'Indent right (reselect)')
-- `<Tab>` is also `<C-i>` (jump forward) unless the terminal sends CSI-u, like Ghostty
nmap('<Tab>', '>>', 'Indent line')
nmap('<S-Tab>', '<<', 'Dedent line')

-- VS Code style: Shift+arrows start/extend a charwise selection
for _, key in ipairs({ 'Left', 'Right', 'Up', 'Down' }) do
    local desc = 'Select ' .. key:lower()
    nmap('<S-' .. key .. '>', 'v<' .. key .. '>', desc)
    map('i', '<S-' .. key .. '>', '<C-o>v<' .. key .. '>', desc)
    xmap('<S-' .. key .. '>', '<' .. key .. '>', desc)
end

-- Same for H/J/K/L, so join is `:join`/`gJ` and LSP hover moves to `gK`
for key, dir in pairs({ H = 'h', J = 'j', K = 'k', L = 'l' }) do
    nmap(key, 'v' .. dir, 'Select ' .. dir)
    xmap(key, dir, 'Select ' .. dir)
end
nmap('gK', vim.lsp.buf.hover, 'LSP hover')

-- VS Code style: Alt+Shift+Up/Down move the line or selection (via mini.move)
map({ 'n', 'x' }, '<M-S-Up>', '<M-K>', 'Move line/selection up', { remap = true })
map({ 'n', 'x' }, '<M-S-Down>', '<M-J>', 'Move line/selection down', { remap = true })

-- Spelling (built-in `]s`/`[s`, mapped only to give them descriptions)
nmap(']s', ']s', 'Next misspelled word')
nmap('[s', '[s', 'Previous misspelled word')
nmap('z0', '1z=', 'Fix word under cursor (first suggestion)')

-- Folds ----------------------------------------------------------------------
nmap('zv', 'zMzvzz', 'Close all folds except current')
nmap('zj', 'zcjzOzz', 'Close fold, open next')
nmap('zk', 'zckzOzz', 'Close fold, open previous')

-- Files, quit, config --------------------------------------------------------
map({ 'n', 'x' }, '<Leader>W', '<Cmd>write<CR>', 'Write')
nmap_leader('q', '<Cmd>quit<CR>', 'Quit')
nmap_leader('R', '<Cmd>restart<CR>', 'Restart Neovim')
nmap_leader('N', '<Cmd>help news<CR>', 'Neovim news')
nmap_leader('rc', '<Cmd>edit $MYVIMRC<CR>', 'Edit config')

-- `vim.lsp.util.rename` moves the file, renames the buffer and tells LSP servers
local rename_file = function()
    local old_name = vim.api.nvim_buf_get_name(0)
    if old_name == '' then return vim.notify('Buffer has no file name') end
    local new_name = vim.fn.input('New file name: ', vim.fn.fnamemodify(old_name, ':.'), 'file')
    if new_name == '' then return end
    new_name = vim.fn.fnamemodify(new_name, ':p')
    if new_name == old_name then return end
    vim.cmd('silent! update')
    vim.lsp.util.rename(old_name, new_name)
    vim.notify('File renamed to: ' .. vim.fn.fnamemodify(new_name, ':.'))
end
nmap_leader('rn', rename_file, 'Rename current file')

-- Find and grep (native) -----------------------------------------------------
-- `:find` fuzzy-matches `rg --files` (respects .gitignore). The list is built once per
-- command line, not on every completion keystroke.
local find_cache
function _G.native_find(text, _)
    if not find_cache then
        local res = vim.system({ 'rg', '--files', '--hidden', '-g', '!.git' }, { text = true })
            :wait()
        find_cache = vim.split(res.stdout or '', '\n', { trimempty = true })
    end
    return text == '' and find_cache or vim.fn.matchfuzzy(find_cache, text)
end
vim.o.findfunc = 'v:lua.native_find'
vim.api.nvim_create_autocmd('CmdlineLeave', {
    group = vim.api.nvim_create_augroup('native-find-cache', {}),
    callback = function() find_cache = nil end,
})

local grep_prompt = function()
    vim.ui.input({ prompt = 'Grep: ' }, function(pattern)
        if not pattern or pattern == '' then return end
        -- Shell-quote for 'grepprg', then escape what `:grep` itself expands
        local arg = vim.fn.escape(vim.fn.shellescape(pattern), '|%#')
        vim.cmd('silent grep! ' .. arg)
        vim.cmd.copen()
    end)
end

nmap_leader('fF', ':find ', 'Find file (:find)', { silent = false })
nmap_leader('fg', grep_prompt, 'Grep to quickfix')

-- Native lists ---------------------------------------------------------------
nmap_leader('s"', '<Cmd>registers<CR>', 'Registers')
nmap_leader('s/', 'q/', 'Search history')
nmap_leader('sa', '<Cmd>autocmd<CR>', 'Autocmds')
nmap_leader('sC', '<Cmd>command<CR>', 'Commands')
nmap_leader('sj', '<Cmd>jumps<CR>', 'Jumps')
nmap_leader('sl', '<Cmd>lopen<CR>', 'Location list')
nmap_leader('sm', '<Cmd>marks<CR>', 'Marks')
nmap_leader('sM', ':Man ', 'Man pages', { silent = false })
nmap_leader('sq', '<Cmd>copen<CR>', 'Quickfix list')

-- Sessions (mini.sessions) ---------------------------------------------------
-- Save the session you are in; otherwise ask for a name (default: this folder's)
local write_session = function()
    local ok, MiniSessions = pcall(require, 'mini.sessions')
    if not ok then return vim.notify('mini.sessions is not set up', vim.log.levels.WARN) end
    if vim.v.this_session ~= '' then return MiniSessions.write() end
    local default = vim.fs.basename(vim.fn.getcwd())
    vim.ui.input({ prompt = 'Session name: ', default = default }, function(name)
        if name and name ~= '' then MiniSessions.write(name) end
    end)
end
nmap_leader('ss', write_session, 'Write session')

-- Buffers --------------------------------------------------------------------
local new_scratch_buffer = function()
    vim.api.nvim_win_set_buf(0, vim.api.nvim_create_buf(true, true))
end

-- `<Leader><Tab>` / `<Leader><S-Tab>` cycle the tabline's files: 'plugin/ui/tabline.lua'
nmap_leader('bo', '<Cmd>%bdelete | edit# | bdelete#<CR>', 'Close other buffers')
nmap_leader('by', '<Cmd>%yank +<CR>', 'Yank buffer to clipboard')
nmap_leader('bs', new_scratch_buffer, 'New scratch buffer')

-- Windows and terminal -------------------------------------------------------
nmap('|', function()
    vim.cmd('vsplit')
    vim.cmd('normal! ^')
end, 'Split vertically')
nmap('<C-|>', '<Cmd>split<CR>', 'Split horizontally')
nmap_leader('ft', '<Cmd>terminal<CR>', 'Terminal (cwd)')
nmap('<C-:>', '<Cmd>terminal<CR>', 'Terminal (cwd)')

-- Move between and resize windows (and Ghostty splits)
local splits = function(fn_name)
    return function() require('smart-splits')[fn_name]() end
end
nmap('<C-h>', splits('move_cursor_left'), 'Window left')
nmap('<C-j>', splits('move_cursor_down'), 'Window down')
nmap('<C-k>', splits('move_cursor_up'), 'Window up')
nmap('<C-l>', splits('move_cursor_right'), 'Window right')
nmap('<M-h>', splits('resize_left'), 'Resize left')
nmap('<M-j>', splits('resize_down'), 'Resize down')
nmap('<M-k>', splits('resize_up'), 'Resize up')
nmap('<M-l>', splits('resize_right'), 'Resize right')

vim.keymap.set('n', '<leader>ww', '<C-W>p', { desc = 'Other Window', remap = true })
vim.keymap.set('n', '<leader>wq', '<C-W>c', { desc = 'Close Window', remap = true })
vim.keymap.set('n', '<leader>w-', '<C-W>s', { desc = 'Split Window Below', remap = true })
vim.keymap.set('n', '<leader>sh', '<C-W>s', { desc = 'Split Window Below', remap = true })
vim.keymap.set('n', '<leader>w|', '<C-W>v', { desc = 'Split Window Right', remap = true })
vim.keymap.set('n', '<leader>|', '<C-W>v', { desc = 'Split Window Right', remap = true })
vim.keymap.set('n', '<leader>`', '<C-W>v', { desc = 'Split Window Right', remap = true })
vim.keymap.set('n', '<leader>sv', '<C-W>v', { desc = 'Split Window Right', remap = true })
vim.keymap.set('n', '<leader>w=', '<C-w>=', { desc = 'Equalize window sizes' })

-- Tabs -----------------------------------------------------------------------
local open_file_in_tab = function()
    local prompt = { prompt = 'File to open in new tab: ', completion = 'file' }
    vim.ui.input(prompt, function(input)
        if input and input ~= '' then vim.cmd.tabnew(input) end
    end)
end

local duplicate_tab = function()
    local file = vim.fn.expand('%:p')
    if file == '' then return vim.cmd.tabnew() end
    vim.cmd.tabnew(file)
end

local close_tabs_right = function()
    for i = vim.fn.tabpagenr('$'), vim.fn.tabpagenr() + 1, -1 do
        vim.cmd(i .. 'tabclose')
    end
end

local close_tabs_left = function()
    for i = vim.fn.tabpagenr() - 1, 1, -1 do
        vim.cmd(i .. 'tabclose')
    end
end

nmap_leader('tn', '<Cmd>tabnew<CR>', 'New tab')
nmap_leader('td', duplicate_tab, 'Duplicate tab (current buffer)')
nmap_leader('tO', open_file_in_tab, 'Open file in new tab')
nmap_leader('tx', '<Cmd>tabclose<CR>', 'Close tab')
nmap_leader('to', '<Cmd>tabonly<CR>', 'Close other tabs')
nmap_leader('tr', close_tabs_right, 'Close tabs to the right')
nmap_leader('tL', close_tabs_left, 'Close tabs to the left')
nmap_leader('t]', '<Cmd>tabnext<CR>', 'Next tab')
nmap_leader('t[', '<Cmd>tabprevious<CR>', 'Previous tab')
nmap_leader('tf', '<Cmd>tabfirst<CR>', 'First tab')
nmap_leader('tl', '<Cmd>tablast<CR>', 'Last tab')
nmap_leader('tm', '<Cmd>tabmove<CR>', 'Move tab to last')
nmap_leader('t>', '<Cmd>tabmove +1<CR>', 'Move tab right')
nmap_leader('t<', '<Cmd>tabmove -1<CR>', 'Move tab left')

--------------------
-- toggles
--------------------
-- Toggles (`\`, next to 'mini.basics' option toggles) -------------------------
local toggle_conceal = function() vim.wo.conceallevel = vim.wo.conceallevel == 0 and 2 or 0 end
local last_showtabline = 2
local toggle_tabline = function()
    if vim.o.showtabline ~= 0 then last_showtabline = vim.o.showtabline end
    vim.o.showtabline = vim.o.showtabline == 0 and last_showtabline or 0
end

nmap([[\o]], toggle_conceal, "Toggle 'conceallevel'")
nmap([[\t]], toggle_tabline, 'Toggle tabline')

nmap_leader('ul', '<Cmd>LspInfo<CR>', 'LSP Info')

-- 'snacks.nvim': zen, scratch, notifications ---------------------------------
nmap_leader('uz', function() require('snacks').zen() end, 'Toggle zen mode')
nmap_leader('uZ', function() require('snacks').zen.zoom() end, 'Toggle zoom')
nmap_leader('us', function() require('snacks').scratch() end, 'Toggle scratch')
nmap_leader('uS', function() require('snacks').scratch.select() end, 'Select scratch')
nmap_leader('un', function() require('snacks').notifier.hide() end, 'Dismiss notifications')

-- `q` closes special windows -------------------------------------------------
-- Quickfix, help and read-only output. Buffer-local, so macro recording with
-- `q` keeps working in regular buffers.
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
    for _, m in ipairs(vim.api.nvim_buf_get_keymap(ev.buf, 'n')) do
        if m.lhs == 'q' then return end
    end
    map('n', 'q', close_window, 'Close window', { buffer = ev.buf, nowait = true })
end

-- `BufWinEnter` catches buffers whose 'buftype' is set after their filetype
vim.api.nvim_create_autocmd({ 'FileType', 'BufWinEnter' }, {
    group = vim.api.nvim_create_augroup('keymaps-q-close', {}),
    callback = map_q_close,
    desc = 'Map `q` to close special windows',
})

-- ============================================================================
-- MORE
-- ============================================================================
-- Group labels for which-key live in its spec in 'lua/plugins/ui.lua'.
-- Not mapped here on purpose:
-- - `<leader>w` is a which-key proxy group for `<C-w>` (see 'lua/plugins/ui.lua')
-- - `<leader>sr` (search and replace) is mapped with 'grug-far.nvim' in 'lua/plugins/coding.lua'
-- - Moving lines and selections: 'mini.move' on `<M-HJKL>` (see 'lua/plugins/main.lua');
-- `<M-S-Up/Down>` above remap to it

-- Explore
nmap_leader('e', '<Cmd>Lexplore<CR>', 'Explore (netrw)')

-- Search word under cursor without jumping away
nmap('*', '*``', 'Search word forward (stay)')
nmap('#', '#``', 'Search word backward (stay)')

-- Copy path (`<leader>fC`)
local copy_path = function(modifier, label)
    return function()
        local path = vim.fn.expand(modifier)
        vim.fn.setreg('+', path)
        vim.notify('Copied ' .. label .. ': ' .. path)
    end
end

nmap_leader('fCf', copy_path('%:p', 'full file path'), 'Copy full file path')
nmap_leader('fCn', copy_path('%:t', 'file name'), 'Copy file name')
nmap_leader('fCr', copy_path('%:.', 'relative file path'), 'Copy relative file path')

vim.keymap.set('n', '<leader>um', function()
    local gs = require('gitsigns')
    gs.toggle_word_diff()
end, { desc = 'Toggle inline git diff' })
vim.keymap.set('n', '<leader>ud', '<cmd>DBUI<cr>', { desc = 'Toggle DB UI' })
vim.keymap.set({ 'n', 'v' }, '<leader>ds', '<Plug>(DBUI_ExecuteQuery)', {
    desc = 'Execute SQL query',
})
vim.keymap.set(
    'n',
    '<leader>de',
    '<Plug>(DBUI_EditBindParameters)',
    { desc = 'Edit SQL bind parameters' }
)
vim.keymap.set('n', '<leader>dw', '<Plug>(DBUI_SaveQuery)', {
    desc = 'Save SQL query',
})
vim.keymap.set(
    'n',
    '<leader><space>',
    function() require('fff').find_files() end,
    { desc = 'Smart Find Files' }
)

vim.keymap.set('n', '<leader>/', function() require('fff').live_grep() end, { desc = 'Grep' })
vim.keymap.set(
    'n',
    '<leader>ff',
    function() require('fff').find_files() end,
    { desc = 'Find Files' }
)
vim.keymap.set(
    'n',
    '<leader>fz',
    function() require('fff').live_grep({ grep = { modes = { 'fuzzy', 'plain' } } }) end,
    { desc = 'Fuzzy Grep' }
)
vim.keymap.set(
    { 'n', 'x' },
    '<leader>fw',
    function() require('fff').live_grep_under_cursor() end,
    { desc = 'Grep Word' }
)

vim.keymap.set(
    'n',
    '<leader>fc',
    function() require('fff').find_files_in_dir(vim.fn.stdpath('config')) end,
    { desc = 'Find Config File' }
)

vim.keymap.set(
    'n',
    '<leader>fr',
    function() require('snacks').picker.recent() end,
    { desc = 'Recent Files' }
)

-- LSP diagnostic keymaps (always available). `[d`/`]d` (mini.bracketed) jump
vim.keymap.set('n', '<leader>xq', function()
    vim.diagnostic.setqflist()
    vim.cmd('copen')
end, { desc = 'Diagnostics to quickfix' })

vim.keymap.set(
    'n',
    '<leader>xl',
    vim.diagnostic.setloclist,
    { desc = 'Diagnostics to location list' }
)

vim.keymap.set(
    'n',
    '<leader>xp',
    '<Cmd>Pick diagnostic scope="current"<CR>',
    { desc = 'Pick diagnostics (buffer)' }
)

vim.keymap.set(
    'n',
    '<leader>xP',
    '<Cmd>Pick diagnostic scope="all"<CR>',
    { desc = 'Pick diagnostics (all)' }
)

local function toggle_line_diag()
    local diag = require('tiny-inline-diagnostic')
    -- Get diagnostic under cursor
    diag.get_diagnostic_under_cursor()
end

vim.keymap.set('n', '<leader>xL', toggle_line_diag, { desc = 'Line Diagnostics' })

-- A value as one table cell: lists joined, tables inline, `|` escaped
local function cell(v)
    if type(v) == 'table' then
        v = vim.islist(v) and table.concat(vim.tbl_map(tostring, v), ', ')
            or vim.inspect(v, { newline = ' ', indent = '' })
    end
    return (tostring(v):gsub('|', '\\|'))
end

local function send_to_scratch()
    local opts = { name = 'vim.pack', ft = 'markdown' }
    local win = require('snacks').scratch.open(opts)
    -- open() toggles: if this scratch was already showing, it just closed it
    if not win then
        return vim.schedule(function() require('snacks').scratch.open(opts) end)
    end
    local buf = win.buf

    local plugs = vim.pack.get(nil, { info = false })
    table.sort(plugs, function(a, b) return a.spec.name:lower() < b.spec.name:lower() end)

    local lines =
        { '', ('# vim.pack plugins (%d) · %s'):format(#plugs, os.date('%Y-%m-%d %H:%M')), '' }
    -- Overview first: one row per plugin
    vim.list_extend(lines, { '| Plugin | Active | Lazy | Revision |', '| --- | --- | --- | --- |' })
    for _, p in ipairs(plugs) do
        local pm = (p.spec.data or {}).packman or {}
        lines[#lines + 1] = ('| %s | %s | %s | %s |'):format(
            p.spec.name,
            p.active and 'yes' or 'no',
            pm.lazy == nil and '-' or (pm.lazy and 'yes' or 'no'),
            p.rev and p.rev:sub(1, 7) or '-'
        )
    end

    -- Then each plugin: what vim.pack knows, then how packman handles it
    local order = {
        'lazy',
        'priority',
        'event',
        'ft',
        'cmd',
        'keys',
        'with',
        'module',
        'dependencies',
        'main',
        'opts',
        'config',
        'init',
        'build',
        'cond',
        'modules',
        'source',
    }
    for _, p in ipairs(plugs) do
        local rows = {
            { 'src', p.spec.src },
            { 'version', p.spec.version or 'default branch' },
            { 'rev', p.rev },
            { 'active', p.active },
            { 'path', vim.fn.fnamemodify(p.path, ':~') },
        }
        local pm = (p.spec.data or {}).packman
        for _, key in ipairs(order) do
            local v = pm and pm[key]
            -- Empty lists say nothing; leave them out
            if v ~= nil and not (type(v) == 'table' and vim.tbl_isempty(v)) then
                rows[#rows + 1] = { key, key == 'source' and vim.fn.fnamemodify(v, ':~') or v }
            end
        end
        vim.list_extend(
            lines,
            { '', '## ' .. p.spec.name, '', '| Property | Value |', '| --- | --- |' }
        )
        for _, r in ipairs(rows) do
            lines[#lines + 1] = ('| %s | %s |'):format(r[1], cell(r[2]))
        end
        if not pm then lines[#lines + 1] = '| packman | not in your config (lockfile only) |' end
    end
    -- An empty line at the end, matching the one at the top
    lines[#lines + 1] = ''

    -- Replace what was there: one current snapshot
    vim.api.nvim_buf_set_lines(buf, 0, -1, false, lines)
    -- Save now: snacks only writes a scratch when its buffer is hidden
    vim.api.nvim_buf_call(buf, function() vim.cmd('silent write') end)
end
--Packman specific
vim.keymap.set('n', '<leader>pp', send_to_scratch, { desc = 'Print Plugin vim.pack' })

--Narrowing Or direct function calls
map('v', 'gz', function() require('narrowing').narrow() end, 'Narrow selection')

map('n', 'gZ', function() require('narrowing').narrow_fold() end, 'Narrow fold')

-- Narrow to a line range typed as "start,end" (prefilled with the current line)
local narrow_lines = function()
    local cur = vim.fn.line('.')
    vim.ui.input(
        { prompt = 'Narrow lines (start,end): ', default = cur .. ',' .. cur },
        function(input)
            if not input or input == '' then return end
            local first, last = input:match('^%s*(%d+)%s*[,%s]%s*(%d+)%s*$')
            if not first then
                return vim.notify('Narrow: type two line numbers, e.g. 10,25', vim.log.levels.WARN)
            end
            first, last = tonumber(first), tonumber(last)
            if first > last then
                first, last = last, first
            end
            first, last = math.max(1, first), math.min(vim.api.nvim_buf_line_count(0), last)
            require('narrowing') -- loads the plugin, and its :Narrowing command, if it is not yet
            vim.cmd(('%d,%dNarrowing'):format(first, last))
        end
    )
end
map('n', 'gz', narrow_lines, 'Narrow to lines (start,end)')
--End-of-file--
