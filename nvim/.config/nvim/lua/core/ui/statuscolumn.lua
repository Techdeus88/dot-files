-- ============================================================================
-- STATUSCOLUMN
-- ============================================================================
-- Layout: ` <sign> <number> <fold><bar>`, where the bar takes the colour of the
-- line's git change.
-- Async producers, sync cache:
--   1. Autocmds call `schedule()`, which collects signs and git changes on the main
--      loop, outside of any redraw. The slow part of git (running it, diffing) is
--      mini.diff's, in the background; it says when it's done (`MiniDiffUpdated`).
--   2. Only lines on screen are collected, plus a screenful above and below so that
--      scrolling lands on lines that are already there.
--   3. The result is one ready-made string per line, in `cache[buf][lnum]`.
--   4. Windows where a visible line came out different get their column redrawn.
--   5. `Config.ui.statuscolumn()` runs for every line of every redraw, and only
--      looks its line up.
--
-- Line numbers (`%l`) and folds (`%C`) are drawn by Neovim itself. Opening or closing
-- a fold fires no event, so a cached fold icon would go stale. Clicking one toggles it.
local api, fn = vim.api, vim.fn

local STATUSCOLUMN = "%!v:lua.Config.ui.statuscolumn()"

local BAR = string.format(" %s ", "▍")
local FOLD = { open = "\u{F47C}", close = "\u{F460}" }

-- Hunk type -> what the bar looks like. Deleted lines have no line of their own:
-- the mark sits under the line above them, or on top of line 1.
local GIT = {
	add = "StatuscolumnGitAdd",
	change = "StatuscolumnGitChange",
	delete = "StatuscolumnGitDelete",
	topdelete = "StatuscolumnGitDelete",
}

local links = {
	StatuscolumnGitAdd = "GitSignsAdd",
	StatuscolumnGitChange = "GitSignsChange",
	StatuscolumnGitDelete = "GitSignsDelete",
}

local function set_hl()
	api.nvim_set_hl(0, "StatuscolumnBar", { fg = "#362f36" }) -- your base color
	for group, link in pairs(links) do
		api.nvim_set_hl(0, group, { link = link, default = true })
	end
end
set_hl()

-- Only the first line of a fold gets an icon, not a nesting depth on the rest
local FOLD_CHARS = {
	foldopen = FOLD.open,
	foldclose = FOLD.close,
	foldsep = " ",
	foldinner = " ",
}
vim.opt.fillchars:append(FOLD_CHARS)

-- ----------------------------------------------------------------------------
-- Cache and render
-- ----------------------------------------------------------------------------
local function format_sign(sign)
	if not sign then
		return "  "
	end
	local icon = (sign.text:gsub("%%", "%%%%"))
	if sign.hl then
		icon = "%#" .. sign.hl .. "#" .. icon .. "%*"
	end
	return icon
end

local function format_bar(hl)
	return ("%%C%%#%s#%s"):format(hl or "StatuscolumnBar", BAR)
end

-- What follows the number, by buffer and line: `cache` for the line itself, `wraps`
-- for its wrapped and virtual rows. A line with nothing to show has no entry.
---@type table<integer, table<integer, string>>
local signs_cache, bars_cache, wraps = {}, {}, {}
local PLAIN_BAR = format_bar()

function Config.ui.statuscolumn()
	local v, win = vim.v, vim.g.statusline_winid
	local lnum, on_line = v.lnum, v.virtnum == 0
	local buf = api.nvim_win_get_buf(win)

	local sign = on_line and signs_cache[buf] and signs_cache[buf][lnum] or "  "
	local bar_map = (on_line and bars_cache or wraps)[buf]
	local bar = bar_map and bar_map[lnum] or PLAIN_BAR

	local num = "%l"
	if on_line and v.relnum == 0 then
		local wo = vim.wo[win]
		if wo.relativenumber and wo.number then
			num = tostring(lnum)
		end
	end

	return (" %s %%=%s %s"):format(sign, num, bar)
end

-- ----------------------------------------------------------------------------
-- Producers
-- ----------------------------------------------------------------------------

