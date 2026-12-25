-- ============================================================================
-- STATUSLINE
-- ============================================================================
local api, fn, bo = vim.api, vim.fn, vim.bo
local get_opt = api.nvim_get_option_value

local Formatting = require("core.langs.20_formatters")
local Linting = require("core.langs.30_linters")

local PAD = " "
local SEP = "%="
-- Cursor position, top to bottom of the buffer; standard block elements only
local CURSOR_GLYPHS = { "▔", "▀", "█", "▄", "▁" }
local git_popup_win

-- Statusline text is a format string: a literal `%` must be doubled, or a file
-- named `%{expr}` would have its expression evaluated on every redraw
local function sl_escape(s)
	return (s:gsub("%%", "%%%%"))
end

local ORDER = {
	"pad",
	"mode",
	"project",
	"path",
	"mod",
	"ro",
	"sep",
	-- Between two `%=` the space is split evenly, so these sit in the middle
	"lsp_status",
	"fmt_status",
	"lint_status",
	"search_count",
	"sep",
	"fileinfo",
	"pomo",
	"pad",
	"cursor",
	"pad",
}

local icons = require("configs.icons")
local ICON = {
	branch = { "DiagnosticOk", icons.main.branch },
	fileinfo = { "Keyword", icons.main.document },
	nomodifiable = { "DiagnosticWarn", icons.main.bullet },
	modified = { "DiagnosticError", icons.main.bullet },
	readonly = { "DiagnosticWarn", icons.main.lock },
	error = { "DiagnosticError", icons.main.error },
	warn = { "DiagnosticWarn", icons.main.warning },
}

for k, v in pairs(ICON) do
	ICON[k] = Config.hl_str(v[1], v[2])
end

-- Same scheme as the dashboard: own groups, linked by default so a colorscheme
-- can override them. morrow defines LuaLineLspStatus, so prefer it when present.
local links = {
	StatuslineLspIcon = "Function",
	StatuslineLspName = "Function",
	StatuslineLspSpinner = "DiagnosticWarn",
	StatuslineLspDone = "DiagnosticOk",
	StatuslineFormatterIcon = "DiagnosticInfo",
	StatuslineFormatterName = "DiagnosticInfo",
	StatuslineLinterIcon = "DiagnosticHint",
	StatuslineLinterName = "DiagnosticHint",
	StatuslineToolFailed = "DiagnosticError",
	StatuslineToolMissing = "DiagnosticWarn",
	StatuslineSearchIcon = "Special",
	StatuslineSearchPattern = "String",
	StatuslineSearchCount = "Number",
	StatuslineDim = "NonText",
}

-- Mode pill: short name on a per-mode background. Backgrounds are keyed by highlight group.
local MODE_BG = {
	StatuslineModeNormal = "#7aa2f7",
	StatuslineModeInsert = "#9ece6a",
	StatuslineModeVisual = "#bb9af7",
	StatuslineModeReplace = "#f7768e",
	StatuslineModeCommand = "#e0af68",
	StatuslineModeTerminal = "#7dcfff",
	StatuslineModeOther = "#ff9e64",
}

-- Neovim mode code -> { short name, highlight group }
local MODE_INFO = {
	n = { "N", "StatuslineModeNormal" },
	no = { "O-PEND", "StatuslineModeNormal" },
	nov = { "O-PEND", "StatuslineModeNormal" },
	niI = { "N", "StatuslineModeNormal" },
	i = { "I", "StatuslineModeInsert" },
	ic = { "I", "StatuslineModeInsert" },
	ix = { "I", "StatuslineModeInsert" },
	R = { "R", "StatuslineModeReplace" },
	Rc = { "R", "StatuslineModeReplace" },
	Rx = { "R", "StatuslineModeReplace" },
	Rv = { "V-R", "StatuslineModeReplace" },
	v = { "V", "StatuslineModeVisual" },
	V = { "V-L", "StatuslineModeVisual" },
	["\22"] = { "V-B", "StatuslineModeVisual" },
	s = { "S", "StatuslineModeVisual" },
	S = { "S-L", "StatuslineModeVisual" },
	["\19"] = { "S-B", "StatuslineModeVisual" },
	c = { "C", "StatuslineModeCommand" },
	cv = { "EX", "StatuslineModeCommand" },
	ce = { "EX", "StatuslineModeCommand" },
	t = { "T", "StatuslineModeTerminal" },
	r = { "...", "StatuslineModeOther" },
	rm = { "MORE", "StatuslineModeOther" },
	["r?"] = { "?", "StatuslineModeOther" },
	["!"] = { "SH", "StatuslineModeOther" },
}

