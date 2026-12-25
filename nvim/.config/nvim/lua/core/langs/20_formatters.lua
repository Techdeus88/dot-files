-- ============================================================================
-- FORMATTING
-- ============================================================================
local Langs = require("core.langs.00_langs")
-- Exposed as `Config.formatting` (used by the statusline in 'plugin/ui/statusline.lua')
local Formatting = {}

-- Session-only enable/disable state (see `session_toggles`)
local formatter_toggles = Langs.session_toggles("disabled_formatters")
Formatting.is_enabled = formatter_toggles.is_enabled
Formatting.set_enabled = formatter_toggles.set_enabled
Formatting.buf_overrides = formatter_toggles.buf_overrides

-- Run state per buffer, for the statusline: bufnr -> name -> "running"|"failed".
-- A name is absent when idle; "failed" sticks until that formatter runs again.
local run_state = {}

--- @param bufnr integer
--- @param name string
--- @param state? "running"|"failed"
local function set_state(bufnr, name, state)
	run_state[bufnr] = run_state[bufnr] or {}
	if run_state[bufnr][name] == state then
		return
	end
	run_state[bufnr][name] = state
	vim.api.nvim_exec_autocmds("User", {
		pattern = "FormatterProgress",
		modeline = false,
		data = { buf = bufnr, name = name, state = state },
	})
end

--- @param bufnr integer
--- @param name string
--- @return "running"|"failed"|nil
function Formatting.state(bufnr, name)
	return run_state[bufnr] and run_state[bufnr][name]
end

--- @return boolean
function Formatting.any_running()
	for _, names in pairs(run_state) do
		for _, st in pairs(names) do
			if st == "running" then
				return true
			end
		end
	end
	return false
end

-- Upper bound for one formatter run; save is blocked while it runs
local FORMAT_TIMEOUT = 10000

--- Run a shell command to completion, keeping the event loop (and so the statusline
--- spinner) alive meanwhile, unlike `SystemObj:wait()`
--- @return vim.SystemCompleted
local function run_blocking(cmd, opts)
	local result
	local ok, proc = pcall(vim.system, cmd, opts, function(obj)
		result = obj
	end)
	if not ok then
		return { code = -1, signal = 0, stderr = tostring(proc) }
	end
	if
		not vim.wait(FORMAT_TIMEOUT, function()
			return result ~= nil
		end, 20)
	then
		proc:kill(9)
		return { code = -1, signal = 9, stderr = "timed out" }
	end
	return result
end

-- User-configurable: filetype -> shell command (stdin/stdout) or list of commands
Formatting.formatters = {
	lua = { "stylua --respect-ignores --stdin-filepath % -" },
	javascript = "oxfmt --stdin-filepath %",
	typescript = "oxfmt --stdin-filepath %",
	javascriptreact = "oxfmt --stdin-filepath %",
	typescriptreact = "oxfmt --stdin-filepath %",
	json = "prettier --stdin-filepath %",
	go = { "goimports", "golines", "gofumpt" },
	python = {
		"isort --profile black --filename % -",
		"black --quiet --stdin-filename % -",
	},
	sh = { "shfmt -i 2 -ci" },
	yaml = { "prettier --stdin-filepath %" },
	markdown = { "prettier --stdin-filepath %" },
}

