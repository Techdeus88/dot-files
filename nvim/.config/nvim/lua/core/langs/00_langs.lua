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

	if type(target) == "number" then
		bufnr = (target == 0) and vim.api.nvim_get_current_buf() or target
		if vim.api.nvim_buf_is_valid(bufnr) then
			filetype = vim.bo[bufnr].filetype
		end
	elseif type(target) == "string" and target ~= "" then
		filetype = target
		local cur = vim.api.nvim_get_current_buf()
		if
			vim.api.nvim_buf_is_valid(cur)
			and vim.bo[cur].filetype == filetype
		then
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

-- Executable name -> installed. Each `executable()` searches all of $PATH, and the
-- statusline asks for every formatter and linter on every redraw.
---@type table<string, boolean>
local installed = {}
local installed_path -- the $PATH those answers are for

vim.api.nvim_create_autocmd(
	{ "FocusGained", "TermLeave", "ShellCmdPost", "DirChanged" },
	{
		group = vim.api.nvim_create_augroup(
			"UserConfigInstalled",
			{ clear = true }
		),
		callback = function()
			installed = {}
		end,
	}
)

--- `executable()`, remembered until a tool could have been installed or removed
--- @param exe string
--- @return boolean
function M.is_installed(exe)
	local path = vim.env.PATH
	if path ~= installed_path then
		installed, installed_path = {}, path
	end
	if installed[exe] == nil then
		installed[exe] = vim.fn.executable(exe) == 1
	end
	return installed[exe]
end

--- Session-only enable/disable state for named tools (formatters, linters, LSPs).
--- Global state lives in `disabled`; per-buffer overrides live in `vim.b[bufnr][buf_var]`
--- as `name -> boolean` and take precedence over the global state.
--- @param buf_var string Buffer variable that holds the per-buffer overrides
--- @param is_globally_enabled? fun(name: string): boolean Custom global lookup
function M.session_toggles(buf_var, is_globally_enabled)
	local T = { disabled = {} }

	is_globally_enabled = is_globally_enabled
		or function(name)
			return not T.disabled[name]
		end

	--- @param bufnr? integer
	--- @return table<string, boolean>
	function T.buf_overrides(bufnr)
		if not bufnr or not vim.api.nvim_buf_is_valid(bufnr) then
			return {}
		end
		return vim.b[bufnr][buf_var] or {}
	end

	--- @param name string
	--- @param bufnr? integer When given, buffer overrides are considered
	--- @return boolean
	function T.is_enabled(name, bufnr)
		local override = T.buf_overrides(bufnr)[name]
		if override ~= nil then
			return override
		end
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

-- Servers never declare support for publishDiagnostics, so list the ones that don't send it
local without_diagnostics = { ["GitHub Copilot"] = true, copilot = true }

--- @param buf? integer
--- @return boolean
function M.diagnostics_available(buf)
	for _, client in ipairs(vim.lsp.get_clients({ bufnr = buf or 0 })) do
		if not without_diagnostics[client.name] then
			return true
		end
	end
	return false
end

-- PERFORMANCE: Cache severity lookup table at module level
local severity_to_key = {
	[vim.diagnostic.severity.ERROR] = "error",
	[vim.diagnostic.severity.WARN] = "warn",
	[vim.diagnostic.severity.INFO] = "info",
	[vim.diagnostic.severity.HINT] = "hint",
}

--- Get active LSP clients for buffer
---@param bufnr integer|nil Buffer number (current buffer if nil)
---@return table List of LSP clients
function M.get_clients(bufnr)
	bufnr = bufnr or vim.api.nvim_get_current_buf()
	return vim.lsp.get_clients({ bufnr = bufnr })
end

