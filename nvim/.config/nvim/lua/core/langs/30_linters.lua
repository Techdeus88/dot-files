-- ============================================================================
-- LINTING
-- ============================================================================

local Langs = require("core.langs.00_langs")
-- Exposed as `Config.linting` (used by the statusline in 'plugin/ui/statusline.lua')
local Linting = {}

-- Session-only enable/disable state (see `session_toggles`)
local linter_toggles = Langs.session_toggles("disabled_linters")
Linting.is_enabled = linter_toggles.is_enabled
Linting.buf_overrides = linter_toggles.buf_overrides

-- User-configurable: filetype -> linter name or list of linter names
Linting.linters_by_ft = {
	lua = { "luacheck" },
	javascript = { "oxlint" },
	typescript = { "oxlint" },
	javascriptreact = { "oxlint" },
	typescriptreact = { "oxlint" },
	go = { "golangci-lint" },
	python = { "ruff" },
	sh = { "shellcheck" },
	bash = { "shellcheck" },
	yaml = { "yamllint" },
	markdown = { "markdownlint" },
	dockerfile = { "hadolint" },
	html = { "htmlhint" },
	css = { "stylelint" },
}

-- Alias for convenience
Linting.linters = Linting.linters_by_ft

-- Track currently running background lint jobs: "bufnr:linter_name" -> SystemCompleted/Process
local running_jobs = {}

--- Tell the statusline a lint job started or stopped
--- @param bufnr integer
--- @param name string
--- @param running boolean
local function notify_progress(bufnr, name, running)
	vim.api.nvim_exec_autocmds("User", {
		pattern = "LinterProgress",
		modeline = false,
		data = { buf = bufnr, name = name, running = running },
	})
end

--- @param bufnr integer
--- @param name string
--- @return boolean
function Linting.is_running(bufnr, name)
	return running_jobs[bufnr .. ":" .. name] ~= nil
end

-- What went wrong in the last run, by job key; cleared when the linter works again
local failures = {}

--- @param bufnr integer
--- @param name string
--- @return string|nil message
function Linting.failure(bufnr, name)
	return failures[bufnr .. ":" .. name]
end

--- @return table<string, string> messages by linter name
function Linting.failures()
	local by_name = {}
	for key, message in pairs(failures) do
		by_name[key:match(":(.*)$")] = message
	end
	return by_name
end

--- Linters exit non-zero when they find issues, so a failure is an exit code without any
--- @param linter table
--- @param obj vim.SystemCompleted
--- @param found integer
--- @return string|nil message
local function failure_message(linter, obj, found)
	if obj.code == 0 or found > 0 then
		return
	end
	local stdout = vim.trim(obj.stdout or "")
	local unreadable = linter.json and not pcall(vim.json.decode, stdout)
	if stdout ~= "" and not unreadable then
		return
	end
	local message = vim.trim(obj.stderr or "")
	if message == "" then
		message = stdout
	end
	return message ~= "" and message or ("exit code " .. obj.code)
end

--- Remember a failure and report it once, not on every save
--- @param job_key string
--- @param name string
--- @param message string|nil
local function set_failure(job_key, name, message)
	local known = failures[job_key] == message
	failures[job_key] = message
	if message and not known then
		vim.notify(
			("[linter] '%s' failed:\n%s"):format(name, message),
			vim.log.levels.ERROR
		)
	end
end

--- @return boolean
function Linting.any_running()
	return next(running_jobs) ~= nil
end

-- ============================================================================
-- BUILT-IN PARSERS
-- ============================================================================
--
local function parse_oxlint_json(output, bufnr)
	local ok, data = pcall(vim.json.decode, output)
	if not ok or type(data) ~= "table" then
		return {}
	end
	local sev = vim.diagnostic.severity
	local map = { error = sev.ERROR, warning = sev.WARN, advice = sev.HINT }
	local diagnostics = {}
	for _, d in ipairs(data.diagnostics or {}) do
		local span = d.labels and d.labels[1] and d.labels[1].span or {}
		local lnum = math.max(0, (span.line or 1) - 1)
		local col = math.max(0, (span.column or 1) - 1)
		table.insert(diagnostics, {
			bufnr = bufnr,
			lnum = lnum,
			col = col,
			end_lnum = lnum,
			end_col = col + (span.length or 1),
			severity = map[d.severity] or sev.WARN,
			message = d.help and (d.message .. "\n" .. d.help) or d.message,
			code = d.code,
			source = "oxlint",
		})
	end
	return diagnostics
