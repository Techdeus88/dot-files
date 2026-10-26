-- ============================================================================
-- AUTOCMDS
-- ============================================================================
local augroup = vim.api.nvim_create_augroup('UserConfig', {})
local function Augroup(name)
    return vim.api.nvim_create_augroup('techdeus.' .. name, { clear = true })
end

-- Snacks dashboard links Header to `Title` and Icon/Desc to `Special`, which
-- many themesw (e.g. gore) color identically. Re-applied since a colorscheme
-- change clears them.
local function dashboard_hl()
    vim.api.nvim_set_hl(0, 'SnacksDashboardHeader', { link = 'Special' })
    vim.api.nvim_set_hl(0, 'SnacksDashboardIcon', { link = 'Special' })
    vim.api.nvim_set_hl(0, 'SnacksDashboardDesc', { link = 'Normal' }) -- or { fg = '#E8DED0' }
    vim.api.nvim_set_hl(0, 'SnacksDashboardSpecial', { link = 'Number' })
end
dashboard_hl()

vim.api.nvim_create_autocmd('ColorScheme', {
    group = Augroup('dashboard_hl'),
    callback = dashboard_hl,
})

-- mini.cursorword underlines every match of the word under the cursor, so
-- the selected dashboard item also underlines the footer text
vim.api.nvim_create_autocmd('FileType', {
    group = augroup,
    pattern = 'snacks_dashboard',
    callback = function() vim.b.minicursorword_disable = true end,
})

-- Set filetype-specific settings
vim.api.nvim_create_autocmd('FileType', {
    group = augroup,
    pattern = { 'javascript', 'typescript', 'json', 'html', 'css' },
    callback = function()
        vim.opt_local.tabstop = 2
        vim.opt_local.shiftwidth = 2
    end,
})

vim.api.nvim_create_autocmd({ 'FocusGained', 'TermClose', 'TermLeave' }, {
    group = Augroup('checktime'),
    callback = function()
        if vim.o.buftype ~= 'nofile' then vim.cmd('checktime') end
    end,
})

vim.api.nvim_create_autocmd('FileType', {
    group = augroup,
    pattern = 'dir', -- The new filetype for the native directory viewer
    callback = function() vim.keymap.set('n', '<Esc>', ':bd<CR>', { buffer = true, silent = true }) end,
})

vim.api.nvim_create_autocmd('BufFilePost', {
    group = augroup,
    pattern = 'claude-code*',
    callback = function(ev) vim.bo[ev.buf].filetype = 'claude-code' end,
})

-- netrw's built-in `%` opens new files in the netrw window instead of
-- respecting `netrw_browse_split`. Override it to open in the previous window.
vim.api.nvim_create_autocmd('FileType', {
    group = augroup,
    pattern = 'netrw',
    callback = function()
        vim.keymap.set('n', '%', function()
            local fname = vim.fn.input('Enter filename: ')
            if fname == '' then return end

            local dir = vim.b.netrw_curdir or vim.fn.getcwd()
            local path = dir .. '/' .. fname

            if vim.fn.filereadable(path) == 1 or vim.fn.isdirectory(path) == 1 then
                vim.notify('Already exists: ' .. fname, vim.log.levels.WARN)
                return
            end

            if fname:match('/$') then
                vim.fn.mkdir(path, 'p')
                vim.cmd('edit')
            else
                local f = io.open(path, 'w')
                if not f then
                    vim.notify('Failed to create: ' .. fname, vim.log.levels.ERROR)
                    return
                end
                f:close()

                local escaped = vim.fn.fnameescape(path)
                if vim.fn.winnr('#') == 0 then
                    vim.cmd('edit ' .. escaped)
                else
                    vim.cmd('wincmd p')
                    vim.cmd('edit ' .. escaped)
                end
            end
        end, {
            buffer = true,
            silent = true,
            noremap = true,
            desc = 'Create file in previous window',
        })
    end,
})

-- Resize splits when the window is resized
vim.api.nvim_create_autocmd({ 'VimResized' }, {
    group = Augroup('resize_splits'),
    callback = function()
        local current_tab = vim.fn.tabpagenr()
        vim.cmd('tabdo wincmd =')
        vim.cmd('tabnext ' .. current_tab)
    end,
})

-- Auto create dir when saving a file, in case some intermediate directory
-- does not exist
vim.api.nvim_create_autocmd({ 'BufWritePre' }, {
    group = Augroup('auto_create_dir'),
    callback = function(event)
        if event.match:match('^%w%w+:[\\/][\\/]') then return end
        local file = vim.uv.fs_realpath(event.match) or event.match
        vim.fn.mkdir(vim.fn.fnamemodify(file, ':p:h'), 'p')
    end,
})

-- Custom save message (replaces native "written" output)
local format_size = function(bytes)
    if bytes < 1024 then return bytes .. 'B' end
    local units, i = { 'KB', 'MB', 'GB' }, 0
    repeat
        bytes, i = bytes / 1024, i + 1
    until bytes < 1024 or i == #units
    return ('%.1f%s'):format(bytes, units[i])
end