-- Git changes are kept as extmarks, one per hunk, so they move with the text until
-- mini.diff has caught up with an edit
local ns = api.nvim_create_namespace("statuscolumn.git")
---@type table<integer, table<integer, string>> buffer -> extmark id -> key of GIT
local hunk_kinds = {}

local function update_hunks(buf)
	api.nvim_buf_clear_namespace(buf, ns, 0, -1)
	local kinds = {}
	hunk_kinds[buf] = kinds
	local gs = package.loaded["gitsigns"]
	local hunks = gs and gs.get_hunks(buf)
	for _, hunk in ipairs(hunks or {}) do
		local kind = hunk.type
		if kind == "delete" and hunk.added.start == 0 then
			kind = "topdelete"
		end
		local row = math.max(hunk.added.start, 1) - 1
		local id = api.nvim_buf_set_extmark(buf, ns, row, 0, {
			end_row = row + math.max(hunk.added.count, 1) - 1,
			end_right_gravity = true,
			strict = false,
		})
		kinds[id] = kind
	end
end

-- The sign with the highest priority on each line, from anything that places signs:
-- diagnostics, breakpoints, ...
---@param signs table<integer, { text: string, hl: string?, priority: integer }>
local function collect_signs(buf, first, last, signs)
	local marks = api.nvim_buf_get_extmarks(
		buf,
		-1,
		{ first - 1, 0 },
		{ last - 1, -1 },
		{ details = true, type = "sign" }
	)
	for _, mark in ipairs(marks) do
		local lnum, d = mark[2] + 1, mark[4]
		local text = d.sign_text
		local known = signs[lnum]
		if
			text
			and vim.trim(text) ~= ""
			and not (known and known.priority > d.priority)
		then
			signs[lnum] =
				{ text = text, hl = d.sign_hl_group, priority = d.priority }
		end
	end
end

---@param git table<integer, { text: string, hl: string }>
local function collect_git(buf, first, last, git)
	local kinds = hunk_kinds[buf]
	if not kinds then
		return
	end
	local marks = api.nvim_buf_get_extmarks(
		buf,
		ns,
		{ first - 1, 0 },
		{ last - 1, -1 },
		{ details = true, overlap = true }
	)
	for _, mark in ipairs(marks) do
		local kind = kinds[mark[1]]
		local from, to = mark[2] + 1, (mark[4].end_row or mark[2]) + 1
		for lnum = math.max(from, first), math.min(to, last) do
			-- A line that was itself changed shows that over a deletion below it
			if not git[lnum] or kind == "add" or kind == "change" then
				git[lnum] = GIT[kind]
			end
		end
	end
end

-- Windows showing `buf` with this column
local function windows(buf)
	return vim.tbl_filter(function(win)
		return vim.wo[win].statuscolumn == STATUSCOLUMN
	end, fn.win_findbuf(buf))
end

local function refresh(buf)
	if not api.nvim_buf_is_loaded(buf) then
		return
	end
	local count = api.nvim_buf_line_count(buf)
	local signs, git, views = {}, {}, {}

	for _, win in ipairs(windows(buf)) do
		local info = fn.getwininfo(win)[1]
		local first = math.max(1, info.topline - info.height)
		local last = math.min(count, info.botline + info.height)
		if first <= last then
			collect_signs(buf, first, last, signs)
			collect_git(buf, first, last, git)
		end
		views[win] = info
	end

	local old_signs, old_bars = signs_cache[buf] or {}, bars_cache[buf] or {}
	local new_signs, new_bars, wrapped = {}, {}, {}
	for lnum, sign in pairs(signs) do
		new_signs[lnum] = format_sign(sign)
	end
	for lnum, hl in pairs(git) do
		local bar = format_bar(hl)
		new_bars[lnum] = bar
		wrapped[lnum] = bar
	end
	signs_cache[buf], bars_cache[buf], wraps[buf] = new_signs, new_bars, wrapped

	for win, info in pairs(views) do
		for lnum = info.topline, math.min(count, info.botline + 1) do
			if
				new_signs[lnum] ~= old_signs[lnum]
				or new_bars[lnum] ~= old_bars[lnum]
			then
				api.nvim__redraw({ win = win, statuscolumn = true })
				break
			end
		end
	end