--- Extract the executable binary name from a command string or table
--- @param item string|table
--- @return string|nil exe Binary executable name
--- @return string cmd Full command string
--- @return string name Display name
local function parse_formatter_item(item)
	local cmd_str = type(item) == "string" and item or (item.cmd or "")
	local exe = cmd_str:match("^%s*(%S+)")
	local name = (type(item) == "table" and item.name)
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
---   type = "external"|"lsp"|"formatprg", active = boolean, enabled = boolean }
function Formatting.list_formatters(filetype_or_bufnr, opts)
	opts = opts or {}
	local filetype, bufnr = Langs.resolve_target(filetype_or_bufnr)
	if not filetype or filetype == "" then
		return {}
	end

	local external_formatters = {}
	local raw = Formatting.formatters[filetype]
	-- Disabled formatters are listed with `all`, but never count as active
	local n_external, n_lsp = 0, 0

	if raw then
		local cmds = type(raw) == "table" and raw or { raw }
		for _, item in ipairs(cmds) do
			local exe, cmd_str, name = parse_formatter_item(item)
			if exe then
				local enabled = Formatting.is_enabled(name, bufnr)
				if enabled then
					n_external = n_external + 1
				end
				table.insert(external_formatters, {
					name = name,
					cmd = cmd_str,
					available = Langs.is_installed(exe),
					type = "external",
					active = enabled,
					enabled = enabled,
				})
			end
		end
	end

	local lsp_formatters = {}
	local checked_clients = {}

	if bufnr and vim.api.nvim_buf_is_valid(bufnr) then
		for _, client in ipairs(vim.lsp.get_clients({ bufnr = bufnr })) do
			if
				client:supports_method("textDocument/formatting")
				or client:supports_method("textDocument/rangeFormatting")
			then
				if not checked_clients[client.name] then
					checked_clients[client.name] = true
					local enabled = Formatting.is_enabled(client.name, bufnr)
					if enabled then
						n_lsp = n_lsp + 1
					end
					table.insert(lsp_formatters, {
						name = client.name,
						available = true,
						type = "lsp",
						active = enabled and n_external == 0,
						enabled = enabled,
					})
				end
			end
		end
	else
		for _, client in ipairs(vim.lsp.get_clients()) do
			local ok_cfg, config = pcall(function()
				return vim.lsp.config[client.name]
			end)
			local fts = ok_cfg and config and config.filetypes or {}
			if
				vim.tbl_contains(fts, filetype)
				and (
					client:supports_method("textDocument/formatting")
					or client:supports_method("textDocument/rangeFormatting")
				)
			then
				if not checked_clients[client.name] then
					checked_clients[client.name] = true
					local enabled = Formatting.is_enabled(client.name, bufnr)
					if enabled then
						n_lsp = n_lsp + 1
					end
					table.insert(lsp_formatters, {
						name = client.name,
						available = true,
						type = "lsp",
						active = enabled and n_external == 0,
						enabled = enabled,
					})
				end
			end
		end
	end

	local formatprg_formatters = {}
	if bufnr and vim.api.nvim_buf_is_valid(bufnr) then
		local prg = vim.bo[bufnr].formatprg
		if prg and prg ~= "" then
			local exe = prg:match("^%s*(%S+)") or prg
			local name = vim.fs.basename(exe)
			local enabled = Formatting.is_enabled(name, bufnr)
			table.insert(formatprg_formatters, {
				name = name,
				cmd = prg,
				available = Langs.is_installed(exe),
				type = "formatprg",
				active = enabled and n_external == 0 and n_lsp == 0,
				enabled = enabled,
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
	-- 2. Fallback to attached LSP formatters
	-- 3. Fallback to formatprg
	for _, group in ipairs({
		external_formatters,
		lsp_formatters,
		formatprg_formatters,
	}) do
		local active = vim.tbl_filter(function(f)
			return f.active
		end, group)
		if #active > 0 then
			return active
		end
	end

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

--- Replace only the changed hunks, so marks, extmarks and folds outside them survive
--- @param bufnr integer
--- @param old string[]
--- @param new string[]
local function apply_lines(bufnr, old, new)
	local hunks = vim.text.diff(
		table.concat(old, "\n") .. "\n",
		table.concat(new, "\n") .. "\n",
		{ result_type = "indices" }
	) --[[@as integer[][] ]]
	-- Bottom-up, so earlier hunks keep their line numbers
	for i = #hunks, 1, -1 do
		local start_a, count_a, start_b, count_b = unpack(hunks[i])
		local replacement = vim.list_slice(new, start_b, start_b + count_b - 1)
		-- A zero count means "insert after line start_a"
		local first = count_a == 0 and start_a or start_a - 1
		vim.api.nvim_buf_set_lines(
			bufnr,
			first,
			first + count_a,
			false,
			replacement
		)
	end
end

--- Format a buffer natively using configured external tools or LSP fallback.
--- @param bufnr? integer Buffer number (defaults to current buffer)
function Formatting.format(bufnr)
	if bufnr == nil or bufnr == 0 then
		bufnr = vim.api.nvim_get_current_buf()
	end
	if not vim.api.nvim_buf_is_valid(bufnr) or not vim.bo[bufnr].modifiable then
		return
	end

	local ft = vim.bo[bufnr].filetype
	local raw = Formatting.formatters[ft]
	local cmds = vim.tbl_filter(function(item)
		return Formatting.is_enabled(
			select(3, parse_formatter_item(item)),
			bufnr
		)
	end, type(raw) == "table" and raw or { raw })

	if #cmds > 0 then
		local bufname = vim.api.nvim_buf_get_name(bufnr)
		local lines = vim.api.nvim_buf_get_lines(bufnr, 0, -1, false)
		local text = table.concat(lines, "\n") .. "\n"

		for _, item in ipairs(cmds) do
			local exe, cmd_str, name = parse_formatter_item(item)
			if exe and vim.fn.executable(exe) == 0 then
				set_state(bufnr, name, "failed")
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
			local target_name = bufname ~= "" and bufname or ("stdin." .. ft)
			local resolved = cmd_str:gsub("%%", function()
				return vim.fn.shellescape(target_name)
			end)
			-- Only stdout is the formatted text; stderr would end up in the buffer
			set_state(bufnr, name, "running")
			local res = run_blocking(
				{ vim.o.shell, vim.o.shellcmdflag, resolved },
				{ stdin = text, text = true }
			)

			if res.code ~= 0 then
				set_state(bufnr, name, "failed")
				vim.notify(
					string.format(
						"[formatter] '%s' failed with exit code %d:\n%s",
						exe or cmd_str,
						res.code,
						res.stderr or ""
					),
					vim.log.levels.ERROR
				)
				return
			end

			-- Empty output from a "successful" run would erase the buffer: skip instead
			if (res.stdout or "") == "" and table.concat(lines):match("%S") then
				set_state(bufnr, name, "failed")
				vim.notify(
					string.format(
						"[formatter] '%s' returned no output; buffer left unchanged",
						exe or cmd_str
					),
					vim.log.levels.WARN
				)
				return
			end
			set_state(bufnr, name, nil)
			text = res.stdout
		end

		local formatted = vim.split(text, "\n", { plain = true })
		if formatted[#formatted] == "" then
			table.remove(formatted)
		end
		apply_lines(bufnr, lines, formatted)
		return
	end

	-- Fall back to formatprg if configured
	local prg = vim.bo[bufnr].formatprg
	if prg and prg ~= "" then
		local exe = prg:match("^%s*(%S+)") or prg
		if
			vim.fn.executable(exe) == 1
			and Formatting.is_enabled(vim.fs.basename(exe), bufnr)
		then
			local name = vim.fs.basename(exe)
			set_state(bufnr, name, "running")
			local view = vim.fn.winsaveview()
			local ok = pcall(vim.cmd, "normal! gggqG")
			vim.fn.winrestview(view)
			set_state(bufnr, name, not ok and "failed" or nil)
			return
		end
	end

	-- Fall back to LSP formatting with a single client, preferring language servers over
	-- the generic ones that also format (html, css, json) attached alongside them
	local generic = { html = true, cssls = true, jsonls = true }
	local candidates = vim.tbl_filter(function(cl)
		return cl:supports_method("textDocument/formatting")
			and Formatting.is_enabled(cl.name, bufnr)
	end, vim.lsp.get_clients({ bufnr = bufnr }))
	table.sort(candidates, function(a, b)
		return not generic[a.name] and generic[b.name] or false
	end)
	local chosen = candidates[1]
	if chosen then
		set_state(bufnr, chosen.name, "running")
		local ok = pcall(
			vim.lsp.buf.format,
			{ bufnr = bufnr, async = false, id = chosen.id }
		)
		set_state(bufnr, chosen.name, not ok and "failed" or nil)
	end
end

-- Autocommand for auto-formatting on save
local format_augroup =
	vim.api.nvim_create_augroup("UserConfigFormatting", { clear = true })
-- vim.api.nvim_create_autocmd("BufWritePre", {
-- 	group = format_augroup,
-- 	callback = function(args)
-- 		Formatting.format(args.buf)
-- 	end,
-- })
vim.api.nvim_create_autocmd({ "BufWipeout", "BufDelete" }, {
	group = format_augroup,
	callback = function(args)
		run_state[args.buf] = nil
	end,
})

-- User commands
vim.api.nvim_create_user_command("Formatters", function(opts)
	local target = (opts.args and opts.args ~= "") and opts.args or 0
	local ft = Langs.resolve_target(target)
	local all_formatters = Formatting.list_all_formatters(target)

	if #all_formatters == 0 then
		vim.notify(
			string.format(
				"No formatters configured or available for filetype '%s'",
				ft or ""
			),
			vim.log.levels.INFO
		)
		return
	end

	local lines = { string.format("Formatters for '%s':", ft) }
	for _, f in ipairs(all_formatters) do
		local status = f.available and "available" or "unavailable"
		local active_tag = f.active and ", active" or ""
		local detail = f.cmd and string.format(" (%s)", f.cmd) or ""
		table.insert(
			lines,
			string.format(
				"  • %s [%s]%s - %s%s",
				f.name,
				f.type,
				detail,
				status,
				active_tag
			)
		)
	end
	vim.notify(table.concat(lines, "\n"), vim.log.levels.INFO)
end, {
	nargs = "?",
	complete = "filetype",
	desc = "List all formatters for a filetype or current buffer",
})

vim.api.nvim_create_user_command("Format", function()
	Formatting.format(0)
end, { desc = "Format current buffer natively" })

local async = vim.async

function Formatting.async_format_buffer(bufnr)
	async.run(function()
		print("Formatting buffer " .. bufnr .. " asynchronously...")
		local tick = vim.api.nvim_buf_get_changedtick(bufnr)
		local lines = vim.api.nvim_buf_get_lines(bufnr, 0, -1, false)
		local input = table.concat(lines, "\n")

		local obj = async.await(
			3,
			vim.system,
			{ "stylua", "-" },
			{ stdin = input }
		)
		if obj.code ~= 0 then
			return
		end

		async.await(1, vim.schedule)

		-- Abort if the buffer closed or you typed while stylua was running
		if
			not vim.api.nvim_buf_is_valid(bufnr)
			or vim.api.nvim_buf_get_changedtick(bufnr) ~= tick
		then
			return
		end

		-- Trim trailing newline added by stylua stdout so we don't add an extra blank line
		local new_lines =
			vim.split(obj.stdout:gsub("\n$", ""), "\n", { plain = true })
		vim.api.nvim_buf_set_lines(bufnr, 0, -1, false, new_lines)

		-- Save the formatted changes without re-triggering BufWritePost
		vim.cmd("silent noautocmd write")
		print("Buffer " .. bufnr .. " formatted and saved.")
	end)
end

vim.api.nvim_create_autocmd("BufWritePost", {
	group = format_augroup,
	pattern = "*.lua",
	callback = function(args)
		Formatting.async_format_buffer(args.buf)
	end,
})

return Formatting
