-- ============================================================================
-- LSP CONFIGURATION
-- ============================================================================

local Langs = Config.langs
local Lsp = {}
local lsp_augroup = vim.api.nvim_create_augroup('UserConfigLSP', {})

-- ============================================================================
-- LSP SESSION TOGGLES
-- ============================================================================

-- Exposed as `Config.lsp` (used by the tooling picker in 'plugin/ui/tooling.lua')
-- Global state is `vim.lsp.is_enabled()`; per-buffer overrides live in `vim.b.disabled_lsps`

local lsp_toggles = Langs.session_toggles('disabled_lsps', vim.lsp.is_enabled)
Lsp.is_enabled = lsp_toggles.is_enabled
Lsp.buf_overrides = lsp_toggles.buf_overrides

--- @param name string
--- @return vim.lsp.Config|nil
local function get_lsp_config(name)
    local ok, config = pcall(function() return vim.lsp.config[name] end)
    return ok and config or nil
end

--- Start (or reuse) a client for `name` in one buffer, even if the config is disabled globally.
--- @param name string
--- @param bufnr integer
local function start_lsp_in_buf(name, bufnr)
    local config = get_lsp_config(name)
    if not config then
        vim.notify(string.format("[lsp] No config found for '%s'", name), vim.log.levels.WARN)
        return
    end
    config = vim.deepcopy(config)
    local start = function() vim.lsp.start(config, { bufnr = bufnr, silent = true }) end
    if type(config.root_dir) == 'function' then
        config.root_dir(bufnr, function(root_dir)
            config.root_dir = root_dir
            vim.schedule(start)
        end)
    else
        if not config.root_dir and config.root_markers then
            config.root_dir = vim.fs.root(bufnr, config.root_markers)
        end
        start()
    end
end

--- Enable/disable an LSP for the session, globally or for one buffer.
--- @param name string
--- @param enabled boolean
--- @param bufnr? integer Buffer to override; nil applies globally
function Lsp.set_enabled(name, enabled, bufnr)
    lsp_toggles.set_enabled(name, enabled, bufnr)

    if bufnr then
        local clients = vim.lsp.get_clients({ name = name, bufnr = bufnr })
        if enabled then
            if #clients == 0 then start_lsp_in_buf(name, bufnr) end
        else
            for _, client in ipairs(clients) do
                vim.lsp.buf_detach_client(bufnr, client.id)
            end
        end
        return
    end

    if get_lsp_config(name) then
        vim.lsp.enable(name, enabled)
    elseif not enabled then
        -- Not managed by `vim.lsp.config` (started by a plugin): just stop it
        for _, client in ipairs(vim.lsp.get_clients({ name = name })) do
            client:stop()
        end
    else
        vim.notify(string.format("[lsp] No config found for '%s'", name), vim.log.levels.WARN)
    end
end