end

-- However many events ask for it, a buffer is refreshed once per turn of the loop
---@type table<integer, "refresh"|"hunks">
local pending = {}

---@param buf integer
---@param hunks? boolean also read mini.diff's hunks again
local function schedule(buf, hunks)
	local queued = pending[buf]
	if hunks or not queued then
		pending[buf] = hunks and "hunks" or "refresh"
	end
	if queued then
		return
	end
	vim.schedule(function()
		local what = pending[buf]
		pending[buf] = nil
		if not api.nvim_buf_is_loaded(buf) then
			return
		end
		if what == "hunks" then
			update_hunks(buf)
		end
		refresh(buf)
	end)
end

-- ----------------------------------------------------------------------------
-- Windows and events
-- ----------------------------------------------------------------------------

-- Set per window and buffer (`[0]` is `:setlocal`), and only for files: panels, help,
-- terminals and floats keep their own gutter
local function attach(win)
	local buf = api.nvim_win_get_buf(win)
	if
		vim.bo[buf].buftype ~= ""
		or api.nvim_win_get_config(win).relative ~= ""
		or vim.wo[win].statuscolumn ~= ""
	then
		return
	end
	local wo = vim.wo[win][0]
	wo.statuscolumn = STATUSCOLUMN
	-- The column is at least as wide as the native ones add up to
	wo.signcolumn = "yes:1"
	wo.foldcolumn = "1"
end

-- nvim-ufo gives windows their own copy of 'fillchars', and sessions save it. One
-- saved before the fold icons were in it would bring the default ones back.
local function restore_fold_chars(win)
	local own =
		api.nvim_get_option_value("fillchars", { win = win, scope = "local" })
	if own ~= "" and not own:find("foldinner", 1, true) then
		api.nvim_win_call(win, function()
			vim.opt_local.fillchars:append(FOLD_CHARS)
		end)
	end
end

local group =
	api.nvim_create_augroup("UserConfigStatuscolumn", { clear = true })
local function au(event, callback, pattern)
	api.nvim_create_autocmd(
		event,
		{ group = group, pattern = pattern, callback = callback }
	)
end

au("ColorScheme", set_hl)

au("BufWinEnter", function(ev)
	for _, win in ipairs(fn.win_findbuf(ev.buf)) do
		attach(win)
	end
	schedule(ev.buf, true)
end)

-- A session sets its windows' options after their BufWinEnter
au("SessionLoadPost", function()
	for _, win in ipairs(api.nvim_list_wins()) do
		attach(win)
		if vim.wo[win].statuscolumn == STATUSCOLUMN then
			restore_fold_chars(win)
			schedule(api.nvim_win_get_buf(win), true)
		end
	end
end)

-- CursorHold is for signs placed without an event, like breakpoints
au({
	"BufEnter",
	"TextChanged",
	"TextChangedI",
	"TextChangedP",
	"InsertLeave",
	"DiagnosticChanged",
	"CursorHold",
	"CursorHoldI",
}, function(ev)
	schedule(ev.buf)
end)

au({ "WinScrolled", "WinResized" }, function()
	for _, win in ipairs(api.nvim_tabpage_list_wins(0)) do
		schedule(api.nvim_win_get_buf(win))
	end
end)

-- Fired with gitsigns buffer as the current one
au("User", function(ev)
	schedule(ev.data and ev.data.buffer or api.nvim_get_current_buf(), true)
end, "GitSignsUpdate")

au("BufUnload", function(ev)
	signs_cache[ev.buf], bars_cache[ev.buf], wraps[ev.buf], hunk_kinds[ev.buf] =
		nil, nil, nil, nil
end)

-- Windows that were open before this module loaded
for _, win in ipairs(api.nvim_list_wins()) do
	attach(win)
	schedule(api.nvim_win_get_buf(win), true)
end