local function set_hl()
	local lsp_accent = vim.tbl_isempty(
		api.nvim_get_hl(0, { name = "LuaLineLspStatus" })
	) and "Function" or "LuaLineLspStatus"
	links.StatuslineLspIcon = lsp_accent
	links.StatuslineLspName = lsp_accent
	for group, link in pairs(links) do
		api.nvim_set_hl(0, group, { link = link, default = true })
	end
	for group, bg in pairs(MODE_BG) do
		api.nvim_set_hl(
			0,
			group,
			{ fg = "#1a1b26", bg = bg, bold = true, default = true }
		)
	end
end

-- Word counts for prose buffers, recounted 500ms after the last edit: `wordcount()`
-- walks the whole buffer, too slow to run on every redraw
---@type { words: table<integer, integer>, timers: table<integer, uv.uv_timer_t> }
local wc_state = { words = {}, timers = {} }

local statusline_group =
	api.nvim_create_augroup("UserConfigStatusline", { clear = true })

set_hl()
api.nvim_create_autocmd(
	"ColorScheme",
	{ group = statusline_group, callback = set_hl }
)

-- LSP progress: client ids with work in flight, and the timer that spins the
-- spinner while any LSP, formatter or linter is busy. Stops itself once all are idle.
local SPINNER =
	{ "⠋", "⠙", "⠹", "⠸", "⠼", "⠴", "⠦", "⠧", "⠇", "⠏" }
---@type { busy: table<integer, table<string, true>>, frame: integer, timer: uv.uv_timer_t? }
local lsp_state = { busy = {}, frame = 1 }

local function lsp_any_busy()
	for id, tokens in pairs(lsp_state.busy) do
		if not vim.lsp.get_client_by_id(id) then
			-- Exited with work in flight: its "end" will never come
			lsp_state.busy[id] = nil
		elseif next(tokens) then
			return true
		end
	end
	return false
end

-- Formatters and linters load after the statusline, so look them up lazily
local function tools_busy()
	local fmt, lint = Formatting, Linting
	return (fmt and fmt.any_running and fmt.any_running())
		or (lint and lint.any_running and lint.any_running())
		or false
end

local function spin_start()
	if lsp_state.timer then
		return
	end
	lsp_state.timer = vim.uv.new_timer()
	lsp_state.timer:start(
		0,
		80,
		vim.schedule_wrap(function()
			if not lsp_any_busy() and not tools_busy() then
				if lsp_state.timer then
					lsp_state.timer:stop()
					lsp_state.timer:close()
					lsp_state.timer = nil
				end
			else
				lsp_state.frame = lsp_state.frame % #SPINNER + 1
			end
			vim.cmd.redrawstatus()
		end)
	)
end

api.nvim_create_autocmd("LspProgress", {
	group = statusline_group,
	callback = function(ev)
		local id = ev.data.client_id
		local token = tostring(ev.data.params.token)
		local kind = ev.data.params.value.kind
		lsp_state.busy[id] = lsp_state.busy[id] or {}
		lsp_state.busy[id][token] = kind ~= "end" or nil
		spin_start()
	end,
})

