-- ============================================================================
-- USER INTERFACES(UI): Statusline, Tabline, Terminal
-- ============================================================================

local ui = {}

-- ============================================================================
-- FLOATING TERMINAL
-- ============================================================================

-- terminal
ui.terminal_state = {
    buf = nil,
    win = nil,
    is_open = false,
}

-- Function to explicitly close the terminal
function ui.CloseFloatingTerminal()
    if
        ui.terminal_state.is_open
        and vim.api.nvim_win_is_valid(ui.terminal_state.win)
    then
        vim.api.nvim_win_close(ui.terminal_state.win, false)
        ui.terminal_state.is_open = false
    end
end

function ui.FloatingTerminal()
    -- If terminal is already open, close it (toggle behavior)
    if
        ui.terminal_state.is_open
        and vim.api.nvim_win_is_valid(ui.terminal_state.win)
    then
        vim.api.nvim_win_close(ui.terminal_state.win, false)
        ui.terminal_state.is_open = false
        return
    end

    -- Create buffer if it doesn't exist or is invalid
    if
        not ui.terminal_state.buf
        or not vim.api.nvim_buf_is_valid(ui.terminal_state.buf)
    then
        ui.terminal_state.buf = vim.api.nvim_create_buf(false, true)
        -- Set buffer options for better terminal experience
        vim.bo[ui.terminal_state.buf].bufhidden = 'hide'
        -- Buffer-local so `<Esc>` keeps working in other terminals
        vim.keymap.set('t', '<Esc>', ui.CloseFloatingTerminal, {
            buffer = ui.terminal_state.buf,
            silent = true,
            desc = 'Close floating terminal',
        })
    end

    -- Calculate window dimensions
    local width = math.floor(vim.o.columns * 0.8)
    local height = math.floor(vim.o.lines * 0.8)
    local row = math.floor((vim.o.lines - height) / 2)
    local col = math.floor((vim.o.columns - width) / 2)

    -- Create the floating window
    ui.terminal_state.win = vim.api.nvim_open_win(ui.terminal_state.buf, true, {
        relative = 'editor',
        width = width,
        height = height,
        row = row,
        col = col,
        style = 'minimal',
        border = 'rounded',
    })

    -- Set transparency for the floating window
    vim.wo[ui.terminal_state.win].winblend = 0
    vim.wo[ui.terminal_state.win].winhighlight =
        'Normal:FloatingTermNormal,FloatBorder:FloatingTermBorder'

    -- Define highlight groups for transparency
    vim.api.nvim_set_hl(0, 'FloatingTermNormal', { bg = 'none' })
    vim.api.nvim_set_hl(0, 'FloatingTermBorder', { bg = 'none' })

    -- Start terminal if not already running
    local has_terminal = false
    local lines = vim.api.nvim_buf_get_lines(ui.terminal_state.buf, 0, -1, false)
    for _, line in ipairs(lines) do
        if line ~= '' then
            has_terminal = true
            break
        end
    end

    if not has_terminal then vim.fn.jobstart(vim.o.shell, { term = true }) end

    ui.terminal_state.is_open = true
    vim.cmd('startinsert')

    -- Set up auto-close on buffer leave
    vim.api.nvim_create_autocmd('BufLeave', {
        buffer = ui.terminal_state.buf,
        callback = function()
            if
                ui.terminal_state.is_open
                and vim.api.nvim_win_is_valid(ui.terminal_state.win)
            then
                vim.api.nvim_win_close(ui.terminal_state.win, false)
                ui.terminal_state.is_open = false
            end
        end,
        once = true,
    })
end

-- Some terminals send `<C-_>` for `<C-/>`
for _, lhs in ipairs({ '<C-/>', '<C-_>' }) do
    vim.keymap.set(
        { 'n', 't' },
        lhs,
        ui.FloatingTerminal,
        { silent = true, desc = 'Toggle floating terminal' }
    )
end

-- ============================================================================
-- TABS
-- ============================================================================

-- Tab display settings
vim.opt.showtabline = 1 -- Always show tabline (0=never, 1=when multiple tabs, 2=always)
vim.opt.tabline = '' -- Use default tabline (empty string uses built-in)

-- Alternative navigation (more intuitive)
vim.keymap.set('n', '<leader>tn', '<Cmd>tabnew<CR>', { desc = 'New tab' })
vim.keymap.set('n', '<leader>tx', '<Cmd>tabclose<CR>', { desc = 'Close tab' })