-- LSP settings
local function setup_lsp()
    -- LSP keymaps (set when LSP attaches). Built-ins cover the rest: `K` hover,
    -- `grn` rename, `gra` code action, `grr` references, `gri` implementation,
    -- `grt` type definition, `gO` document symbols, `<C-s>` (Insert) signature help.
    vim.api.nvim_create_autocmd('LspAttach', {
        group = lsp_augroup,
        callback = function(ev)
            local map = function(keys, func, desc, mode)
                vim.keymap.set(mode or 'n', keys, func, { buffer = ev.buf, desc = 'LSP: ' .. desc })
            end
            local Formatting = Config.formatting
            local Linting = Config.linting
            local gs = require('gitsigns')

            map('gd', vim.lsp.buf.definition, 'Goto definition')
            map('gD', vim.lsp.buf.declaration, 'Goto declaration')
            map('ga', vim.lsp.buf.code_action, 'Code action')
            map('gld', vim.diagnostic.open_float, 'Show line diagnostics')
            map('ghr', vim.lsp.buf.document_highlight, 'Highlight references')
            map('ghc', vim.lsp.buf.clear_references, 'Clear highlights')

            map(
                '<leader>ld',
                '<Cmd>vsplit | lua vim.lsp.buf.definition()<CR>',
                'Definition in vsplit'
            )
            map('<leader>lt', '<Cmd>Pick lsp scope="type_definition"<CR>', 'Type definition')
            map('<leader>li', '<Cmd>Pick lsp scope="implementation"<CR>', 'Implementation')
            map('<leader>lr', '<Cmd>Pick lsp scope="references"<CR>', 'References')
            map('<leader>ls', '<Cmd>Pick lsp scope="document_symbol"<CR>', 'Document symbols')
            map(
                '<leader>lS',
                '<Cmd>Pick lsp scope="workspace_symbol_live"<CR>',
                'Workspace symbols'
            )
            map('<leader>lc', vim.lsp.buf.incoming_calls, 'Incoming calls')
            map('<leader>lC', vim.lsp.buf.outgoing_calls, 'Outgoing calls')
            map('<leader>lL', function() Linting.lint(ev.buf) end, 'Lint buffer')
            map('<leader>lwa', vim.lsp.buf.add_workspace_folder, 'Add workspace folder')
            map('<leader>lwr', vim.lsp.buf.remove_workspace_folder, 'Remove workspace folder')
            map(
                '<leader>lwl',
                function() print(vim.inspect(vim.lsp.buf.list_workspace_folders())) end,
                'List workspace folders'
            )

            map('<leader>gf', function() Formatting.format(ev.buf) end, 'Format document')
            -- In Visual mode `vim.lsp.buf.format()` formats the selection
            map('<leader>gF', function() vim.lsp.buf.format() end, 'Format selection', 'x')
            map('<leader>gs', vim.lsp.buf.document_symbol, 'Document symbols')
            map('<leader>gS', vim.lsp.buf.workspace_symbol, 'Workspace symbols')
            map('<leader>gL', vim.lsp.codelens.run, 'Run codelens')

            map('<leader>gb', function() gs.blame_line({ full = false }) end, 'Blame line')
            map('<leader>gd', gs.diffthis, 'Diff against index')
            map('<leader>gD', function() gs.diffthis('~') end, 'Diff against HEAD~')
            map('<leader>gt', gs.toggle_signs, 'Toggle signs')
            map('<leader>hp', gs.preview_hunk, 'Preview hunk')
            map('<leader>hs', ':Gitsigns stage_hunk<CR>', 'Stage/unstage hunk')
            map('<leader>hr', ':Gitsigns reset_hunk<CR>', 'Reset hunk', { 'n', 'x' })
            map('ih', gs.select_hunk, 'Inside hunk', { 'o', 'x' })

            -- In diff mode the keys keep their built-in meaning
            local nav = function(key, direction)
                map(key, function()
                    if vim.wo.diff then return vim.cmd.normal({ key, bang = true }) end
                    gs.nav_hunk(direction)
                end, direction .. ' hunk')
            end

            nav(']h', 'next')
            nav('[h', 'prev')
            nav(']H', 'last')
            nav('[H', 'first')
            -- Semantic tokens off on purpose: tree-sitter highlighting only
            local client = vim.lsp.get_client_by_id(ev.data.client_id)
            if client then client.server_capabilities.semanticTokensProvider = nil end
        end,
    })

    -- Keep buffer-disabled LSPs detached when `FileType` re-triggers auto-activation
    vim.api.nvim_create_autocmd('LspAttach', {
        group = lsp_augroup,
        callback = function(ev)
            local client = vim.lsp.get_client_by_id(ev.data.client_id)
            if not client or Lsp.buf_overrides(ev.buf)[client.name] ~= false then return end
            vim.schedule(function()
                if client.attached_buffers[ev.buf] then
                    vim.lsp.buf_detach_client(ev.buf, client.id)
                end
            end)
        end,
    })
end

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
    virtual_text = false,
    -- prefix = '●',
    -- spacing = 4,
    -- current_line = true,
    -- severity = { min = 'ERROR', max = 'ERROR' },
    -- },
    update_in_insert = false,
    severity_sort = true,
    float = { source = 'if_many' },
}

-- Use `later()` to avoid sourcing `vim.diagnostic` on startup
Config.later(function() vim.diagnostic.config(diagnostic_opts) end)

vim.lsp.inline_completion.enable()
vim.keymap.set('i', '<C-f>', function()
    if not vim.lsp.inline_completion.get() then return '<C-f>' end
end, { expr = true, desc = 'Accept inline completion' })

-- One TypeScript server: 'ts_ls' and 'tsgo' configs stay in 'lsp/' as alternatives
vim.lsp.enable({
    'lua_ls',
    'vtsls',
    'html',
    'cssls',
    'tailwindcss',
    'gopls',
    'basedpyright',
    'ruby_lsp',
    'jdtls',
    'jsonls',
    'sourcekit',
    'mpls',
    'taplo',
    'yamlls',
    'rust_analyzer',
    'harper_ls',
    -- 'copilot',
    -- 'clangd',
})

Config.now_if_args(setup_lsp)
Config.lsp = Lsp