--- Check if client supports capability
---@param client table LSP client
---@param capability string Server capability key (e.g. "hoverProvider") or LSP method (e.g. "textDocument/hover")
---@param bufnr integer|nil
---@return boolean
function M.supports_capability(client, capability, bufnr)
	if not client then
		return false
	end
	-- LSP method name
	if capability:find("/", 1, true) then
		return client:supports_method(capability, bufnr or 0) == true
	end
	-- Server capability key
	local caps = client.server_capabilities or {}
	local value = caps[capability]
	return value ~= nil and value ~= false
end

-- Get a list of client capabilities
---@return table Client capabilities
function M.make_client_capabilities()
	local capabilities = vim.lsp.protocol.make_client_capabilities()
	if package.loaded["blink.cmp"] then
		local cmp_capabilities = require("blink.cmp").get_lsp_capabilities()
		capabilities =
			vim.tbl_deep_extend("force", capabilities, cmp_capabilities)
	end
	return capabilities
end

--- Get diagnostics for buffer
---@param bufnr integer|nil Buffer number (current buffer if nil)
---@param severity integer|nil Severity filter
---@return table List of diagnostics
function M.get_diagnostics(bufnr, severity)
	bufnr = bufnr or vim.api.nvim_get_current_buf()
	local opts = { bufnr = bufnr }

	if severity then
		opts.severity = severity
	end

	return vim.diagnostic.get(bufnr, opts)
end

--- Count diagnostics by severity
---@param bufnr integer|nil Buffer number (current buffer if nil)
---@return table Counts by severity
function M.count_diagnostics(bufnr)
	bufnr = bufnr or vim.api.nvim_get_current_buf()
	local diagnostics = M.get_diagnostics(bufnr)

	local counts = {
		error = 0,
		warn = 0,
		info = 0,
		hint = 0,
		total = #diagnostics,
	}

	-- PERFORMANCE: Use lookup table instead of chained if-else
	for _, diagnostic in ipairs(diagnostics) do
		local key = severity_to_key[diagnostic.severity]
		if key then
			counts[key] = counts[key] + 1
		end
	end

	return counts
end

--- Get workspace diagnostics summary
---@return table Workspace diagnostics summary
function M.get_workspace_diagnostics()
	-- PERFORMANCE OPTIMIZED: Native vim.diagnostic.count() + lookup table
	local by_buffer = {}
	local total_counts = { error = 0, warn = 0, info = 0, hint = 0, total = 0 }

	local buffers = vim.api.nvim_list_bufs()
	for _, bufnr in ipairs(buffers) do
		if vim.api.nvim_buf_is_loaded(bufnr) then
			local counts = vim.diagnostic.count(bufnr)
			if next(counts) then
				local buffer_counts =
					{ error = 0, warn = 0, info = 0, hint = 0, total = 0 }

				-- PERFORMANCE: Use lookup table instead of chained if-else
				for severity, count in pairs(counts) do
					local key = severity_to_key[severity]
					if key then
						buffer_counts[key] = count
						total_counts[key] = total_counts[key] + count
					end
					buffer_counts.total = buffer_counts.total + count
				end

				by_buffer[bufnr] = buffer_counts
				total_counts.total = total_counts.total + buffer_counts.total
			end
		end
	end

	return {
		by_buffer = by_buffer,
		total = total_counts,
		buffer_count = vim.tbl_count(by_buffer),
	}
end

--- Check if LSP server is enabled/running
---@param server_name string Server name
---@return boolean
function M.is_server_configured(server_name)
	local clients = vim.lsp.get_clients()
	for _, client in ipairs(clients) do
		if client.name == server_name then
			return true
		end
	end
	return false
end

--- Get all configured LSP servers
---@return table List of configured servers
function M.get_configured_servers()
	local servers = {}

	-- Check common servers that might be configured
	local common_servers = {
		"luals",
		"pyright",
		"ts_ls",
		"htmlls",
		"cssls",
		"jsonls",
		"texlab",
		"vtsls",
		"zuban",
		"gopls",
	}

	for _, server in ipairs(common_servers) do
		if M.is_server_configured(server) then
			table.insert(servers, server)
		end
	end

	return servers
end

return M
--End-of-file--