-- Tab moving
vim.keymap.set('n', '<leader>tm', '<Cmd>tabmove<CR>', { desc = 'Move tab to last' })
vim.keymap.set('n', '<leader>t>', '<Cmd>tabmove +1<CR>', { desc = 'Move tab right' })
vim.keymap.set('n', '<leader>t<', '<Cmd>tabmove -1<CR>', { desc = 'Move tab left' })

-- Function to open file in new tab
function ui.open_file_in_tab()
    vim.ui.input(
        { prompt = 'File to open in new tab: ', completion = 'file' },
        function(input)
            if input and input ~= '' then vim.cmd('tabnew ' .. input) end
        end
    )
end

-- Function to duplicate current tab
function ui.duplicate_tab()
    local current_file = vim.fn.expand('%:p')
    if current_file ~= '' then
        vim.cmd('tabnew ' .. current_file)
    else
        vim.cmd('tabnew')
    end
end

-- Function to close tabs to the right
function ui.close_tabs_right()
    local current_tab = vim.fn.tabpagenr()
    local last_tab = vim.fn.tabpagenr('$')

    for i = last_tab, current_tab + 1, -1 do
        vim.cmd(i .. 'tabclose')
    end
end

-- Function to close tabs to the left
function ui.close_tabs_left()
    local current_tab = vim.fn.tabpagenr()

    for i = current_tab - 1, 1, -1 do
        vim.cmd(i .. 'tabclose')
    end
end

-- Enhanced keybindings
vim.keymap.set(
    'n',
    '<leader>tO',
    ui.open_file_in_tab,
    { desc = 'Open file in new tab' }
)
vim.keymap.set(
    'n',
    '<leader>td',
    ui.duplicate_tab,
    { desc = 'Duplicate current tab' }
)
vim.keymap.set(
    'n',
    '<leader>tr',
    ui.close_tabs_right,
    { desc = 'Close tabs to the right' }
)
vim.keymap.set(
    'n',
    '<leader>tL',
    ui.close_tabs_left,
    { desc = 'Close tabs to the left' }
)

-- Close the tab if this is its only window (and not the last tab), otherwise
-- delete the buffer with 'mini.bufremove' to keep the window layout
local function smart_close_buffer()
    local is_normal = function(win)
        return vim.api.nvim_win_get_config(win).relative == ''
    end
    local wins = vim.tbl_filter(is_normal, vim.api.nvim_tabpage_list_wins(0))
    if #wins == 1 and vim.fn.tabpagenr('$') > 1 then
        vim.cmd('tabclose')
    else
        require('mini.bufremove').delete()
    end
end
vim.keymap.set(
    'n',
    '<leader>bd',
    smart_close_buffer,
    { desc = 'Smart close buffer/tab' }
)

-- ============================================================================
-- STATUSLINE
-- ============================================================================
-- Git branch per buffer, read straight from the repo's HEAD file (no git process).
-- Cached per git dir and refreshed by a directory watcher when HEAD changes.
local git_heads = {} -- git dir -> { head = string, watcher = uv_fs_event_t }

-- Branch name from HEAD, or the short hash when detached
local function read_head(git_dir)
    local f = io.open(git_dir .. '/HEAD', 'r')
    if not f then return '' end
    local content = f:read('*l') or ''
    f:close()
    return content:match('^ref: refs/heads/(.+)$') or content:sub(1, 7)
end

-- `.git` is a directory in normal repos and a "gitdir: <path>" file in worktrees/submodules
local function find_git_dir(buf)
    if vim.bo[buf].buftype ~= '' or vim.api.nvim_buf_get_name(buf) == '' then
        return nil
    end
    local root = vim.fs.root(buf, '.git')
    if not root then return nil end
    local dot_git = root .. '/.git'
    if vim.fn.isdirectory(dot_git) == 1 then return dot_git end
    local f = io.open(dot_git, 'r')
    if not f then return nil end
    local dir = (f:read('*l') or ''):match('^gitdir: (.+)$')
    f:close()
    if not dir then return nil end
    if not dir:match('^/') then dir = root .. '/' .. dir end
    return vim.fs.normalize(dir)
end

-- Git replaces HEAD via a rename of HEAD.lock, so watch the directory, not the file
local function track(git_dir)
    local entry = { head = read_head(git_dir) }
    entry.watcher = vim.uv.new_fs_event()
    if entry.watcher then
        entry.watcher:start(git_dir, {}, function(err, filename)
            if err or filename ~= 'HEAD' then return end
            vim.schedule(function()
                entry.head = read_head(git_dir)
                vim.cmd('redrawstatus')
            end)
        end)
    end
    git_heads[git_dir] = entry
    return entry
end