-- Formatters run while the save waits on them, so redraw right away: the first
-- spinner frame would otherwise only show up on the next timer tick
api.nvim_create_autocmd("User", {
	group = statusline_group,
	pattern = { "FormatterProgress", "LinterProgress" },
	callback = function()
		spin_start()
		vim.cmd.redrawstatus()
	end,
})

-- Icons appear once the plugins behind them have loaded
api.nvim_create_autocmd("User", {
	group = statusline_group,
	pattern = "PepLater",
	callback = function()
		vim.cmd.redrawstatus()
	end,
})

api.nvim_create_autocmd({ "LspAttach", "LspDetach" }, {
	group = statusline_group,
	callback = function(ev)
		if ev.event == "LspDetach" then
			-- The client may still be working for its other buffers; `ev.buf` is
			-- only dropped from `attached_buffers` after this event
			local id = ev.data.client_id
			local client = vim.lsp.get_client_by_id(id)
			local attached = client and client.attached_buffers or {}
			local other = next(attached)
			if other == ev.buf then
				other = next(attached, other)
			end
			if not other then
				lsp_state.busy[id] = nil
			end
		end
		vim.schedule(vim.cmd.redrawstatus)
	end,
})

api.nvim_create_autocmd({ "TextChanged", "TextChangedI", "BufEnter" }, {
	group = statusline_group,
	callback = function(event)
		local buf = event.buf
		if not Config.nonprog_modes[bo[buf].filetype] then
			return
		end
		-- One timer per buffer, restarted on each edit
		local timer = wc_state.timers[buf]
		if not timer then
			timer = assert(vim.uv.new_timer())
			wc_state.timers[buf] = timer
		end
		timer:start(
			500,
			0,
			vim.schedule_wrap(function()
				if not api.nvim_buf_is_loaded(buf) then
					return
				end
				wc_state.words[buf] = api.nvim_buf_call(buf, function()
					return fn.wordcount().words
				end)
				vim.cmd("redrawstatus")
			end)
		)
	end,
})

api.nvim_create_autocmd({ "BufWipeout", "BufDelete" }, {
	group = statusline_group,
	callback = function(args)
		wc_state.words[args.buf] = nil
		local timer = wc_state.timers[args.buf]
		if timer then
			timer:stop()
			timer:close()
			wc_state.timers[args.buf] = nil
		end
	end,
})

local LASTSTATUS = 3
vim.o.laststatus = LASTSTATUS

-- Filetypes that get no statusline. Read on every check, so other files can add to it.
Config.ui.statusline_ignore_ft = Config.ui.statusline_ignore_ft
	or { "dashboard", "pep", "snacks_dashboard", "wrappack", "help" }

local function sl_ignored(buf)
	return vim.tbl_contains(Config.ui.statusline_ignore_ft, bo[buf].filetype)
end

-- laststatus=3 always draws the one global bar, even an empty one, so hiding it
-- means laststatus=0 while such a window is current
local function sl_update()
	-- Floats (pickers, notifications) open over the window; keep its state under them
	if api.nvim_win_get_config(0).relative ~= "" then
		return
	end
	-- The window sl_render keeps describing while a float has focus
	Config.sl_win = api.nvim_get_current_win()
	vim.o.laststatus = sl_ignored(api.nvim_get_current_buf()) and 0
		or LASTSTATUS
end
api.nvim_create_autocmd(
	{ "BufEnter", "WinEnter", "FileType" },
	{ group = statusline_group, callback = sl_update }
)
-- Loaded in `later` without file args, after the dashboard is already up
sl_update()