vim.api.nvim_create_autocmd('BufWritePost', {
    group = augroup,
    callback = function(ev)
        local path = vim.api.nvim_buf_get_name(ev.buf)
        -- local name = vim.fn.fnamemodify(path, ':~:.')
        local name = vim.fn.fnamemodify(path, ':t')
        local lines = vim.api.nvim_buf_line_count(ev.buf)
        local size = format_size(math.max(vim.fn.getfsize(path), 0))
        vim.api.nvim_echo({
            { 'Saved: ' .. name .. ' | ' .. os.date('%H:%M:%S') .. '\n', 'DiagnosticOk' },
            {
                ('%d %s | %s filesize'):format(lines, lines == 1 and 'line' or 'lines', size),
                'Comment',
            },
        }, false, {})
    end,
})

-- Config.new_autocmd('TextYankPost', '*', function() vim.hl.hl_op() end)

local statusline_redraw_pending = false
vim.api.nvim_create_autocmd(
    { 'LspAttach', 'LspDetach', 'DiagnosticChanged', 'BufEnter', 'DirChanged', 'WinEnter' },
    {
        group = augroup,
        desc = 'Redraw the statusline',
        callback = function(ev)
            -- The last real window: the statusline keeps describing it while a float has focus
            if ev.event == 'WinEnter' or ev.event == 'BufEnter' then
                local win = vim.api.nvim_get_current_win()
                if vim.api.nvim_win_get_config(win).relative == '' then Config.sl_win = win end
            end
            if statusline_redraw_pending then return end
            statusline_redraw_pending = true
            vim.schedule(function()
                statusline_redraw_pending = false
                vim.cmd('redrawstatus')
            end)
        end,
    }
)

vim.api.nvim_create_user_command('LspInfo', function()
    local buf = vim.api.nvim_get_current_buf()
    local filetype = vim.bo[buf].filetype
    local Linters = Config.linting
    local Formatters = Config.formatting

    -- 1. Gather Native LSPs
    local clients = vim.lsp.get_clients({ bufnr = buf })

    -- 2. Gather Native External Tools (Formatprg & Makeprg)
    local formatters = Formatters.list_formatters(0)
    local linters = Linters.list_linters(0)
    local f_names = {}
    local l_names = {}

    for id, f in ipairs(formatters) do
        local label = f.name .. string.format(' [ID: %d]', id)
        table.insert(f_names, label .. (f.available and '' or ' (unavailable)'))
    end

    for id, l in ipairs(linters) do
        local label = l.name .. string.format(' [ID: %d]', id)
        table.insert(l_names, label .. (l.available and '' or ' (unavailable)'))
    end

    local active_formatters = table.concat(f_names, ', ')
    local active_linters = table.concat(l_names, ', ')
    -- local native_formatter = vim.bo[buf].formatprg ~= '' and vim.bo[buf].formatprg or 'None (Using LSP)'
    -- local native_linter = vim.bo[buf].makeprg ~= '' and vim.bo[buf].makeprg or 'None (Using LSP)'

    -- 3. Draw a clean, scannable UI right in the command line
    print('========================================')
    print(string.format(' LSP & Tooling Status [Filetype: %s]', filetype))
    print('========================================')

    -- Render Active Language Servers
    print('\n   Active LSP Clients:')
    if #clients == 0 then
        print('  ↳ None attached.')
    else
        for _, client in ipairs(clients) do
            print(string.format('  • %s [ID: %d]', client.name, client.id))
            -- print('    config')
            -- print(string.format('      %s', vim.inspect(client.config)))
        end
    end

    -- Render Native Standalone Linters & Formatters
    print('\n   Standalone Formatters:')
    print(string.format('  • %s', active_formatters))

    print('\n   Standalone Linters:')
    print(string.format('  • %s', active_linters))
    print('========================================')
end, {})

---@type table<number, {token:lsp.ProgressToken, msg:string, done:boolean}[]>
local progress = vim.defaulttable()
vim.api.nvim_create_autocmd('LspProgress', {
    ---@param ev {data: {client_id: integer, params: lsp.ProgressParams}}
    callback = function(ev)
        local client = vim.lsp.get_client_by_id(ev.data.client_id)
        local value = ev.data.params.value
        if not client or type(value) ~= 'table' then return end
        local p = progress[client.id]

        for i = 1, #p + 1 do
            if i == #p + 1 or p[i].token == ev.data.params.token then
                p[i] = {
                    token = ev.data.params.token,
                    msg = ('[%3d%%] %s%s'):format(
                        value.kind == 'end' and 100 or value.percentage or 100,
                        value.title or '',
                        value.message and (' **%s**'):format(value.message) or ''
                    ),
                    done = value.kind == 'end',
                }
                break
            end
        end

        local msg = {} ---@type string[]
        progress[client.id] = vim.tbl_filter(
            function(v) return table.insert(msg, v.msg) or not v.done end,
            p
        )

        local spinner = { '⠋', '⠙', '⠹', '⠸', '⠼', '⠴', '⠦', '⠧', '⠇', '⠏' }
        vim.notify(table.concat(msg, '\n'), 'info', {
            id = 'lsp_progress',
            title = client.name,
            opts = function(notif)
                notif.icon = #progress[client.id] == 0 and ' '
                    or spinner[math.floor(vim.uv.hrtime() / (1e6 * 80)) % #spinner + 1]
            end,
        })
    end,
})

--End-of-file--
