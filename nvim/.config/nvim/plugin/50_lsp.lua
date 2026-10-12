-- ============================================================================
-- LSP, FORMATTING, & LINTING
-- ============================================================================

--- Resolves target into (filetype, bufnr)
--- @param target? string|number Filetype string or buffer number (0 for current buffer)
--- @return string|nil filetype
--- @return number|nil bufnr
local function resolve_target(target)
    local bufnr = nil
    local filetype = nil

    if type(target) == 'number' then
        bufnr = (target == 0) and vim.api.nvim_get_current_buf() or target
        if vim.api.nvim_buf_is_valid(bufnr) then
            filetype = vim.bo[bufnr].filetype
        end
    elseif type(target) == 'string' and target ~= '' then
        filetype = target
        local cur = vim.api.nvim_get_current_buf()
        if vim.api.nvim_buf_is_valid(cur) and vim.bo[cur].filetype == filetype then
            bufnr = cur
        end
    else
        bufnr = vim.api.nvim_get_current_buf()
        if vim.api.nvim_buf_is_valid(bufnr) then
            filetype = vim.bo[bufnr].filetype
        end
    end

    return filetype, bufnr
end

-- ============================================================================
-- FORMATTING
-- ============================================================================

-- Exposed as `Config.formatting` (used by the statusline in 'plugin/core/ui.lua')
local Formatting = {}

-- User-configurable: filetype -> shell command (stdin/stdout) or list of commands
Formatting.formatters = {
    lua = 'stylua --stdin-filepath % -',
    javascript = 'prettier --stdin-filepath %',
    typescript = 'prettier --stdin-filepath %',
    typescriptreact = 'prettier --stdin-filepath %',
    json = 'prettier --stdin-filepath %',
    go = { 'goimports', 'golines', 'gofumpt' },
}

--- Extract the executable binary name from a command string or table
--- @param item string|table
--- @return string|nil exe Binary executable name
--- @return string cmd Full command string
--- @return string name Display name
local function parse_formatter_item(item)
    local cmd_str = type(item) == 'string' and item or (item.cmd or '')
    local exe = cmd_str:match('^%s*(%S+)')
    local name = (type(item) == 'table' and item.name)
        or (exe and vim.fs.basename(exe))
        or cmd_str
    return exe, cmd_str, name
end