local function git_branch()
    -- `false` caches "not a repo" so the lookup runs once per buffer
    local git_dir = vim.b.git_dir
    if git_dir == nil then
        git_dir = find_git_dir(0) or false
        vim.b.git_dir = git_dir
    end
    if not git_dir then return '' end
    local head = (git_heads[git_dir] or track(git_dir)).head
    if head == '' then return '' end
    return ' \u{e725} ' .. head -- nf-dev-git_branch
end

-- A renamed buffer (`:saveas`, `:file`) may now live in another repo
vim.api.nvim_create_autocmd('BufFilePost', {
    callback = function(ev) vim.b[ev.buf].git_dir = nil end,
    desc = 'Re-resolve Git dir after rename',
})

-- File type with Nerd Font icon
local function file_type()
    local ft = vim.bo.filetype
    local icons = {
        lua = '\u{e620} ', -- nf-dev-lua
        python = '\u{e73c} ', -- nf-dev-python
        javascript = '\u{e74e} ', -- nf-dev-javascript
        typescript = '\u{e628} ', -- nf-dev-typescript
        javascriptreact = '\u{e7ba} ',
        typescriptreact = '\u{e7ba} ',
        html = '\u{e736} ', -- nf-dev-html5
        css = '\u{e749} ', -- nf-dev-css3
        scss = '\u{e749} ',
        json = '\u{e60b} ', -- nf-dev-json
        markdown = '\u{e73e} ', -- nf-dev-markdown
        vim = '\u{e62b} ', -- nf-dev-vim
        sh = '\u{f489} ', -- nf-oct-terminal
        bash = '\u{f489} ',
        zsh = '\u{f489} ',
        rust = '\u{e7a8} ', -- nf-dev-rust
        go = '\u{e724} ', -- nf-dev-go
        c = '\u{e61e} ', -- nf-dev-c
        cpp = '\u{e61d} ', -- nf-dev-cplusplus
        java = '\u{e738} ', -- nf-dev-java
        php = '\u{e73d} ', -- nf-dev-php
        ruby = '\u{e739} ', -- nf-dev-ruby
        swift = '\u{e755} ', -- nf-dev-swift
        kotlin = '\u{e634} ',
        dart = '\u{e798} ',
        elixir = '\u{e62d} ',
        haskell = '\u{e777} ',
        sql = '\u{e706} ',
        yaml = '\u{f481} ',
        toml = '\u{e615} ',
        xml = '\u{f05c} ',
        dockerfile = '\u{f308} ', -- nf-linux-docker
        gitcommit = '\u{f418} ', -- nf-oct-git_commit
        gitconfig = '\u{f1d3} ', -- nf-fa-git
        vue = '\u{fd42} ', -- nf-md-vuejs
        svelte = '\u{e697} ',
        astro = '\u{e628} ',
    }

    if ft == '' then
        return ' \u{f15b} ' -- nf-fa-file_o
    end

    return (icons[ft] or (' \u{f15b} ' .. ft))
end

-- Buffer state flags with Nerd Font icons. Each flag owns only its leading space
-- so the next segment (branch or divider) provides the trailing one.
local function file_flags()
    local flags = ''
    if vim.bo.modified then
        flags = flags .. ' \u{f111}' -- nf-fa-circle
    end
    if vim.bo.readonly or not vim.bo.modifiable then
        flags = flags .. ' \u{f023}' -- nf-fa-lock
    end
    return flags
end

-- File size with Nerd Font icon
local function file_size()
    local size = vim.fn.getfsize(vim.fn.expand('%'))
    if size < 0 then return '' end

    local size_str
    if size < 1024 then
        size_str = size .. 'B'
    elseif size < 1024 * 1024 then
        size_str = string.format('%.1fK', size / 1024)
    else
        size_str = string.format('%.1fM', size / 1024 / 1024)
    end

    return ' \u{f016} ' .. size_str .. ' ' -- nf-fa-file_o
end

-- Mode indicators with Nerd Font icons
local function mode_icon()
    local mode = vim.fn.mode()
    local modes = {
        n = ' \u{f040} NORMAL', -- nf-fa-pencil
        i = ' \u{f303} INSERT', -- nf-linux-vim
        v = ' \u{f06e} VISUAL', -- nf-fa-eye
        V = ' \u{f06e} V-LINE',
        ['\22'] = ' \u{f06e} V-BLOCK', -- Ctrl-V
        c = ' \u{f120} COMMAND', -- nf-fa-terminal
        s = ' \u{f0c5} SELECT', -- nf-fa-files_o
        S = ' \u{f0c5} S-LINE',
        ['\19'] = ' \u{f0c5} S-BLOCK', -- Ctrl-S
        R = ' \u{f044} REPLACE', -- nf-fa-edit
        r = ' \u{f044} REPLACE',
        ['!'] = ' \u{f489} SHELL', -- nf-oct-terminal
        t = ' \u{f120} TERMINAL', -- nf-fa-terminal
    }
    return modes[mode] or (' \u{f059} ' .. mode:upper()) -- nf-fa-question_circle
