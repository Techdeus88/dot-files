-- ============================================================================
-- LSP, FORMATTING, & LINTING
-- ============================================================================
local M = {}
--- Resolves target into (filetype, bufnr)
--- @param target? string|number Filetype string or buffer number (0 for current buffer)
--- @return string|nil filetype
--- @return number|nil bufnr
function M.resolve_target(target)
    local bufnr = nil
    local filetype = nil

    if type(target) == 'number' then
        bufnr = (target == 0) and vim.api.nvim_get_current_buf() or target
        if vim.api.nvim_buf_is_valid(bufnr) then filetype = vim.bo[bufnr].filetype end
    elseif type(target) == 'string' and target ~= '' then
        filetype = target
        local cur = vim.api.nvim_get_current_buf()
        if vim.api.nvim_buf_is_valid(cur) and vim.bo[cur].filetype == filetype then bufnr = cur end
    else
        bufnr = vim.api.nvim_get_current_buf()
        if vim.api.nvim_buf_is_valid(bufnr) then filetype = vim.bo[bufnr].filetype end
    end

    return filetype, bufnr
end

--- Session-only enable/disable state for named tools (formatters, linters, LSPs).
--- Global state lives in `disabled`; per-buffer overrides live in `vim.b[bufnr][buf_var]`
--- as `name -> boolean` and take precedence over the global state.
--- @param buf_var string Buffer variable that holds the per-buffer overrides
--- @param is_globally_enabled? fun(name: string): boolean Custom global lookup
function M.session_toggles(buf_var, is_globally_enabled)
    local T = { disabled = {} }

    is_globally_enabled = is_globally_enabled or function(name) return not T.disabled[name] end

    --- @param bufnr? integer
    --- @return table<string, boolean>
    function T.buf_overrides(bufnr)
        if not bufnr or not vim.api.nvim_buf_is_valid(bufnr) then return {} end
        return vim.b[bufnr][buf_var] or {}
    end

    --- @param name string
    --- @param bufnr? integer When given, buffer overrides are considered
    --- @return boolean
    function T.is_enabled(name, bufnr)
        local override = T.buf_overrides(bufnr)[name]
        if override ~= nil then return override end
        return is_globally_enabled(name)
    end

    --- @param name string
    --- @param enabled boolean
    --- @param bufnr? integer Buffer to override; nil sets the global state and clears overrides
    function T.set_enabled(name, enabled, bufnr)
        if bufnr then
            local overrides = T.buf_overrides(bufnr)
            overrides[name] = enabled
            vim.b[bufnr][buf_var] = overrides
            return
        end
        T.disabled[name] = (not enabled) or nil
        for _, b in ipairs(vim.api.nvim_list_bufs()) do
            local overrides = T.buf_overrides(b)
            if overrides[name] ~= nil then
                overrides[name] = nil
                vim.b[b][buf_var] = overrides
            end
        end
    end

    return T
end

function M.diagnostics_available()
    local clients = vim.lsp.get_clients({ bufnr = 0 })
    local diagnostics = vim.lsp.protocol.Methods.textDocument_publishDiagnostics

    for _, cfg in pairs(clients) do
        if cfg:supports_method(diagnostics) then return true end
    end

    return false
end

-- Sourced from plugin/: share it through the Config global
Config.langs = M
--End-of-file--