function Config.ui.show_git_popup()
	local funcs = require("configs.funcs")
	if git_popup_win and api.nvim_win_is_valid(git_popup_win) then
		api.nvim_win_close(git_popup_win, true)
		git_popup_win = nil
		return
	end

	local mouse = fn.getmousepos()
	local winid = mouse.winid

	if not api.nvim_win_is_valid(winid) then
		winid = api.nvim_get_current_win()
	end

	local root = api.nvim_win_call(winid, function()
		local fname = api.nvim_buf_get_name(0)
		return funcs.get_path_root(fname)
	end)

	if not root then
		return
	end

	local state = funcs.get_git_state(root)
	local remotes = funcs.get_git_remotes(root)

	if not state then
		return
	end

	local tracking = state.upstream or "[NONE]"
	local remote_names

	if not remotes then
		remote_names = "[GIT ERROR]"
	elseif #remotes == 0 then
		remote_names = "[NONE]"
	else
		remote_names = table.concat(remotes, ", ")
	end

	local lines = { "TRACKING " .. tracking, "REMOTES  " .. remote_names }

	local width =
		math.max(fn.strdisplaywidth(lines[1]), fn.strdisplaywidth(lines[2]))

	local buf = api.nvim_create_buf(false, true)
	api.nvim_buf_set_lines(buf, 0, -1, false, lines)
	bo[buf].modifiable = false
	bo[buf].bufhidden = "wipe"

	git_popup_win = api.nvim_open_win(buf, false, {
		relative = "mouse",
		anchor = "SW",
		row = 0,
		col = 0,
		width = width,
		height = #lines,
		style = "minimal",
		border = "solid",
		focusable = false,
	})
end

function _G.StatuslineGitClick(_, _, button, _)
	if button ~= "l" then
		return
	end
	Config.ui.show_git_popup()
	vim.cmd.redrawstatus()
end

-- mode -----------------------------------------------
local function mode_widget()
	local code = fn.mode(1)
	local info = MODE_INFO[code] or MODE_INFO[code:sub(1, 1)]
	local name, hl = "?", "StatuslineModeOther"
	if info then
		name, hl = info[1], info[2]
	end
	return Config.hl_str(hl, " " .. name .. " ")
end

-- utilities -----------------------------------------
local function concat(parts)
	local out, i = {}, 1
	for _, k in ipairs(ORDER) do
		local v = parts[k]
		if v and v ~= "" then
			out[i] = v
			i = i + 1
		end
	end
	return table.concat(out, " ")
end

local function esc_str(str)
	return (str:gsub("([%(%)%%%+%-%*%?%[%]%^%$])", "%%%1"))
end

local function file_icon(fname, buf)
	-- package.loaded, not require(): pep would load the plugin before the first draw
	local real_icons = package.loaded["real-icons"]
	if not real_icons then
		return ""
	end
	local icon_segment = real_icons.segment(
		"file",
		fname,
		{ filetype = bo[buf].filetype, is_dir = false }
	)

	return Config.hl_str(icon_segment.hl, icon_segment.text) .. " "
end

local function folder_icon(root)
	local real_icons = package.loaded["real-icons"]
	if not real_icons then
		return ""
	end
	local icon_segment =
		real_icons.segment("directory", root, { is_dir = true })

	return Config.hl_str(icon_segment.hl, icon_segment.text) .. " "
end

-- path and git info -----------------------------------------
local function git_popup_icon()
	local open = git_popup_win and api.nvim_win_is_valid(git_popup_win)

	return open and "󰘕" or "󰘖"
end

local function git_divergence(state)
	return Config.hl_str("String", "↑")
		.. (state.ahead or 0)
		.. " "
		.. Config.hl_str("Number", "↓")
		.. (state.behind or 0)
end

local function git_widget(root)
	local funcs = require("configs.funcs")
	-- No state yet while the first `git status` runs in the background
	local state = funcs.get_git_state(root)
	if not state then
		return ""
	end

	local status
	if state.oid == "(initial)" then
		status = sl_escape(state.head or "") .. " [UNBORN]"
	elseif state.head == "(detached)" then
		status =
			string.format("%s [DETACHED HEAD]", (state.oid or ""):sub(1, 7))
	else
		status = sl_escape(state.head or "") .. " " .. git_divergence(state)
	end

	return table.concat({
		"%@v:lua.StatuslineGitClick@",
		ICON.branch,
		status,
		"  ",
		Config.hl_str("Comment", git_popup_icon()),
		"%X",
		"  ",
	})