end

--- Parse eslint / eslint_d JSON output
--- @param output string
--- @param bufnr number
--- @return table[] List of diagnostics
local function parse_eslint_json(output, bufnr)
	local ok, data = pcall(vim.json.decode, output)
	if not ok or type(data) ~= "table" then
		return {}
	end

	local diagnostics = {}
	for _, file_res in ipairs(data) do
		local messages = file_res.messages or {}
		for _, msg in ipairs(messages) do
			local lnum = math.max(0, (msg.line or 1) - 1)
			local col = math.max(0, (msg.column or 1) - 1)
			local end_lnum = msg.endLine and math.max(0, msg.endLine - 1)
				or lnum
			local end_col = msg.endColumn and math.max(0, msg.endColumn - 1)
				or col
			local severity = (msg.severity == 2)
					and vim.diagnostic.severity.ERROR
				or vim.diagnostic.severity.WARN

			table.insert(diagnostics, {
				bufnr = bufnr,
				lnum = lnum,
				col = col,
				end_lnum = end_lnum,
				end_col = end_col,
				severity = severity,
				message = msg.message or "",
				source = "eslint",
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
	if not ok or type(data) ~= "table" then
		return {}
	end

	local comments = data.comments or data
	if type(comments) ~= "table" then
		return {}
	end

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
		local end_col = item.endColumn and math.max(0, item.endColumn - 1)
			or col
		local severity = level_map[item.level] or vim.diagnostic.severity.WARN

		table.insert(diagnostics, {
			bufnr = bufnr,
			lnum = lnum,
			col = col,
			end_lnum = end_lnum,
			end_col = end_col,
			severity = severity,
			message = item.message or "",
			source = "shellcheck",
			code = item.code and ("SC" .. tostring(item.code)) or nil,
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
	if not ok or type(data) ~= "table" then
		return {}
	end

	local diagnostics = {}
	for _, item in ipairs(data) do
		local loc = item.location or {}
		local end_loc = item.end_location or {}
		local lnum = math.max(0, (loc.row or 1) - 1)
		local col = math.max(0, (loc.column or 1) - 1)
		local end_lnum = end_loc.row and math.max(0, end_loc.row - 1) or lnum
		local end_col = end_loc.column and math.max(0, end_loc.column - 1)
			or col

		local code = item.code or ""
		local severity = vim.diagnostic.severity.WARN
		if code:match("^[EF]") then
			severity = vim.diagnostic.severity.ERROR
		end

		table.insert(diagnostics, {
			bufnr = bufnr,
			lnum = lnum,
			col = col,
			end_lnum = end_lnum,
			end_col = end_col,
			severity = severity,
			message = item.message or "",
			source = "ruff",
			code = (code ~= "") and code or nil,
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
	for line in output:gmatch("[^\r\n]+") do
		local lnum, col, end_col, code, msg =
			line:match(":(%d+):(%d+)%-(%d+): %(([A-Z]%d+)%) (.*)$")
		if not lnum then
			lnum, col, code, msg =
				line:match(":(%d+):(%d+): %(([A-Z]%d+)%) (.*)$")
		end

		if lnum and col and msg then
			local row = math.max(0, tonumber(lnum) - 1)
			local c = math.max(0, tonumber(col) - 1)
			local ec = end_col and math.max(0, tonumber(end_col)) or (c + 1)
			local severity = (code and code:sub(1, 1) == "E")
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
				source = "luacheck",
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
	local bufname = vim.api.nvim_buf_get_name(bufnr)
	local real_bufname = vim.uv.fs_realpath(bufname)
		or vim.fs.normalize(bufname)
	for line in output:gmatch("[^\r\n]+") do
		local file, lnum, col, msg = line:match("^([^:]+):(%d+):(%d+): (.*)$")
		local real_file = file
			and (vim.uv.fs_realpath(file) or vim.fs.normalize(file))
		if lnum and col and msg and real_file == real_bufname then
			local rule = msg:match("%(([%w_%-]+)%)$")
			local clean_msg = rule and msg:gsub("%s*%([%w_%-]+%)$", "") or msg
			table.insert(diagnostics, {
				bufnr = bufnr,
				lnum = math.max(0, tonumber(lnum) - 1),
				col = math.max(0, tonumber(col) - 1),
				severity = vim.diagnostic.severity.WARN,
				message = clean_msg,
				source = "golangci-lint",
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
	for line in output:gmatch("[^\r\n]+") do
		local lnum, col, sev, msg, rule =
			line:match("^[^:]+:(%d+):(%d+): %[(%a+)%] (.*) %((.*)%)$")
		if not lnum then
			lnum, col, sev, msg =
				line:match("^[^:]+:(%d+):(%d+): %[(%a+)%] (.*)$")
		end

		if lnum and col and msg then
			local severity = (sev == "error") and vim.diagnostic.severity.ERROR
				or vim.diagnostic.severity.WARN
			table.insert(diagnostics, {
				bufnr = bufnr,
				lnum = math.max(0, tonumber(lnum) - 1),
				col = math.max(0, tonumber(col) - 1),
				severity = severity,
				message = msg,
				source = "yamllint",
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
	if not ok or type(data) ~= "table" then
		return {}
	end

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
			message = item.message or "",
			source = "hadolint",
			code = item.code,
		})
	end
	return diagnostics
end

local generic_severities = {
	error = vim.diagnostic.severity.ERROR,
	fatal = vim.diagnostic.severity.ERROR,
	warning = vim.diagnostic.severity.WARN,
	warn = vim.diagnostic.severity.WARN,
	info = vim.diagnostic.severity.INFO,
	note = vim.diagnostic.severity.INFO,
	hint = vim.diagnostic.severity.HINT,
	style = vim.diagnostic.severity.HINT,
}

--- Split a leading `error:` or `[error]` off a message, or read a trailing `[error]` or `[error/rule]`
--- @param msg string
--- @return integer severity, string msg
local function split_severity(msg)
	local word, rest = msg:match("^%[(%a+)%]%s*:?%s*(.+)$")
	if not word then
		word, rest = msg:match("^(%a+):%s*(.+)$")
	end
	local severity = word and generic_severities[word:lower()]
	if severity then
		return severity, rest
	end

	for _, pattern in ipairs({ "%[(%a+)/?[^%]]*%]$", "^%a+" }) do
		word = msg:match(pattern)
		severity = word and generic_severities[word:lower()]
		if severity then
			return severity, msg
		end
	end
	return vim.diagnostic.severity.WARN, msg
end

--- Parse markdownlint output: `stdin:1:1 error MD018/no-missing-space-atx ...` (column optional)
--- @param output string
--- @param bufnr number
--- @return table[] List of diagnostics
local function parse_markdownlint(output, bufnr)
	local diagnostics = {}
	for line in output:gmatch("[^\r\n]+") do
		local lnum, col, level, msg =
			line:match("^[^:]+:(%d+):?(%d*)%s+(%a+)%s+(MD%d+.*)$")
		if lnum then
			local row = tonumber(lnum) - 1
			local c = math.max(0, (tonumber(col) or 1) - 1)
			table.insert(diagnostics, {
				bufnr = bufnr,
				lnum = row,
				col = c,
				end_lnum = row,
				end_col = c + 1,
				severity = generic_severities[level]
					or vim.diagnostic.severity.WARN,
				message = msg,
				source = "markdownlint",
			})
		end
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
	for line in output:gmatch("[^\r\n]+") do
		local _, lnum, col, msg = line:match("^([^:]+):(%d+):(%d+):%s*(.*)$")
		if not lnum then
			_, lnum, msg = line:match("^([^:]+):(%d+):%s*(.*)$")
			col = 1
		end

		if lnum and msg and msg ~= "" then
			local severity, text = split_severity(msg)
			local row = math.max(0, tonumber(lnum) - 1)
			local c = math.max(0, tonumber(col or 1) - 1)
			table.insert(diagnostics, {
				bufnr = bufnr,
				lnum = row,
				col = c,
				end_lnum = row,
				end_col = c + 1,
				severity = severity,
				message = text,
				source = source_name or "linter",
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
		cmd = "luacheck",
		args = { "--formatter", "plain", "--codes", "--ranges", "-" },
		stdin = true,
		parser = parse_luacheck,
	},
	selene = {
		cmd = "selene",
		args = { "--display-style", "quiet", "-" },
		stdin = true,
		parser = function(output, bufnr)
			return parse_generic(output, bufnr, "selene")
		end,
	},
	oxlint = {
		json = true,
		cmd = "oxlint",
		args = function(_, filepath)
			return { "-f", "json", filepath }
		end,
		stdin = false,
		parser = parse_oxlint_json,
	},
	eslint_d = {
		json = true,
		cmd = "eslint_d",
		args = function(_, filepath)
			return { "-f", "json", "--stdin", "--stdin-filename", filepath }
		end,
		stdin = true,
		parser = parse_eslint_json,
	},
	eslint = {
		json = true,
		cmd = "eslint",
		args = function(_, filepath)
			return { "-f", "json", "--stdin", "--stdin-filename", filepath }
		end,
		stdin = true,
		parser = parse_eslint_json,
	},
	biome = {
		cmd = "biome",
		args = function(_, filepath)
			return { "lint", "--reporter=json", "--stdin-file-path", filepath }
		end,
		stdin = true,
		parser = function(output, bufnr)
			return parse_generic(output, bufnr, "biome")
		end,
	},
	-- v2 flags; runs on the package and keeps only this file's issues (see `cwd` below)
	["golangci-lint"] = {
		cmd = "golangci-lint",
		args = {
			"run",
			"--output.text.path=stdout",
			"--output.text.print-issued-lines=false",
			"--output.text.colors=false",
			"--show-stats=false",
			"--path-mode=abs",
		},
		stdin = false,
		cwd = function(filepath)
			return vim.fs.root(filepath, "go.mod")
		end,
		parser = parse_golangci_lint,
	},
	ruff = {
		json = true,
		cmd = "ruff",
		args = function(_, filepath)
			return {
				"check",
				"--output-format=json",
				"--stdin-filename",
				filepath,
				"-",
			}
		end,
		stdin = true,
		parser = parse_ruff_json,
	},
	flake8 = {
		cmd = "flake8",
		args = function(_, filepath)
			return { "--format=default", "--stdin-display-name", filepath, "-" }
		end,
		stdin = true,
		parser = function(output, bufnr)
			return parse_generic(output, bufnr, "flake8")
		end,
	},
	mypy = {
		cmd = "mypy",
		args = {
			"--show-column-numbers",
			"--hide-error-context",
			"--no-color-output",
		},
		stdin = false,
		parser = function(output, bufnr)
			return parse_generic(output, bufnr, "mypy")
		end,
	},
	shellcheck = {
		json = true,
		cmd = "shellcheck",
		args = { "-f", "json", "-" },
		stdin = true,
		parser = parse_shellcheck_json,
	},
	yamllint = {
		cmd = "yamllint",
		args = { "-f", "parsable", "-" },
		stdin = true,
		parser = parse_yamllint,
	},
	hadolint = {
		json = true,
		cmd = "hadolint",
		args = { "-f", "json", "-" },
		stdin = true,
		parser = parse_hadolint_json,
	},
	markdownlint = {
		cmd = "markdownlint",
		args = { "--stdin" },
		stdin = true,
		parser = parse_markdownlint,
	},
	htmlhint = {
		cmd = "htmlhint",
		args = { "--format=unix", "stdin" },
		stdin = true,
		parser = function(output, bufnr)
			return parse_generic(output, bufnr, "htmlhint")
		end,
	},
	stylelint = {
		cmd = "stylelint",
		args = { "--formatter=unix", "--stdin" },
		stdin = true,
		parser = function(output, bufnr)
			return parse_generic(output, bufnr, "stylelint")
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
	if type(item) == "table" then
		local name = item.name or item.cmd or "custom"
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
			json = known_cfg.json,
			cwd = known_cfg.cwd,
			available = vim.fn.executable(exe) == 1,
			active = true,
		}
	end

	local exe = name:match("^%s*(%S+)") or name
	return {
		name = name,
		exe = exe,
		cmd = name,
		args = {},
		stdin = false,
		parser = function(out, b)
			return parse_generic(out, b, name)
		end,
		available = vim.fn.executable(exe) == 1,
		active = true,
	}
end

--- List linters for a given filetype or buffer.
--- @param filetype_or_bufnr? string|number Filetype string or buffer number (defaults to current buffer).
--- @param opts? table Options: { all = boolean }
--- @return table[] Array of linters: { name = string, exe = string, available = boolean, active = boolean,
---   enabled = boolean, cmd = string, stdin = boolean }
function Linting.list_linters(filetype_or_bufnr, opts)
	opts = opts or {}
	local filetype, bufnr = Langs.resolve_target(filetype_or_bufnr)
	if not filetype or filetype == "" then
		return {}
	end

	local raw = Linting.linters_by_ft[filetype]
	if not raw then
		return {}
	end

	local items = (type(raw) == "table") and raw or { raw }
	local result = {}

	for _, item in ipairs(items) do
		local linter = parse_linter_item(item)
		linter.enabled = Linting.is_enabled(linter.name, bufnr)
		linter.active = linter.enabled
		if opts.all or linter.active then
			table.insert(result, linter)
		end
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
		if l.available then
			table.insert(available, l)
		end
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
	local delimiter = opts.delimiter or ", "
	local show_empty = opts.show_empty or false
	local icon = opts.icon or ""
	local indicator = (opts.indicator ~= false)

	local filetype, bufnr = Langs.resolve_target(filetype_or_bufnr)
	if not filetype or filetype == "" then
		return show_empty and "no linters" or ""
	end

	local linters = Linting.list_linters(bufnr or filetype)
	if #linters == 0 then
		return show_empty and "no linters" or ""
	end

	local names = {}
	for _, l in ipairs(linters) do
		if not available_only or l.available then
			local label = l.name
			if not l.available then
				label = label .. " (unavailable)"
			elseif
				indicator
				and bufnr
				and running_jobs[bufnr .. ":" .. l.name]
			then
				label = label .. "*"
			end
			table.insert(names, label)
		end
	end

	if #names == 0 then
		return show_empty and "no linters" or ""
	end

	return icon .. table.concat(names, delimiter)
end

--- Alias for statusline wrapper
Linting.linter_status = Linting.statusline

--- Structured status information for custom statuslines
--- @param filetype_or_bufnr? string|number
--- @return table { names: string[], total: number, available: number, running: boolean, text: string }
function Linting.get_status(filetype_or_bufnr)
	local _, bufnr = Langs.resolve_target(filetype_or_bufnr)
	local all = Linting.list_linters(filetype_or_bufnr)
	local available = {}
	local is_running = false

	for _, l in ipairs(all) do
		if l.available then
			table.insert(available, l.name)
		end
		if bufnr and running_jobs[bufnr .. ":" .. l.name] then
			is_running = true
		end
	end

	return {
		names = available,
		total = #all,
		available = #available,
		running = is_running,
		text = table.concat(available, ", "),
	}
end

-- ============================================================================
-- LINTING EXECUTION
-- ============================================================================

--- Clear all linting diagnostics for a buffer.
--- @param bufnr? integer Buffer number (defaults to current buffer)
function Linting.clear(bufnr)
	if bufnr == nil or bufnr == 0 then
		bufnr = vim.api.nvim_get_current_buf()
	end
	if not vim.api.nvim_buf_is_valid(bufnr) then
		return
	end

	local all = Linting.list_linters(bufnr, { all = true })
	for _, l in ipairs(all) do
		local ns = vim.api.nvim_create_namespace("user_lint_" .. l.name)
		vim.diagnostic.reset(ns, bufnr)
	end
end

--- Lint a buffer asynchronously using configured available linters.
--- @param bufnr? integer Buffer number (defaults to current buffer)
--- @param opts? table Options: { on_complete = function(diagnostics_by_linter) }
function Linting.lint(bufnr, opts)
	opts = opts or {}
	if bufnr == nil or bufnr == 0 then
		bufnr = vim.api.nvim_get_current_buf()
	end
	if not vim.api.nvim_buf_is_valid(bufnr) then
		return
	end

	-- Skip non-normal buffers (e.g. terminals, help, quickfix)
	local buftype = vim.bo[bufnr].buftype
	if buftype ~= "" then
		return
	end

	local ft = vim.bo[bufnr].filetype
	if not ft or ft == "" then
		return
	end

	local linters = Linting.get_available_linters(bufnr)
	if #linters == 0 then
		return
	end

	local filepath = vim.api.nvim_buf_get_name(bufnr)
	local lines = vim.api.nvim_buf_get_lines(bufnr, 0, -1, false)
	local content = table.concat(lines, "\n")
		.. (vim.bo[bufnr].endofline and "\n" or "")
	local default_cwd = (filepath ~= "") and vim.fs.dirname(filepath)
		or vim.fn.getcwd()

	for _, linter in ipairs(linters) do
		local job_key = bufnr .. ":" .. linter.name

		-- Cancel previous pending job for this buffer and linter to prevent race conditions
		if running_jobs[job_key] then
			pcall(function()
				running_jobs[job_key]:kill(9)
			end)
			running_jobs[job_key] = nil
		end

		-- If linter cannot operate on stdin and buffer has no saved path on disk, skip
		if
			not linter.stdin
			and (filepath == "" or vim.fn.filereadable(filepath) == 0)
		then
			goto continue
		end

		-- Build arguments
		local args = {}
		if type(linter.args) == "function" then
			args = linter.args(bufnr, filepath)
		elseif type(linter.args) == "table" then
			for _, arg in ipairs(linter.args) do
				if arg == "%filepath" or arg == "%" then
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

		local ns = vim.api.nvim_create_namespace("user_lint_" .. linter.name)

		local job
		local cwd = linter.cwd and linter.cwd(filepath) or default_cwd
		job = vim.system(cmd, {
			stdin = linter.stdin and content or nil,
			text = true,
			cwd = cwd,
		}, function(obj)
			vim.schedule(function()
				-- A newer run replaced (and killed) this one: leave its results alone
				if running_jobs[job_key] ~= job then
					return
				end
				running_jobs[job_key] = nil
				notify_progress(bufnr, linter.name, false)
				if obj.signal ~= 0 or not vim.api.nvim_buf_is_valid(bufnr) then
					return
				end

				-- JSON reporters break if stderr noise is mixed into the document
				local output = linter.json and (obj.stdout or "")
					or ((obj.stdout or "") .. "\n" .. (obj.stderr or ""))
				local parser = linter.parser
					or function(text)
						return parse_generic(text, bufnr, linter.name)
					end
				local ok, res = pcall(parser, output, bufnr)
				local diagnostics = ok and type(res) == "table" and res or {}
				local message = not ok and ("parser: " .. tostring(res))
					or failure_message(linter, obj, #diagnostics)
				set_failure(job_key, linter.name, message)

				vim.diagnostic.set(ns, bufnr, diagnostics)
				if opts.on_complete then
					opts.on_complete(diagnostics)
				end
				vim.cmd("redrawstatus")
			end)
		end)

		running_jobs[job_key] = job
		notify_progress(bufnr, linter.name, true)

		::continue::
	end
end

--- Enable/disable a linter for the session, globally or for one buffer.
--- Disabling clears its diagnostics; enabling re-lints the affected buffers.
--- @param name string
--- @param enabled boolean
--- @param bufnr? integer Buffer to override; nil applies globally
function Linting.set_enabled(name, enabled, bufnr)
	linter_toggles.set_enabled(name, enabled, bufnr)
	local ns = vim.api.nvim_create_namespace("user_lint_" .. name)
	local bufs = bufnr and { bufnr } or vim.api.nvim_list_bufs()
	for _, b in ipairs(bufs) do
		if vim.api.nvim_buf_is_loaded(b) then
			if enabled then
				Linting.lint(b)
			else
				local job = running_jobs[b .. ":" .. name]
				if job then
					pcall(function()
						job:kill(9)
					end)
					running_jobs[b .. ":" .. name] = nil
					notify_progress(b, name, false)
				end
				vim.diagnostic.reset(ns, b)
			end
		end
	end
end

-- ============================================================================
-- AUTOCOMMANDS & COMMANDS
-- ============================================================================

local lint_augroup =
	vim.api.nvim_create_augroup("UserConfigLinting", { clear = true })
vim.api.nvim_create_autocmd({ "BufWritePost", "BufReadPost" }, {
	group = lint_augroup,
	callback = function(args)
		Linting.lint(args.buf)
	end,
})

-- User commands
vim.api.nvim_create_user_command("Linters", function(cmd_opts)
	local target = (cmd_opts.args and cmd_opts.args ~= "") and cmd_opts.args
		or 0
	local ft = Langs.resolve_target(target)
	local all_linters = Linting.list_linters(target, { all = true })

	if #all_linters == 0 then
		vim.notify(
			string.format("No linters configured for filetype '%s'", ft or ""),
			vim.log.levels.INFO
		)
		return
	end

	local lines = { string.format("Linters for '%s':", ft) }
	for _, l in ipairs(all_linters) do
		local status = l.available and "available"
			or "unavailable (not in PATH)"
		local exe_info = l.exe and string.format(" [%s]", l.exe) or ""
		local mode = l.stdin and "stdin" or "file"
		table.insert(
			lines,
			string.format(
				"  • %s%s (%s) - %s",
				l.name,
				exe_info,
				mode,
				status
			)
		)
	end
	vim.notify(table.concat(lines, "\n"), vim.log.levels.INFO)
end, {
	nargs = "?",
	complete = "filetype",
	desc = "List all configured linters and their availability for a filetype or current buffer",
})

vim.api.nvim_create_user_command("Lint", function()
	Linting.lint(0)
end, { desc = "Run linters on current buffer" })

vim.api.nvim_create_user_command("LintClear", function()
	Linting.clear(0)
end, { desc = "Clear lint diagnostics for current buffer" })

Config.linting = Linting
return Linting