end

-- Working directory with `~` for home. Marks window/tab-local dirs (`:lcd`/`:tcd`).
local function cwd_status()
    local path = vim.fn.fnamemodify(vim.fn.getcwd(), ':~')
    if #path > 40 then path = vim.fn.pathshorten(path) end
    local scope = vim.fn.haslocaldir() == 1 and ' [win]'
        or (vim.fn.haslocaldir(-1) == 1 and ' [tab]' or '')
    return ' \u{f07c} ' .. path .. scope -- nf-fa-folder_open
end

local function lsp_status()
    local clients = vim.lsp.get_clients({ bufnr = 0 })
    if #clients == 0 then return 'no lsp' end
    local names = {}
    for _, client in ipairs(clients) do
        local name = client.name
        if client:supports_method('textDocument/formatting') then
            name = name .. '*'
        end
        table.insert(names, name)
    end
    return table.concat(names, ', ')
end

local function diagnostic_status()
    local counts = vim.diagnostic.count(0)
    local errors = counts[vim.diagnostic.severity.ERROR] or 0
    local warnings = counts[vim.diagnostic.severity.WARN] or 0
    if errors == 0 and warnings == 0 then return '' end
    return string.format('E:%d W:%d', errors, warnings)
end

local function formatter_status()
    local formatting = Config.formatting
    if not formatting then return 'no formatters' end

    local formatters = formatting.list_formatters(0)

    local names = {}
    for _, f in ipairs(formatters) do
        local label = f.name
        if f.type == 'lsp' then label = label .. ' (lsp)' end
        table.insert(names, label .. (f.available and '' or ' (unavailable)'))
    end
    return #names > 0 and table.concat(names, ', ') or 'no formatters'
end

local function linter_status()
    local linting = Config.linting
    if not linting then return 'no linters' end

    local linters = linting.list_linters(0)
    local names = {}
    for _, l in ipairs(linters) do
        table.insert(names, l.name .. (l.available and '' or ' (unavailable)'))
    end
    return #names > 0 and table.concat(names, ', ') or 'no linters'
end

_G.mode_icon = mode_icon
_G.git_branch = git_branch
_G.file_type = file_type
_G.file_size = file_size
_G.file_flags = file_flags
_G.cwd_status = cwd_status
_G.lsp_status = lsp_status
_G.formatter_status = formatter_status
_G.linter_status = linter_status
_G.diagnostic_status = diagnostic_status

vim.cmd([[
  highlight StatusLineBold gui=bold cterm=bold
]])

-- Function to change statusline based on window focus
local function setup_dynamic_statusline()
    vim.api.nvim_create_autocmd({ 'WinEnter', 'BufEnter' }, {
        callback = function()
            vim.opt_local.statusline = table.concat({
                '  ',
                '%#StatusLineBold#',
                '%{v:lua.mode_icon()}',
                '%#StatusLine#',
                ' \u{e0b1}%{v:lua.cwd_status()}',
                ' \u{e0b1} %f', -- nf-pl-left_hard_divider
                '%{v:lua.file_flags()}',
                '%{v:lua.git_branch()}',
                ' \u{e0b1} ', -- nf-pl-left_hard_divider
                '%{v:lua.file_type()}',
                '\u{e0b1} ', -- nf-pl-left_hard_divider
                '%{v:lua.file_size()}',
                '%=', -- Right-align everything after this
                '%{%v:lua.lsp_status()%} ',
                '%{%v:lua.formatter_status()%} ',
                '%{%v:lua.linter_status()%} ',
                '%{%v:lua.diagnostic_status()%} ',
                ' \u{f017} %l:%c  %P ', -- nf-fa-clock_o for line/col
            })
        end,
    })
    vim.api.nvim_set_hl(0, 'StatusLineBold', { bold = true })

    vim.api.nvim_create_autocmd({ 'WinLeave', 'BufLeave' }, {
        callback = function()
            vim.opt_local.statusline =
                ' %{v:lua.cwd_status()} \u{e0b1} %f%{v:lua.file_flags()} \u{e0b1} %{v:lua.file_type()} %=  %l:%c   %P '
        end,
    })
end

setup_dynamic_statusline()

Config.ui = ui