end

-- Git branch/state for a buffer, as statusline format text. Exposed so the
-- incline bar can render the same widget. Empty outside a git repo.
---@param buf integer
---@return string
function Config.sl_git_for(buf)
	if bo[buf].buftype ~= "" then
		return ""
	end
	local root =
		require("configs.funcs").get_path_root(api.nvim_buf_get_name(buf))
	if not root then
		return ""
	end
	return git_widget(root)
end
local function project_widget(root, fname)
	local icon
	local project_path

	if not root then
		icon = folder_icon(fname)
		project_path = vim.fs.dirname(fname)
	else
		icon = folder_icon(root)
		project_path = vim.fs.basename(root)
	end

	return table.concat({ " ", icon, sl_escape(project_path), " ›" })
end

local function path_widget(root, fname, buf)
	local file_name = fn.fnamemodify(fname, ":t")

	if fname == "" then
		file_name = "[No Name]"
	end

	local pretty_fname = file_icon(fname, buf) .. sl_escape(file_name)
	if bo[buf].buftype == "help" then
		return pretty_fname
	end

	if root then
		local dir_path = fn.fnamemodify(fname, ":h") .. "/"
		dir_path = dir_path:gsub("^" .. esc_str(root) .. "/", "")
		return sl_escape(dir_path) .. " " .. pretty_fname
	end

	return pretty_fname
end

local function is_singular(count)
	return (tonumber(count) == 1)
end

local function fileinfo_widget(buf)
	local lines = Config.group_number(api.nvim_buf_line_count(buf), ",")
	local lines_desc = is_singular(lines) and "line" or "lines"

	local str = ICON.fileinfo .. " "

	if not Config.nonprog_modes[bo[buf].filetype] then
		return str .. string.format("%3s %s", lines, lines_desc)
	end

	-- A selection is small and changes with every cursor move, so count it live
	if fn.mode():match("^[vV\22]") then
		local wc = fn.wordcount()
		local vlines = math.abs(fn.line(".") - fn.line("v")) + 1
		return str
			.. string.format(
				"%3s lines %3s words  %3s chars",
				Config.group_number(vlines, ","),
				Config.group_number(wc.visual_words or 0, ","),
				Config.group_number(wc.visual_chars or 0, ",")
			)
	end

	local words = wc_state.words[buf] or 0
	return str
		.. string.format(
			"%3s lines  %3s words",
			lines,
			Config.group_number(words, ",")
		)
end

local function diagnostics_parts(buf)
	if not require("core.langs.00_langs").diagnostics_available(buf) then
		return {}
	end
	local count = vim.diagnostic.count(buf)
	return {
		{ ICON.error },
		{ tostring(count[1] or 0), hl = "DiagnosticError" },
		{ " " .. ICON.warn },
		{ tostring(count[2] or 0), hl = "DiagnosticWarn" },
	}
end
Config.sl_diag_parts = diagnostics_parts