--- List formatters for a given file type or buffer.
--- @param filetype_or_bufnr? string|number Filetype (e.g. "lua", "go") or buffer number (0 for current).
---   Defaults to 0.
--- @param opts? table Options: { all = boolean } (if true, return all potential formatters across
---   external, lsp, and formatprg)
--- @return table[] Array of formatters: { name = string, cmd? = string, available = boolean,
---   type = "external"|"lsp"|"formatprg", active = boolean }
function Formatting.list_formatters(filetype_or_bufnr, opts)
    opts = opts or {}
    local filetype, bufnr = resolve_target(filetype_or_bufnr)
    if not filetype or filetype == '' then return {} end

    local external_formatters = {}
    local raw = Formatting.formatters[filetype]

    if raw then
        local cmds = type(raw) == 'table' and raw or { raw }
        for _, item in ipairs(cmds) do
            local exe, cmd_str, name = parse_formatter_item(item)
            if exe then
                table.insert(external_formatters, {
                    name = name,
                    cmd = cmd_str,
                    available = vim.fn.executable(exe) == 1,
                    type = 'external',
                    active = true,
                })
            end
        end
    end

    local lsp_formatters = {}
    local checked_clients = {}

    if bufnr and vim.api.nvim_buf_is_valid(bufnr) then
        for _, client in ipairs(vim.lsp.get_clients({ bufnr = bufnr })) do
            if
                client:supports_method('textDocument/formatting')
                or client:supports_method('textDocument/rangeFormatting')
            then
                if not checked_clients[client.name] then
                    checked_clients[client.name] = true
                    table.insert(lsp_formatters, {
                        name = client.name,
                        available = true,
                        type = 'lsp',
                        active = (#external_formatters == 0),
                    })
                end
            end
        end
    else
        for _, client in ipairs(vim.lsp.get_clients()) do
            local config = vim.lsp.config[client.name]
            local fts = config and config.filetypes or {}
            if
                vim.tbl_contains(fts, filetype)
                and client:supports_method('textDocument/formatting')
            then
                if not checked_clients[client.name] then
                    checked_clients[client.name] = true
                    table.insert(lsp_formatters, {
                        name = client.name,
                        available = true,
                        type = 'lsp',
                        active = (#external_formatters == 0),
                    })
                end
            end
        end
    end

    local formatprg_formatters = {}
    if bufnr and vim.api.nvim_buf_is_valid(bufnr) then
        local prg = vim.bo[bufnr].formatprg
        if prg and prg ~= '' then
            local exe = prg:match('^%s*(%S+)') or prg
            table.insert(formatprg_formatters, {
                name = vim.fs.basename(exe),
                cmd = prg,
                available = vim.fn.executable(exe) == 1,
                type = 'formatprg',
                active = (#external_formatters == 0 and #lsp_formatters == 0),
            })
        end
    end

    if opts.all then
        local all = {}
        for _, f in ipairs(external_formatters) do
            table.insert(all, f)
        end
        for _, f in ipairs(lsp_formatters) do
            table.insert(all, f)
        end
        for _, f in ipairs(formatprg_formatters) do
            table.insert(all, f)
        end
        return all
    end

    -- By default, return the active formatters that would be run for this filetype/buffer:
    -- 1. External formatters configured in Formatting.formatters
    if #external_formatters > 0 then return external_formatters end

    -- 2. Fallback to attached LSP formatters
    if #lsp_formatters > 0 then return lsp_formatters end

    -- 3. Fallback to formatprg
    if #formatprg_formatters > 0 then return formatprg_formatters end

    return {}
end

--- Convenience function to list formatters specifically for a filetype string.
--- @param filetype string E.g. "lua", "go", "javascript"
--- @param opts? table Optional options table ({ all = boolean })
--- @return table[]
function Formatting.list_formatters_for_ft(filetype, opts)
    return Formatting.list_formatters(filetype, opts)
end

--- List all possible formatters (external, LSP, formatprg) for a filetype or buffer.
--- @param filetype_or_bufnr? string|number
--- @return table[]
function Formatting.list_all_formatters(filetype_or_bufnr)
    return Formatting.list_formatters(filetype_or_bufnr, { all = true })
end

--- Format a buffer natively using configured external tools or LSP fallback.
--- @param bufnr? integer Buffer number (defaults to current buffer)
function Formatting.format(bufnr)
    if bufnr == nil or bufnr == 0 then bufnr = vim.api.nvim_get_current_buf() end
    if not vim.api.nvim_buf_is_valid(bufnr) or not vim.bo[bufnr].modifiable then
        return
    end

    local ft = vim.bo[bufnr].filetype
    local raw = Formatting.formatters[ft]

    if raw then
        local cmds = type(raw) == 'table' and raw or { raw }
        local bufname = vim.api.nvim_buf_get_name(bufnr)
        local lines = vim.api.nvim_buf_get_lines(bufnr, 0, -1, false)
        local current_text = table.concat(lines, '\n')

        for _, item in ipairs(cmds) do
            local exe, cmd_str = parse_formatter_item(item)
            if exe and vim.fn.executable(exe) == 0 then
                vim.notify(
                    string.format(
                        "[formatter] '%s' is not installed or not in PATH",
                        exe
                    ),
                    vim.log.levels.WARN
                )
                return
            end

            -- Replace % with actual buffer path for tools that need it
            local resolved = cmd_str:gsub(
                '%%',
                function() return vim.fn.shellescape(bufname) end
            )
            local output = vim.fn.system(resolved, current_text)

            if vim.v.shell_error ~= 0 then
                vim.notify(
                    string.format(
                        "[formatter] '%s' failed with exit code %d:\n%s",
                        exe or cmd_str,
                        vim.v.shell_error,
                        output
                    ),
                    vim.log.levels.ERROR
                )
                return
            end

            current_text = output
        end

        local formatted = vim.split(current_text, '\n', { plain = true })
        if formatted[#formatted] == '' then table.remove(formatted) end

        -- Only update lines if content has changed to prevent unnecessary redraws
        local current_str = table.concat(lines, '\n')
        local formatted_str = table.concat(formatted, '\n')
        if current_str ~= formatted_str then
            local view = vim.fn.winsaveview()
            vim.api.nvim_buf_set_lines(bufnr, 0, -1, false, formatted)
            vim.fn.winrestview(view)
        end
        return
    end

    -- Fall back to formatprg if configured
    local prg = vim.bo[bufnr].formatprg
    if prg and prg ~= '' then
        local exe = prg:match('^%s*(%S+)') or prg
        if vim.fn.executable(exe) == 1 then
            local view = vim.fn.winsaveview()
            vim.cmd('normal! gggqG')
            vim.fn.winrestview(view)
            return
        end
    end

    -- Fall back to LSP formatting
    for _, cl in ipairs(vim.lsp.get_clients({ bufnr = bufnr })) do
        if cl:supports_method('textDocument/formatting') then
            vim.lsp.buf.format({ bufnr = bufnr, async = false })
            return
        end
    end
end

-- Autocommand for auto-formatting on save
local format_augroup =
    vim.api.nvim_create_augroup('UserConfigFormatting', { clear = true })
vim.api.nvim_create_autocmd('BufWritePre', {
    group = format_augroup,
    callback = function(args) Formatting.format(args.buf) end,
})

-- User commands
vim.api.nvim_create_user_command('Formatters', function(opts)
    local target = (opts.args and opts.args ~= '') and opts.args or 0
    local ft = resolve_target(target)
    local all_formatters = Formatting.list_all_formatters(target)

    if #all_formatters == 0 then
        vim.notify(
            string.format(
                "No formatters configured or available for filetype '%s'",
                ft or ''
            ),
            vim.log.levels.INFO
        )
        return
    end

    local lines = { string.format("Formatters for '%s':", ft) }
    for _, f in ipairs(all_formatters) do
        local status = f.available and 'available' or 'unavailable'
        local active_tag = f.active and ', active' or ''
        local detail = f.cmd and string.format(' (%s)', f.cmd) or ''
        table.insert(
            lines,
            string.format(
                '  • %s [%s]%s - %s%s',
                f.name,
                f.type,
                detail,
                status,
                active_tag
            )
        )
    end
    vim.notify(table.concat(lines, '\n'), vim.log.levels.INFO)
end, {
    nargs = '?',
    complete = 'filetype',
    desc = 'List all formatters for a filetype or current buffer',
})

vim.api.nvim_create_user_command(
    'Format',
    function() Formatting.format(0) end,
    { desc = 'Format current buffer natively' }
)

Config.formatting = Formatting

-- ============================================================================
-- LINTING
-- ============================================================================

-- Exposed as `Config.linting` (used by the statusline in 'plugin/core/ui.lua')
local Linting = {}

-- User-configurable: filetype -> linter name or list of linter names
Linting.linters_by_ft = {
    lua = { 'luacheck' },
    javascript = { 'eslint_d' },
    typescript = { 'eslint_d' },
    javascriptreact = { 'eslint_d' },
    typescriptreact = { 'eslint_d' },
    json = { 'jsonlint' },
    go = { 'golangci-lint' },
    python = { 'ruff' },
    sh = { 'shellcheck' },
    bash = { 'shellcheck' },
    zsh = { 'shellcheck' },
    yaml = { 'yamllint' },
    markdown = { 'markdownlint' },
    dockerfile = { 'hadolint' },
    html = { 'htmlhint' },
    css = { 'stylelint' },
    rust = { 'stylelint' },
}

-- Alias for convenience
Linting.linters = Linting.linters_by_ft

-- Track currently running background lint jobs: "bufnr:linter_name" -> SystemCompleted/Process
local running_jobs = {}

-- ============================================================================
-- BUILT-IN PARSERS
-- ============================================================================

--- Parse eslint / eslint_d JSON output
--- @param output string
--- @param bufnr number
--- @return table[] List of diagnostics
local function parse_eslint_json(output, bufnr)
    local ok, data = pcall(vim.json.decode, output)
    if not ok or type(data) ~= 'table' then return {} end

    local diagnostics = {}
    for _, file_res in ipairs(data) do
        local messages = file_res.messages or {}
        for _, msg in ipairs(messages) do
            local lnum = math.max(0, (msg.line or 1) - 1)
            local col = math.max(0, (msg.column or 1) - 1)
            local end_lnum = msg.endLine and math.max(0, msg.endLine - 1) or lnum
            local end_col = msg.endColumn and math.max(0, msg.endColumn - 1) or col
            local severity = (msg.severity == 2) and vim.diagnostic.severity.ERROR
                or vim.diagnostic.severity.WARN

            table.insert(diagnostics, {
                bufnr = bufnr,
                lnum = lnum,
                col = col,
                end_lnum = end_lnum,
                end_col = end_col,
                severity = severity,
                message = msg.message or '',
                source = 'eslint',
                code = msg.ruleId,
            })
        end
    end
    return diagnostics
end

--- Parse shellcheck JSON output
--- @param output string
--- @param bufnr number
--- @return table[] List of diagnostics
local function parse_shellcheck_json(output, bufnr)
    local ok, data = pcall(vim.json.decode, output)
    if not ok or type(data) ~= 'table' then return {} end

    local comments = data.comments or data
    if type(comments) ~= 'table' then return {} end

    local level_map = {
        error = vim.diagnostic.severity.ERROR,
        warning = vim.diagnostic.severity.WARN,
        info = vim.diagnostic.severity.INFO,
        style = vim.diagnostic.severity.HINT,
    }

    local diagnostics = {}
    for _, item in ipairs(comments) do
        local lnum = math.max(0, (item.line or 1) - 1)
        local col = math.max(0, (item.column or 1) - 1)
        local end_lnum = item.endLine and math.max(0, item.endLine - 1) or lnum
        local end_col = item.endColumn and math.max(0, item.endColumn - 1) or col
        local severity = level_map[item.level] or vim.diagnostic.severity.WARN

        table.insert(diagnostics, {
            bufnr = bufnr,
            lnum = lnum,
            col = col,
            end_lnum = end_lnum,
            end_col = end_col,
            severity = severity,
            message = item.message or '',
            source = 'shellcheck',
            code = item.code and ('SC' .. tostring(item.code)) or nil,
        })
    end
    return diagnostics
end

--- Parse ruff JSON output
--- @param output string
--- @param bufnr number
--- @return table[] List of diagnostics
local function parse_ruff_json(output, bufnr)
    local ok, data = pcall(vim.json.decode, output)
    if not ok or type(data) ~= 'table' then return {} end

    local diagnostics = {}
    for _, item in ipairs(data) do
        local loc = item.location or {}
        local end_loc = item.end_location or {}
        local lnum = math.max(0, (loc.row or 1) - 1)
        local col = math.max(0, (loc.column or 1) - 1)
        local end_lnum = end_loc.row and math.max(0, end_loc.row - 1) or lnum
        local end_col = end_loc.column and math.max(0, end_loc.column - 1) or col

        local code = item.code or ''
        local severity = vim.diagnostic.severity.WARN
        if code:match('^[EF]') then severity = vim.diagnostic.severity.ERROR end

        table.insert(diagnostics, {
            bufnr = bufnr,
            lnum = lnum,
            col = col,
            end_lnum = end_lnum,
            end_col = end_col,
            severity = severity,
            message = item.message or '',
            source = 'ruff',
            code = (code ~= '') and code or nil,
        })
    end
    return diagnostics
end

--- Parse luacheck plain text output
--- @param output string
--- @param bufnr number
--- @return table[] List of diagnostics
local function parse_luacheck(output, bufnr)
    local diagnostics = {}
    for line in output:gmatch('[^\r\n]+') do
        local lnum, col, end_col, code, msg =
            line:match(':(%d+):(%d+)%-(%d+): %(([A-Z]%d+)%) (.*)$')
        if not lnum then
            lnum, col, code, msg = line:match(':(%d+):(%d+): %(([A-Z]%d+)%) (.*)$')
        end

        if lnum and col and msg then
            local row = math.max(0, tonumber(lnum) - 1)
            local c = math.max(0, tonumber(col) - 1)
            local ec = end_col and math.max(0, tonumber(end_col)) or (c + 1)
            local severity = (code and code:sub(1, 1) == 'E')
                    and vim.diagnostic.severity.ERROR
                or vim.diagnostic.severity.WARN

            table.insert(diagnostics, {
                bufnr = bufnr,
                lnum = row,
                col = c,
                end_lnum = row,
                end_col = ec,
                severity = severity,
                message = msg,
                source = 'luacheck',
                code = code,
            })
        end
    end
    return diagnostics
end

--- Parse golangci-lint line output
--- @param output string
--- @param bufnr number
--- @return table[] List of diagnostics
local function parse_golangci_lint(output, bufnr)
    local diagnostics = {}
    for line in output:gmatch('[^\r\n]+') do
        local _, lnum, col, msg = line:match('^([^:]+):(%d+):(%d+): (.*)$')
        if lnum and col and msg then
            local rule = msg:match('%(([%w_%-]+)%)$')
            local clean_msg = rule and msg:gsub('%s*%([%w_%-]+%)$', '') or msg
            table.insert(diagnostics, {
                bufnr = bufnr,
                lnum = math.max(0, tonumber(lnum) - 1),
                col = math.max(0, tonumber(col) - 1),
                severity = vim.diagnostic.severity.WARN,
                message = clean_msg,
                source = 'golangci-lint',
                code = rule,
            })
        end
    end
    return diagnostics
end

--- Parse yamllint parsable output
--- @param output string
--- @param bufnr number
--- @return table[] List of diagnostics
local function parse_yamllint(output, bufnr)
    local diagnostics = {}
    for line in output:gmatch('[^\r\n]+') do
        local lnum, col, sev, msg, rule =
            line:match('^[^:]+:(%d+):(%d+): %[(%a+)%] (.*) %((.*)%)$')
        if not lnum then
            lnum, col, sev, msg = line:match('^[^:]+:(%d+):(%d+): %[(%a+)%] (.*)$')
        end

        if lnum and col and msg then
            local severity = (sev == 'error') and vim.diagnostic.severity.ERROR
                or vim.diagnostic.severity.WARN
            table.insert(diagnostics, {
                bufnr = bufnr,
                lnum = math.max(0, tonumber(lnum) - 1),
                col = math.max(0, tonumber(col) - 1),
                severity = severity,
                message = msg,
                source = 'yamllint',
                code = rule,
            })
        end
    end
    return diagnostics
end

--- Parse hadolint JSON output
--- @param output string
--- @param bufnr number
--- @return table[] List of diagnostics
local function parse_hadolint_json(output, bufnr)
    local ok, data = pcall(vim.json.decode, output)
    if not ok or type(data) ~= 'table' then return {} end

    local level_map = {
        error = vim.diagnostic.severity.ERROR,
        warning = vim.diagnostic.severity.WARN,
        info = vim.diagnostic.severity.INFO,
        style = vim.diagnostic.severity.HINT,
    }

    local diagnostics = {}
    for _, item in ipairs(data) do
        table.insert(diagnostics, {
            bufnr = bufnr,
            lnum = math.max(0, (item.line or 1) - 1),
            col = math.max(0, (item.column or 1) - 1),
            severity = level_map[item.level] or vim.diagnostic.severity.WARN,
            message = item.message or '',
            source = 'hadolint',
            code = item.code,
        })
    end
    return diagnostics
end

--- Smart generic fallback parser for linters outputting standard error formats
--- @param output string
--- @param bufnr number
--- @param source_name? string
--- @return table[] List of diagnostics
local function parse_generic(output, bufnr, source_name)
    local diagnostics = {}
    for line in output:gmatch('[^\r\n]+') do
        local _, lnum, col, sev_text, msg =
            line:match('^([^:]+):(%d+):(%d+):%s*%[?([%a_]+)%]?%s*:?%s*(.*)$')
        if not lnum then
            _, lnum, col, msg = line:match('^([^:]+):(%d+):(%d+):%s*(.*)$')
        end
        if not lnum then
            _, lnum, msg = line:match('^([^:]+):(%d+):%s*(.*)$')
            col = 1
        end

        if lnum and msg and msg ~= '' then
            local severity = vim.diagnostic.severity.WARN
            if sev_text then
                local s = sev_text:lower()
                if s:find('err') or s:find('fatal') then
                    severity = vim.diagnostic.severity.ERROR
                elseif s:find('info') or s:find('note') then
                    severity = vim.diagnostic.severity.INFO
                elseif s:find('hint') or s:find('style') then
                    severity = vim.diagnostic.severity.HINT
                end
            elseif msg:lower():match('^error') or msg:lower():match('fatal') then
                severity = vim.diagnostic.severity.ERROR
            end

            local row = math.max(0, tonumber(lnum) - 1)
            local c = math.max(0, tonumber(col or 1) - 1)
            table.insert(diagnostics, {
                bufnr = bufnr,
                lnum = row,
                col = c,
                end_lnum = row,
                end_col = c + 1,
                severity = severity,
                message = msg,
                source = source_name or 'linter',
            })
        end
    end
    return diagnostics
end

-- ============================================================================
-- LINTER DEFINITIONS & CONFIGURATIONS
-- ============================================================================

Linting.linter_configs = {
    luacheck = {
        cmd = 'luacheck',
        args = { '--formatter', 'plain', '--codes', '--ranges', '-' },
        stdin = true,
        parser = parse_luacheck,
    },
    selene = {
        cmd = 'selene',
        args = { '--display-style', 'quiet', '-' },
        stdin = true,
        parser = function(output, bufnr)
            return parse_generic(output, bufnr, 'selene')
        end,
    },
    eslint_d = {
        cmd = 'eslint_d',
        args = function(_, filepath)
            return { '-f', 'json', '--stdin', '--stdin-filename', filepath }
        end,
        stdin = true,
        parser = parse_eslint_json,
    },
    eslint = {
        cmd = 'eslint',
        args = function(_, filepath)
            return { '-f', 'json', '--stdin', '--stdin-filename', filepath }
        end,
        stdin = true,
        parser = parse_eslint_json,
    },
    biome = {
        cmd = 'biome',
        args = function(_, filepath)
            return { 'lint', '--reporter=json', '--stdin-file-path', filepath }
        end,
        stdin = true,
        parser = function(output, bufnr)
            return parse_generic(output, bufnr, 'biome')
        end,
    },
    ['golangci-lint'] = {
        cmd = 'golangci-lint',
        args = { 'run', '--print-issued-lines=false', '--out-format=line-number' },
        stdin = false,
        parser = parse_golangci_lint,
    },
    ruff = {
        cmd = 'ruff',
        args = function(_, filepath)
            return {
                'check',
                '--output-format=json',
                '--stdin-filename',
                filepath,
                '-',
            }
        end,
        stdin = true,
        parser = parse_ruff_json,
    },
    flake8 = {
        cmd = 'flake8',
        args = function(_, filepath)
            return { '--format=default', '--stdin-display-name', filepath, '-' }
        end,
        stdin = true,
        parser = function(output, bufnr)
            return parse_generic(output, bufnr, 'flake8')
        end,
    },
    mypy = {
        cmd = 'mypy',
        args = {
            '--show-column-numbers',
            '--hide-error-context',
            '--no-color-output',
        },
        stdin = false,
        parser = function(output, bufnr) return parse_generic(output, bufnr, 'mypy') end,
    },
    shellcheck = {
        cmd = 'shellcheck',
        args = { '-f', 'json', '-' },
        stdin = true,
        parser = parse_shellcheck_json,
    },
    yamllint = {
        cmd = 'yamllint',
        args = { '-f', 'parsable', '-' },
        stdin = true,
        parser = parse_yamllint,
    },
    hadolint = {
        cmd = 'hadolint',
        args = { '-f', 'json', '-' },
        stdin = true,
        parser = parse_hadolint_json,
    },
    jsonlint = {
        cmd = 'jsonlint',
        args = { '--compact' },
        stdin = true,
        parser = function(output, bufnr)
            return parse_generic(output, bufnr, 'jsonlint')
        end,
    },
    markdownlint = {
        cmd = 'markdownlint',
        args = { '--stdin' },
        stdin = true,
        parser = function(output, bufnr)
            return parse_generic(output, bufnr, 'markdownlint')
        end,
    },
    htmlhint = {
        cmd = 'htmlhint',
        args = { '--format=compact' },
        stdin = true,
        parser = function(output, bufnr)
            return parse_generic(output, bufnr, 'htmlhint')
        end,
    },
    stylelint = {
        cmd = 'stylelint',
        args = { '--formatter=compact', '--stdin' },
        stdin = true,
        parser = function(output, bufnr)
            return parse_generic(output, bufnr, 'stylelint')
        end,
    },
}

-- ============================================================================
-- HELPER & QUERY METHODS
-- ============================================================================

--- Parse a linter item into a normalized descriptor
--- @param item string|table
--- @return table Normalized linter descriptor
local function parse_linter_item(item)
    if type(item) == 'table' then
        local name = item.name or item.cmd or 'custom'
        local exe = item.cmd or item.exe or name
        local known_cfg = Linting.linter_configs[name] or {}
        return {
            name = name,
            exe = exe,
            cmd = item.cmd or exe,
            args = item.args or known_cfg.args or {},
            stdin = (item.stdin ~= nil) and item.stdin
                or (known_cfg.stdin ~= nil and known_cfg.stdin or false),
            parser = item.parser or known_cfg.parser or function(out, b)
                return parse_generic(out, b, name)
            end,
            available = vim.fn.executable(exe) == 1,
            active = true,
        }
    end

    local name = tostring(item)
    local known_cfg = Linting.linter_configs[name]
    if known_cfg then
        local exe = known_cfg.cmd or name
        return {
            name = name,
            exe = exe,
            cmd = exe,
            args = known_cfg.args or {},
            stdin = (known_cfg.stdin ~= nil) and known_cfg.stdin or false,
            parser = known_cfg.parser,
            available = vim.fn.executable(exe) == 1,
            active = true,
        }
    end

    local exe = name:match('^%s*(%S+)') or name
    return {
        name = name,
        exe = exe,
        cmd = name,
        args = {},
        stdin = false,
        parser = function(out, b) return parse_generic(out, b, name) end,
        available = vim.fn.executable(exe) == 1,
        active = true,
    }
end

--- List linters for a given filetype or buffer.
--- @param filetype_or_bufnr? string|number Filetype string or buffer number (defaults to current buffer).
--- @param opts? table Options: { all = boolean }
--- @return table[] Array of linters: { name = string, exe = string, available = boolean, active = boolean,
---   cmd = string, stdin = boolean }
function Linting.list_linters(filetype_or_bufnr, opts)
    opts = opts or {}
    local filetype, _ = resolve_target(filetype_or_bufnr)
    if not filetype or filetype == '' then return {} end

    local raw = Linting.linters_by_ft[filetype]
    if not raw then return {} end

    local items = (type(raw) == 'table') and raw or { raw }
    local result = {}

    for _, item in ipairs(items) do
        local linter = parse_linter_item(item)
        if opts.all or linter.active then table.insert(result, linter) end
    end

    return result
end

--- Convenience function to list linters for a specific filetype string.
--- @param filetype string E.g. "lua", "go", "javascript"
--- @param opts? table Options: { all = boolean }
--- @return table[]
function Linting.list_linters_for_ft(filetype, opts)
    return Linting.list_linters(filetype, opts)
end

--- List all configured linters for a filetype or buffer.
--- @param filetype_or_bufnr? string|number
--- @return table[]
function Linting.list_all_linters(filetype_or_bufnr)
    return Linting.list_linters(filetype_or_bufnr, { all = true })
end

--- Get only the installed/executable linters for a given filetype or buffer.
--- @param filetype_or_bufnr? string|number
--- @return table[] Array of available linters
function Linting.get_available_linters(filetype_or_bufnr)
    local all = Linting.list_linters(filetype_or_bufnr)
    local available = {}
    for _, l in ipairs(all) do
        if l.available then table.insert(available, l) end
    end
    return available
end

--- Get a simple list of names of available linters for a given filetype or buffer.
--- @param filetype_or_bufnr? string|number
--- @return string[] Array of available linter names, e.g. { "eslint_d", "shellcheck" }
function Linting.get_available_linter_names(filetype_or_bufnr)
    local linters = Linting.get_available_linters(filetype_or_bufnr)
    local names = {}
    for _, l in ipairs(linters) do
        table.insert(names, l.name)
    end
    return names
end

-- ============================================================================
-- STATUSLINE WRAPPERS
-- ============================================================================

--- Format statusline string showing linters for the current buffer or target.
--- @param filetype_or_bufnr? string|number Buffer number (0 for current buffer) or filetype. Defaults to 0.
--- @param opts? table Options:
---   - available_only: boolean (default true) Only show linters whose executables exist
---   - show_empty: boolean (default false) Return "no linters" instead of "" when none are configured
---   - delimiter: string (default ", ") String separator between linter names
---   - icon: string (default "") Optional icon prefix
---   - indicator: boolean (default true) Show running indicator (*) when linting is in progress
--- @return string Statusline-ready string
function Linting.statusline(filetype_or_bufnr, opts)
    opts = opts or {}
    local available_only = (opts.available_only ~= false)
    local delimiter = opts.delimiter or ', '
    local show_empty = opts.show_empty or false
    local icon = opts.icon or ''
    local indicator = (opts.indicator ~= false)

    local filetype, bufnr = resolve_target(filetype_or_bufnr)
    if not filetype or filetype == '' then
        return show_empty and 'no linters' or ''
    end

    local linters = Linting.list_linters(filetype)
    if #linters == 0 then return show_empty and 'no linters' or '' end

    local names = {}
    for _, l in ipairs(linters) do
        if not available_only or l.available then
            local label = l.name
            if not l.available then
                label = label .. ' (unavailable)'
            elseif indicator and bufnr and running_jobs[bufnr .. ':' .. l.name] then
                label = label .. '*'
            end
            table.insert(names, label)
        end
    end

    if #names == 0 then return show_empty and 'no linters' or '' end

    return icon .. table.concat(names, delimiter)
end

--- Alias for statusline wrapper
Linting.linter_status = Linting.statusline

--- Structured status information for custom statuslines
--- @param filetype_or_bufnr? string|number
--- @return table { names: string[], total: number, available: number, running: boolean, text: string }
function Linting.get_status(filetype_or_bufnr)
    local _, bufnr = resolve_target(filetype_or_bufnr)
    local all = Linting.list_linters(filetype_or_bufnr)
    local available = {}
    local is_running = false

    for _, l in ipairs(all) do
        if l.available then table.insert(available, l.name) end
        if bufnr and running_jobs[bufnr .. ':' .. l.name] then is_running = true end
    end

    return {
        names = available,
        total = #all,
        available = #available,
        running = is_running,
        text = table.concat(available, ', '),
    }
end

-- ============================================================================
-- LINTING EXECUTION
-- ============================================================================

--- Clear all linting diagnostics for a buffer.
--- @param bufnr? integer Buffer number (defaults to current buffer)
function Linting.clear(bufnr)
    if bufnr == nil or bufnr == 0 then bufnr = vim.api.nvim_get_current_buf() end
    if not vim.api.nvim_buf_is_valid(bufnr) then return end

    local ft = vim.bo[bufnr].filetype
    local all = Linting.list_linters(ft)
    for _, l in ipairs(all) do
        local ns = vim.api.nvim_create_namespace('user_lint_' .. l.name)
        vim.diagnostic.reset(ns, bufnr)
    end
end

--- Lint a buffer asynchronously using configured available linters.
--- @param bufnr? integer Buffer number (defaults to current buffer)
--- @param opts? table Options: { on_complete = function(diagnostics_by_linter) }
function Linting.lint(bufnr, opts)
    opts = opts or {}
    if bufnr == nil or bufnr == 0 then bufnr = vim.api.nvim_get_current_buf() end
    if not vim.api.nvim_buf_is_valid(bufnr) then return end

    -- Skip non-normal buffers (e.g. terminals, help, quickfix)
    local buftype = vim.bo[bufnr].buftype
    if buftype ~= '' then return end

    local ft = vim.bo[bufnr].filetype
    if not ft or ft == '' then return end

    local linters = Linting.get_available_linters(bufnr)
    if #linters == 0 then return end

    local filepath = vim.api.nvim_buf_get_name(bufnr)
    local lines = vim.api.nvim_buf_get_lines(bufnr, 0, -1, false)
    local content = table.concat(lines, '\n')
    local cwd = (filepath ~= '') and vim.fs.dirname(filepath) or vim.fn.getcwd()

    for _, linter in ipairs(linters) do
        local job_key = bufnr .. ':' .. linter.name

        -- Cancel previous pending job for this buffer and linter to prevent race conditions
        if running_jobs[job_key] then
            pcall(function() running_jobs[job_key]:kill(9) end)
            running_jobs[job_key] = nil
        end

        -- If linter cannot operate on stdin and buffer has no saved path on disk, skip
        if
            not linter.stdin
            and (filepath == '' or vim.fn.filereadable(filepath) == 0)
        then
            goto continue
        end

        -- Build arguments
        local args = {}
        if type(linter.args) == 'function' then
            args = linter.args(bufnr, filepath)
        elseif type(linter.args) == 'table' then
            for _, arg in ipairs(linter.args) do
                if arg == '%filepath' or arg == '%' then
                    table.insert(args, filepath)
                else
                    table.insert(args, arg)
                end
            end
        end

        local cmd = { linter.exe }
        for _, a in ipairs(args) do
            table.insert(cmd, a)
        end

        local ns = vim.api.nvim_create_namespace('user_lint_' .. linter.name)

        local job
        job = vim.system(cmd, {
            stdin = linter.stdin and content or nil,
            text = true,
            cwd = cwd,
        }, function(obj)
            vim.schedule(function()
                running_jobs[job_key] = nil
                if not vim.api.nvim_buf_is_valid(bufnr) then return end

                local output = (obj.stdout or '') .. '\n' .. (obj.stderr or '')
                local diagnostics = {}
                if linter.parser then
                    local ok, res = pcall(linter.parser, output, bufnr)
                    if ok and type(res) == 'table' then diagnostics = res end
                else
                    diagnostics = parse_generic(output, bufnr, linter.name)
                end

                vim.diagnostic.set(ns, bufnr, diagnostics)
                if opts.on_complete then opts.on_complete(diagnostics) end
                vim.cmd('redrawstatus')
            end)
        end)

        running_jobs[job_key] = job

        ::continue::
    end
end

-- ============================================================================
-- AUTOCOMMANDS & COMMANDS
-- ============================================================================

local lint_augroup =
    vim.api.nvim_create_augroup('UserConfigLinting', { clear = true })
vim.api.nvim_create_autocmd({ 'BufWritePost', 'BufReadPost' }, {
    group = lint_augroup,
    callback = function(args) Linting.lint(args.buf) end,
})

-- User commands
vim.api.nvim_create_user_command('Linters', function(cmd_opts)
    local target = (cmd_opts.args and cmd_opts.args ~= '') and cmd_opts.args or 0
    local ft = resolve_target(target)
    local all_linters = Linting.list_linters(target, { all = true })

    if #all_linters == 0 then
        vim.notify(
            string.format("No linters configured for filetype '%s'", ft or ''),
            vim.log.levels.INFO
        )
        return
    end

    local lines = { string.format("Linters for '%s':", ft) }
    for _, l in ipairs(all_linters) do
        local status = l.available and 'available' or 'unavailable (not in PATH)'
        local exe_info = l.exe and string.format(' [%s]', l.exe) or ''
        local mode = l.stdin and 'stdin' or 'file'
        table.insert(
            lines,
            string.format('  • %s%s (%s) - %s', l.name, exe_info, mode, status)
        )
    end
    vim.notify(table.concat(lines, '\n'), vim.log.levels.INFO)
end, {
    nargs = '?',
    complete = 'filetype',
    desc = 'List all configured linters and their availability for a filetype or current buffer',
})

vim.api.nvim_create_user_command(
    'Lint',
    function() Linting.lint(0) end,
    { desc = 'Run linters on current buffer' }
)

vim.api.nvim_create_user_command(
    'LintClear',
    function() Linting.clear(0) end,
    { desc = 'Clear lint diagnostics for current buffer' }
)

Config.linting = Linting

-- ============================================================================
-- LSP CONFIGURATION
-- ============================================================================

local lsp_augroup = vim.api.nvim_create_augroup('UserConfigLSP', {})

local diagnostic_opts = {
    -- Show signs on top of any other sign, with icons per severity
    signs = {
        priority = 9999,
        severity = { min = 'HINT', max = 'ERROR' },
        text = {
            [vim.diagnostic.severity.ERROR] = '\u{f06a} ',
            [vim.diagnostic.severity.WARN] = '\u{f071} ',
            [vim.diagnostic.severity.HINT] = '\u{f0eb} ',
            [vim.diagnostic.severity.INFO] = '\u{f05a} ',
        },
    },
    -- Show all diagnostics as underline (for their messages type `<Leader>xd`)
    underline = { severity = { min = 'HINT', max = 'ERROR' } },
    -- Show more details immediately for errors on the current line
    virtual_lines = false,
    virtual_text = {
        prefix = '●',
        spacing = 4,
        current_line = true,
        severity = { min = 'ERROR', max = 'ERROR' },
    },
    update_in_insert = false,
    severity_sort = true,
    float = { source = 'if_many' },
}

-- Use `later()` to avoid sourcing `vim.diagnostic` on startup
Config.later(function() vim.diagnostic.config(diagnostic_opts) end)
-- LSP diagnostic keymaps (always available). `[d`/`]d` (mini.bracketed) jump
vim.keymap.set('n', '<leader>xx', function()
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
    '<leader>xd',
    vim.diagnostic.open_float,
    { desc = 'Line diagnostics' }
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

-- LSP settings
local function setup_lsp()
    -- LSP keymaps (set when LSP attaches)
    vim.api.nvim_create_autocmd('LspAttach', {
        group = lsp_augroup,
        callback = function(ev)
            local map = function(keys, func, desc)
                vim.keymap.set(
                    'n',
                    keys,
                    func,
                    { buffer = ev.buf, desc = 'LSP: ' .. desc }
                )
            end

            -- `K` (hover) is a Neovim default. `gr`/`gi`
            -- stay free for 'mini.operators' replace and built-in `gi`.
            map('gD', vim.lsp.buf.declaration, 'Goto declaration')
            map('gd', vim.lsp.buf.definition, 'Goto definition')
            map(
                '<leader>lv',
                '<cmd>vsplit | lua vim.lsp.buf.definition()<cr>',
                'Goto definition in vertical split'
            )
            map(
                '<leader>li',
                '<Cmd>Pick lsp scope="implementation"<CR>',
                'Implementation'
            )
            map(
                '<leader>lt',
                '<Cmd>Pick lsp scope="type_definition"<CR>',
                'Type definition'
            )
            map('<leader>lR', '<Cmd>Pick lsp scope="references"<CR>', 'References')
            map(
                '<leader>ls',
                '<Cmd>Pick lsp scope="document_symbol"<CR>',
                'Document symbols'
            )
            map(
                '<leader>lS',
                '<Cmd>Pick lsp scope="workspace_symbol_live"<CR>',
                'Workspace symbols'
            )
            map('<leader>lr', vim.lsp.buf.rename, 'Rename all references')
            map(
                '<leader>lf',
                function() Formatting.format(ev.buf) end,
                'Format buffer'
            )
            map('<leader>ll', function() Linting.lint(ev.buf) end, 'Lint buffer')
            vim.keymap.set({ 'n', 'x' }, '<leader>la', function()
                local ok, ap = pcall(require, 'actions-preview')
                if ok then
                    ap.code_actions()
                else
                    vim.lsp.buf.code_action()
                end
            end, { buffer = ev.buf, desc = 'LSP: Code action (preview)' })

            -- Completion is provided by 'blink.cmp', so built-in LSP completion stays off
            local client = assert(vim.lsp.get_client_by_id(ev.data.client_id))

            if
                client:supports_method(
                    vim.lsp.protocol.Methods.textDocument_documentHighlight
                )
            then
                local highlight_augroup =
                    vim.api.nvim_create_augroup('lsp-highlight', { clear = false })

                -- When cursor stops moving: Highlights all instances of the symbol under the cursor
                -- When cursor moves: Clears the highlighting
                vim.api.nvim_create_autocmd({ 'CursorHold', 'CursorHoldI' }, {
                    buffer = ev.buf,
                    group = highlight_augroup,
                    callback = vim.lsp.buf.document_highlight,
                })
                vim.api.nvim_create_autocmd({ 'CursorMoved', 'CursorMovedI' }, {
                    buffer = ev.buf,
                    group = highlight_augroup,
                    callback = vim.lsp.buf.clear_references,
                })

                -- When LSP detaches: Clears the highlighting
                vim.api.nvim_create_autocmd('LspDetach', {
                    group = vim.api.nvim_create_augroup(
                        'lsp-detach',
                        { clear = true }
                    ),
                    callback = function(ev2)
                        vim.lsp.buf.clear_references()
                        vim.api.nvim_clear_autocmds({
                            group = 'lsp-highlight',
                            buffer = ev2.buf,
                        })
                    end,
                })
            end
        end,
    })
end

vim.lsp.enable({
    'lua_ls',
    'vtsls',
    'html',
    'cssls',
    'tailwindcss',
    'gopls',
    'ts_ls',
    'tsgo',
})

Config.now_if_args(setup_lsp)
-- stylua: ignore end
