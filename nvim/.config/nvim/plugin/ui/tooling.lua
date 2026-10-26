-- ============================================================================
-- TOOLING PICKER
-- ============================================================================
-- Snacks picker listing LSPs, linters and formatters, either for the current
-- buffer or for all configured filetypes. Toggling only lasts for the session.
--
--   <CR>   Toggle selected item(s) (or the current one)
--   <C-e>  Switch scope: buffer <-> all
--
-- Backed by `Config.lsp`, `Config.linting` and `Config.formatting` from
-- 'plugin/langs/'.

Config.ui.tooling = {}

local KINDS = {
    lsp = { label = 'LSP', icon = ' ', hl = 'Function', order = 1 },
    linter = { label = 'Linter', icon = ' ', hl = 'DiagnosticWarn', order = 2 },
    formatter = { label = 'Formatter', icon = '󰉼 ', hl = 'Special', order = 3 },
}

--- @param kind string
local function module_for(kind)
    return ({ lsp = Config.lsp, linter = Config.linting, formatter = Config.formatting })[kind]
end

--- @param map table<string, table>
--- @return table[]
local function sorted_values(map)
    local list = vim.tbl_values(map)
    table.sort(list, function(a, b) return a.name < b.name end)
    return list
end

--- @param scope 'buffer'|'all'
--- @param bufnr integer
--- @return table[]
local function lsp_items(scope, bufnr)
    local by_name = {}
    local add = function(name, config)
        if by_name[name] then return end
        local cmd = config and config.cmd
        local exe = type(cmd) == 'table' and cmd[1] or nil
        by_name[name] = {
            name = name,
            filetypes = config and config.filetypes or {},
            cmd = type(cmd) == 'table' and table.concat(cmd, ' ') or (cmd and '<function>'),
            available = exe == nil or vim.fn.executable(exe) == 1,
        }
    end

    local ft = vim.bo[bufnr].filetype
    local filter = scope == 'buffer' and { filetype = ft } or nil
    local ok, configs = pcall(vim.lsp.get_configs, filter)
    if scope == 'buffer' and ft == '' then configs = {} end
    for _, config in ipairs(ok and configs or {}) do
        add(config.name, config)
    end

    local clients = vim.lsp.get_clients(scope == 'buffer' and { bufnr = bufnr } or nil)
    for _, client in ipairs(clients) do
        add(client.name, client.config)
    end
    -- Buffer-enabled overrides for configs that don't match the filetype
    if scope == 'buffer' then
        for name, enabled in pairs(Config.lsp.buf_overrides(bufnr)) do
            if enabled then
                local has_config, config = pcall(function() return vim.lsp.config[name] end)
                add(name, has_config and config or nil)
            end
        end
    end

    local items = sorted_values(by_name)
    for _, item in ipairs(items) do
        local running = vim.lsp.get_clients({ name = item.name })
        local attached = vim.lsp.get_clients({ name = item.name, bufnr = bufnr })
        item.status = (#attached > 0 and 'attached')
            or (#running > 0 and 'running')
            or (not item.available and 'not installed')
            or nil
    end
    return items
end

--- @param scope 'buffer'|'all'
--- @param bufnr integer
--- @return table[]
local function linter_items(scope, bufnr)
    if scope == 'buffer' then
        local items = {}
        for _, l in ipairs(Config.linting.list_linters(bufnr, { all = true })) do
            table.insert(items, {
                name = l.name,
                cmd = l.exe,
                filetypes = { vim.bo[bufnr].filetype },
                available = l.available,
                status = not l.available and 'not installed' or nil,
            })
        end
        return items
    end

    local by_name = {}
    for ft in vim.spairs(Config.linting.linters_by_ft) do
        for _, l in ipairs(Config.linting.list_linters(ft, { all = true })) do
            by_name[l.name] = by_name[l.name]
                or { name = l.name, cmd = l.exe, filetypes = {}, available = l.available }
            table.insert(by_name[l.name].filetypes, ft)
        end
    end
    local items = sorted_values(by_name)
    for _, item in ipairs(items) do
        item.status = not item.available and 'not installed' or nil
    end
    return items
end

--- @param scope 'buffer'|'all'
--- @param bufnr integer
--- @return table[]
local function formatter_items(scope, bufnr)
    if scope == 'buffer' then
        local items = {}
        for _, f in ipairs(Config.formatting.list_all_formatters(bufnr)) do
            table.insert(items, {
                name = f.name,
                cmd = f.cmd,
                filetypes = { vim.bo[bufnr].filetype },
                available = f.available,
                source = f.type,
                status = (not f.available and 'not installed') or (f.active and 'active') or nil,
            })
        end
        return items
    end

    local by_name = {}
    for ft in vim.spairs(Config.formatting.formatters) do
        for _, f in ipairs(Config.formatting.list_formatters(ft, { all = true })) do
            if f.type == 'external' then
                by_name[f.name] = by_name[f.name]
                    or { name = f.name, cmd = f.cmd, filetypes = {}, available = f.available }
                table.insert(by_name[f.name].filetypes, ft)
            end
        end
    end
    local items = sorted_values(by_name)
    for _, item in ipairs(items) do
        item.source = 'external'
        item.status = not item.available and 'not installed' or nil
    end
    return items
end

--- @param item table
--- @return string
local function preview_text(item)
    local kind = KINDS[item.kind]
    local lines = {
        '# ' .. item.name,
        '',
        '- **Kind:** ' .. kind.label .. (item.source and (' (' .. item.source .. ')') or ''),
        '- **Enabled (global):** ' .. tostring(item.global_enabled),
    }
    if item.override ~= nil then
        table.insert(
            lines,
            '- **Buffer override:** ' .. (item.override and 'enabled' or 'disabled')
        )
    end
    if item.status then table.insert(lines, '- **Status:** ' .. item.status) end
    if item.cmd then table.insert(lines, '- **Command:** `' .. item.cmd .. '`') end
    if item.filetypes and #item.filetypes > 0 then
        table.insert(lines, '- **Filetypes:** ' .. table.concat(item.filetypes, ', '))
    end
    return table.concat(lines, '\n')
end

--- @param scope 'buffer'|'all'
--- @param bufnr integer
--- @return table[]
local function collect(scope, bufnr)
    local items = {}
    local builders = { lsp = lsp_items, linter = linter_items, formatter = formatter_items }
    for _, kind in ipairs({ 'lsp', 'linter', 'formatter' }) do
        local mod = module_for(kind)
        for _, item in ipairs(builders[kind](scope, bufnr)) do
            item.kind = kind
            item.global_enabled = mod.is_enabled(item.name)
            item.override = mod.buf_overrides(bufnr)[item.name]
            item.enabled = item.global_enabled
            if scope == 'buffer' then item.enabled = mod.is_enabled(item.name, bufnr) end
            item.text = table.concat({ KINDS[kind].label, item.name, item.source or '' }, ' ')
                .. ' '
                .. table.concat(item.filetypes or {}, ' ')
            item.preview = { text = preview_text(item), ft = 'markdown' }
            table.insert(items, item)
        end
    end
    return items
end

--- @param picker snacks.Picker
local function set_title(picker)
    local scope, bufnr = picker.opts.scope, picker.opts.bufnr
    local ft = vim.bo[bufnr].filetype
    picker.title = scope == 'buffer'
            and string.format('Tooling [buffer: %s]', ft ~= '' and ft or vim.fn.bufname(bufnr))
        or 'Tooling [all]'
    picker:update_titles()
end

function Config.ui.tooling.open(opts)
    opts = opts or {}
    local bufnr = opts.bufnr or vim.api.nvim_get_current_buf()

    require('snacks').picker.pick({
        source = 'tooling',
        title = 'Tooling',
        scope = opts.scope or 'buffer',
        bufnr = bufnr,
        layout = { preset = 'default', preview = true },
        sort = { fields = { 'score:desc', 'idx' } },
        preview = 'preview',
        finder = function(p) return collect(p.scope, p.bufnr) end,
        on_show = set_title,
        format = function(item, picker)
            local kind = KINDS[item.kind]
            local scope_hint = (picker.opts.scope == 'all' and item.override ~= nil) and ' *' or ''
            local ret = {
                {
                    item.enabled and ' ' or ' ',
                    item.enabled and 'DiagnosticOk' or 'DiagnosticError',
                },
                { kind.icon, kind.hl },
                { ('%-10s'):format(kind.label), kind.hl },
                { ('%-22s'):format(item.name), item.enabled and 'Normal' or 'Comment' },
            }
            if item.status then
                local hl = item.status == 'not installed' and 'DiagnosticWarn' or 'DiagnosticInfo'
                table.insert(ret, { '[' .. item.status .. '] ', hl })
            end
            if item.source and item.source ~= 'external' then
                table.insert(ret, { '(' .. item.source .. ') ', 'Comment' })
            end
            if picker.opts.scope == 'all' and #(item.filetypes or {}) > 0 then
                table.insert(ret, { table.concat(item.filetypes, ', '), 'Comment' })
            end
            table.insert(ret, { scope_hint, 'DiagnosticHint' })
            return ret
        end,
        confirm = 'tooling_toggle',
        actions = {
            tooling_toggle = function(picker)
                local scope_buf = picker.opts.scope == 'buffer' and picker.opts.bufnr or nil
                local has_lsp = false
                for _, item in ipairs(picker:selected({ fallback = true })) do
                    module_for(item.kind).set_enabled(item.name, not item.enabled, scope_buf)
                    has_lsp = has_lsp or item.kind == 'lsp'
                end
                picker:refresh()
                -- LSP start/stop is async; refresh again once clients settle
                if has_lsp then
                    vim.defer_fn(function()
                        if not picker.closed then picker:refresh() end
                    end, 500)
                end
            end,
            tooling_scope = function(picker)
                picker.opts.scope = picker.opts.scope == 'buffer' and 'all' or 'buffer'
                set_title(picker)
                picker:refresh()
            end,
        },
        win = {
            input = {
                keys = {
                    ['<C-e>'] = { 'tooling_scope', mode = { 'n', 'i' }, desc = 'Switch scope' },
                },
            },
            list = {
                keys = {
                    ['<C-e>'] = { 'tooling_scope', desc = 'Switch scope' },
                },
            },
        },
    })
end

vim.api.nvim_create_user_command(
    'Tooling',
    function(opts) Config.ui.tooling.open({ scope = opts.args ~= '' and opts.args or nil }) end,
    {
        nargs = '?',
        complete = function() return { 'buffer', 'all' } end,
        desc = 'Toggle LSPs, linters & formatters for this session',
    }
)
vim.keymap.set(
    'n',
    '<leader>ut',
    function() Config.ui.tooling.open() end,
    { desc = 'Manage LSPs/linters/formatters' }
)