local function diagnostics_widget(buf)
	local out = {}
	for _, p in ipairs(diagnostics_parts(buf)) do
		out[#out + 1] = p.hl and Config.hl_str(p.hl, p[1]) or p[1]
	end
	return #out > 0 and " " .. table.concat(out) .. " " or ""
end

-- Diagnostic counts for a buffer, as statusline format text. Exposed so the
-- incline bar can render the same widget.
---@param buf integer
---@return string
function Config.sl_diag_for(buf)
	return diagnostics_widget(buf)
end
local function pomo_widget()
	return package.loaded["pomodoro"]
			and require("pomodoro.statusline").component()
		or " "
end

-- lsp status & search count (centered) -----------------------------------
-- Like lualine's lsp_status: a gear, then each attached client followed by a
-- spinner while it reports progress and a check once it's idle
local LSP_IGNORE = {}

local function lsp_widget(buf)
	if not rawget(vim, "lsp") then
		return ""
	end
	local clients = vim.lsp.get_clients({ bufnr = buf })
	local names = {}
	for _, client in ipairs(clients) do
		if not LSP_IGNORE[client.name] then
			local tokens = lsp_state.busy[client.id]
			local busy = tokens and next(tokens) ~= nil
			names[#names + 1] = Config.hl_str(
				"StatuslineLspName",
				sl_escape(client.name)
			) .. " " .. (busy and Config.hl_str(
				"StatuslineLspSpinner",
				SPINNER[lsp_state.frame]
			) or Config.hl_str("StatuslineLspDone", "✓"))
		end
	end
	if #names == 0 then
		return ""
	end
	return Config.hl_str("StatuslineLspIcon", icons.main.lsp)
		.. " "
		.. table.concat(names, " ")
end

-- Formatters and linters: same shape as the LSP list. Each tool is followed by
-- a spinner while it runs, ✗ if its last run failed, ! if it isn't installed,
-- and a check once it's idle.
local TOOL_MARK = {
	failed = Config.hl_str("StatuslineToolFailed", "✗"),
	missing = Config.hl_str("StatuslineToolMissing", "!"),
	done = Config.hl_str("StatuslineLspDone", "✓"),
}

---@param icon_hl string
---@param name_hl string
---@param icon string
---@param tools { name: string, state: "running"|"failed"|"missing"|"done" }[]
local function tools_widget(icon_hl, name_hl, icon, tools)
	if #tools == 0 then
		return ""
	end
	local names = {}
	for i, t in ipairs(tools) do
		local mark = t.state == "running"
				and Config.hl_str(
					"StatuslineLspSpinner",
					SPINNER[lsp_state.frame]
				)
			or TOOL_MARK[t.state]
		local hl = t.state == "missing" and "StatuslineDim" or name_hl
		names[i] = Config.hl_str(hl, sl_escape(t.name)) .. " " .. mark
	end
	return Config.hl_str(icon_hl, vim.trim(icon))
		.. " "
		.. table.concat(names, Config.hl_str("StatuslineDim", " · "))
end

local function formatter_widget(buf)
	local fmt = Formatting
	if not fmt or bo[buf].buftype ~= "" then
		return ""
	end
	local tools = {}
	for _, f in ipairs(fmt.list_formatters(buf)) do
		tools[#tools + 1] = {
			name = f.name,
			state = fmt.state(buf, f.name)
				or (f.available and "done" or "missing"),
		}
	end
	return tools_widget(
		"StatuslineFormatterIcon",
		"StatuslineFormatterName",
		icons.main.formatter,
		tools
	)
end

local function linter_widget(buf)
	local lint = Linting
	if not lint or bo[buf].buftype ~= "" then
		return ""
	end
	local tools = {}
	for _, l in ipairs(lint.list_linters(buf)) do
		tools[#tools + 1] = {
			name = l.name,
			state = lint.is_running(buf, l.name) and "running"
				or lint.failure(buf, l.name) and "failed"
				or (l.available and "done" or "missing"),
		}
	end
	return tools_widget(
		"StatuslineLinterIcon",
		"StatuslineLinterName",
		icons.main.linter,
		tools
	)
end

-- `searchcount()` can scan the whole buffer (10ms+ in a big file with few matches),
-- so it runs once the cursor has been still for a moment, never during a redraw
---@type { key: string?, scope: string?, result: table?, timer: uv.uv_timer_t? }
local search_state = {}

-- `scope` is the buffer and pattern a count belongs to; `key` adds everything else
-- that can change it
---@return string key
---@return string scope
local function search_key()
	local buf = api.nvim_get_current_buf()
	local pos = api.nvim_win_get_cursor(0)
	local scope = buf .. ":" .. fn.getreg("/")
	local key = table.concat(
		{ api.nvim_buf_get_changedtick(buf), pos[1], pos[2], scope },
		":"
	)
	return key, scope
end

local function search_count()
	local key, scope = search_key()
	if key ~= search_state.key then
		search_state.timer = search_state.timer or assert(vim.uv.new_timer())
		search_state.timer:start(
			50,
			0,
			vim.schedule_wrap(function()
				if vim.v.hlsearch == 0 then
					return
				end
				search_state.key, search_state.scope = search_key()
				local ok, result =
					pcall(fn.searchcount, { maxcount = 999, timeout = 50 })
				search_state.result = ok and result or nil
				vim.cmd.redrawstatus()
			end)
		)
	end
	-- Until then the last count stands, unless it was for another search
	return search_state.scope == scope and search_state.result or nil
end

-- Like lualine's searchcount: `/pattern [current/total]`, only while matches are highlighted
local function search_widget(win)
	if vim.v.hlsearch == 0 or win ~= api.nvim_get_current_win() then
		return ""
	end
	local result = search_count()
	if not result or next(result) == nil or result.current == 0 then
		return ""
	end
	local total = result.incomplete == 2 and (">" .. result.maxcount)
		or tostring(math.min(result.total, result.maxcount))
	return Config.hl_str("StatuslineSearchIcon", "")
		.. " "
		.. Config.hl_str(
			"StatuslineSearchPattern",
			"/" .. sl_escape(fn.getreg("/"))
		)
		.. " "
		.. Config.hl_str("StatuslineDim", "[")
		.. Config.hl_str(
			"StatuslineSearchCount",
			result.current .. "/" .. total
		)
		.. Config.hl_str("StatuslineDim", "]")
end

-- cursor position ---------------------------------------------
local function cursor_widget(win)
	local cur = api.nvim_win_get_cursor(win)[1]
	-- An unloaded buffer has 0 lines, and 0/0 is a NaN that no clamp catches
	local total =
		math.max(1, api.nvim_buf_line_count(api.nvim_win_get_buf(win)))
	-- Clamped: the cursor can briefly sit past the end of a buffer that was just shortened
	local idx = math.max(
		1,
		math.min(
			#CURSOR_GLYPHS,
			math.floor((cur - 1) / total * #CURSOR_GLYPHS) + 1
		)
	)
	return Config.hl_str("Substitute", CURSOR_GLYPHS[idx]:rep(2))
end

function Config.sl_render()
	local funcs = require("configs.funcs")

	-- With a float focused (picker, notification, zen), keep describing the window you came from
	local win = vim.g.statusline_winid
	if
		api.nvim_win_get_config(win).relative ~= ""
		and Config.sl_win
		and api.nvim_win_is_valid(Config.sl_win)
	then
		win = Config.sl_win
	end
	local buf = api.nvim_win_get_buf(win)
	-- In case the bar is drawn anyway (laststatus changed elsewhere), keep it empty
	if sl_ignored(buf) then
		return ""
	end
	local curbuf_path = api.nvim_buf_get_name(buf)
	local root = (bo[buf].buftype == "" and funcs.get_path_root(curbuf_path))
		or nil
	if bo[buf].buftype ~= "" and bo[buf].buftype ~= "help" then
		curbuf_path = bo[buf].filetype
	end

	local parts = {
		pad = PAD,
		mode = mode_widget(),
		path = path_widget(root, curbuf_path, buf),
		project = project_widget(root, curbuf_path),
		mod = get_opt("modifiable", { buf = buf })
				and (get_opt("modified", { buf = buf }) and ICON.modified or " ")
			or ICON.nomodifiable,
		ro = get_opt("readonly", { buf = buf }) and ICON.readonly or "",
		sep = SEP,
		lsp_status = lsp_widget(buf),
		fmt_status = formatter_widget(buf),
		lint_status = linter_widget(buf),
		search_count = search_widget(win),
		pomo = pomo_widget(),
		fileinfo = fileinfo_widget(buf),
		cursor = cursor_widget(win),
	}

	return concat(parts)
end

vim.o.statusline = "%!v:lua.Config.sl_render()"
