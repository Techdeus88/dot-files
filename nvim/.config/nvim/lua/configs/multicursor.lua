-- Native multicursor (0.13, `:h multicursor`) already does the heavy lifting.
-- Built in:
--   Q              toggle a cursor at the primary (1Q add, 2Q remove)
--   zq{motion}     a cursor at every {motion}: zqw every word, zq* every match of the word
--   {Visual}Q      a cursor on each selected line, at the cursor's column
--   {Visual}zq{m}  zq inside the selection: vipzqw each word of the paragraph
--   ]C / [C        jump to the next/previous cursor (]CQ drops them one by one)
--   q=             follow mode: motions replay at every cursor (1q= on, 2q= off)
--   gQ             restore the previous set of cursors
--   g CTRL-A       insert ascending numbers at each cursor
--   <C-LeftMouse>  toggle a cursor at the click
--   CTRL-L         clears cursors by default, but <C-l> is window navigation here:
--                  <Esc> clears them instead (below)
--
-- Added here (<leader>m is "marks/multicursor"):
--   <leader>md / mD   add a cursor, go to the next/previous match of the word (VS Code Ctrl-D);
--                     n / N skip a match without adding one
--   <leader>ma        a cursor at every match of the word; {Visual}: of the selected text
--   <leader>mn        a cursor at every match of the last search; {Visual}: inside the selection
--   <leaader>m/        a cursor at every match of a pattern you type
--                 <leader>mw        {Visual}: a cursor at every word in the selection
--   <leader>mj / mk   add a cursor, go down/up a line (also <M-Down> / <M-Up>)
--   <leader>mq        a cursor at each quickfix item in this buffer
--   <leader>mx        remove the cursor under the primary
--   <leader>mc, <Esc> clear every cursor (gQ brings them back)
--   <leader>mf / mr   follow mode (q=) / restore (gQ)
--   <leaader>M-{mo}    replay one motion at every cursor
--   g<eapace>          align the cursors into columns

-- Column alignment. Cursors dropped on ragged lines sit at different columns,
-- so anything typed lands ragged too.
local NS = vim.api.nvim_create_namespace("nvim.multicursor")
local PRIMARY_NS = vim.api.nvim_create_namespace("config.mcursor.primary")

local M = {}

--- Pads with spaces so the n-th cursor of every line shares a column.
function M.align()
	local buf = vim.api.nvim_get_current_buf()
	local marks = vim.api.nvim_buf_get_extmarks(buf, NS, 0, -1, {})
	if #marks == 0 then
		return
	end

	-- Stale marks outlive the lines they tracked (undo/redo).
	local nlines = vim.api.nvim_buf_line_count(buf)
	local rows, depth = {}, 0
	for _, m in ipairs(marks) do
		if m[2] < nlines then
			local cols = rows[m[2]] or {}
			rows[m[2]] = cols
			if not vim.list_contains(cols, m[3]) then
				cols[#cols + 1] = m[3]
				depth = math.max(depth, #cols)
			end
		end
	end
	for _, cols in pairs(rows) do
		table.sort(cols)
	end

	-- Keep the widest gap at each depth, so no cursor ever moves left.
	local targets = {}
	for i = 1, depth do
		local gap = 0
		for _, cols in pairs(rows) do
			if cols[i] then
				gap = math.max(gap, cols[i] - (cols[i - 1] or 0))
			end
		end
		targets[i] = (targets[i - 1] or 0) + gap
	end

	local pcursor = vim.api.nvim_win_get_cursor(0)
	local pmark = vim.api.nvim_buf_set_extmark(
		buf,
		PRIMARY_NS,
		pcursor[1] - 1,
		pcursor[2],
		{}
	)

	-- Right to left: each insertion shifts the cursors after it.
	for row, cols in pairs(rows) do
		for i = #cols, 1, -1 do
			local pad = (targets[i] - (targets[i - 1] or 0))
				- (cols[i] - (cols[i - 1] or 0))
			if pad > 0 then
				vim.api.nvim_buf_set_text(
					buf,
					row,
					cols[i],
					row,
					cols[i],
					{ (" "):rep(pad) }
				)
			end
		end
	end

	local moved = vim.api.nvim_buf_get_extmark_by_id(buf, PRIMARY_NS, pmark, {})
	vim.api.nvim_buf_clear_namespace(buf, PRIMARY_NS, 0, -1)
	vim.api.nvim_win_set_cursor(0, { moved[1] + 1, moved[2] })
end

vim.keymap.set(
	"n",
	"g<Space>",
	M.align,
	{ desc = "Align multicursors into a column" }
)

-- <leader>M-{motion} replays one motion at every cursor, then disables follow-mode
-- (q= is a toggle; one-shot is the common case). CmdAtom, which is what tells
-- the replay that the motion finished, arrived with native multicursor in 0.13.
local function follow_once()
	if vim.fn.has("nvim-0.13") == 0 then
		vim.notify("Multicursor needs Neovim 0.13", vim.log.levels.WARN)
		return
	end
	vim.cmd("normal! 1q=")
	---@diagnostic disable-next-line: param-type-mismatch
	vim.api.nvim_create_autocmd("CmdAtom", {
		callback = function(ev)
			if ev.data.lhs == vim.keycode("<leader>M-") then
				return -- Skip the mapping itself.
			end
			vim.cmd("normal! 2q=")
			return true -- Delete the handler.
		end,
	})
end

vim.keymap.set(
	"n",
	"<leader>m-",
	follow_once,
	{ desc = "Multicursor: replay next motion at every cursor" }
)

--------------------------------------------------------------------------
-- Placing and clearing cursors
--------------------------------------------------------------------------

local api = vim.api

--- How many cursors the buffer has, besides the primary: for a statusline, say.
---@param buf? integer
function M.count(buf)
	return #api.nvim_buf_get_extmarks(buf or 0, NS, 0, -1, {})
end

local function active()
	return #api.nvim_buf_get_extmarks(0, NS, 0, -1, { limit = 1 }) > 0
end

--- Clear every cursor in the buffer. gQ brings them back.
function M.clear()
	-- Mappings replay at every cursor, and the session re-places its cursors
	-- once the replay ends: skip the replays, and clear after the session.
	if vim.v.cascading then
		return
	end
	local buf = api.nvim_get_current_buf()
	vim.schedule(function()
		if api.nvim_buf_is_valid(buf) then
			api.nvim_buf_clear_namespace(buf, NS, 0, -1)
		end
		vim.cmd.nohlsearch()
	end)
end

--- A cursor where the primary is.
local function add_here()
	local row, col = unpack(api.nvim_win_get_cursor(0))
	api.nvim_buf_set_extmark(0, NS, row - 1, col, {})
end

--- Search for `pat`, as if typed: n, N and gn use it, and it is in the history.
local function set_search(pat)
	vim.fn.setreg("/", pat)
	vim.fn.histadd("/", pat)
	vim.v.searchforward = 1
	vim.v.hlsearch = 1
end

--- A literal pattern for the selected text.
local function selection_pattern()
	local lines = vim.fn.getregion(
		vim.fn.getpos("v"),
		vim.fn.getpos("."),
		{ type = vim.fn.mode() }
	)
	local escaped = vim.tbl_map(function(l)
		return vim.fn.escape(l, [[\]])
	end, lines)
	return [[\V]] .. table.concat(escaped, [[\n]])
end

--- VS Code's Ctrl-D: a cursor here, then on to the next match. The first press
--- searches for the word under the cursor; later presses keep that search, so
--- n / N in between skip a match.
---@param dir 1|-1
local function add_and_go(dir)
	return function()
		if vim.v.cascading then
			return
		end
		if not active() then
			local word = vim.fn.expand("<cword>")
			if word == "" then
				return
			end
			local pat = word:find("^[%w_]+$") and ([[\<%s\>]]):format(word)
				or [[\V]] .. vim.fn.escape(word, [[\]])
			set_search(pat)
			-- Start of the word, so every cursor sits on the start of its match.
			vim.fn.search(pat, "bc", vim.fn.line("."))
		end
		add_here()
		vim.cmd("normal! " .. vim.v.count1 .. (dir > 0 and "n" or "N"))
		vim.v.hlsearch = 1
	end
end

--- {Visual} Ctrl-D: search for the selected text, a cursor at its start, on to the next.
local function add_selection_and_go()
	local pat = selection_pattern()
	local from, to = vim.fn.getpos("v"), vim.fn.getpos(".")
	local start = (from[2] < to[2] or (from[2] == to[2] and from[3] <= to[3]))
			and from
		or to
	vim.cmd.normal({ vim.keycode("<Esc>"), bang = true })
	set_search(pat)
	api.nvim_win_set_cursor(0, { start[2], start[3] - 1 })
	add_here()
	vim.cmd("normal! n")
end

--- A cursor here, then `count` lines down (1) or up (-1), keeping the column.
---@param dir 1|-1
local function add_and_line(dir)
	return function()
		if vim.v.cascading then
			return
		end
		add_here()
		vim.cmd("normal! " .. vim.v.count1 .. (dir > 0 and "j" or "k"))
	end
end

--- Remove the cursor under the primary.
local function remove_here()
	local row, col = unpack(api.nvim_win_get_cursor(0))
	for _, m in
		ipairs(
			api.nvim_buf_get_extmarks(
				0,
				NS,
				{ row - 1, col },
				{ row - 1, col },
				{}
			)
		)
	do
		api.nvim_buf_del_extmark(0, NS, m[1])
	end
end

--- A cursor at every match of a pattern you type. zqgn, unlike placing marks,
--- also sets each cursor's gv to its own match: "gvc" changes every one.
local function add_at_pattern()
	vim.ui.input({ prompt = "Cursors at /" }, function(pat)
		if pat and pat ~= "" then
			set_search(pat)
			api.nvim_feedkeys("zqgn", "nt", false)
		end
	end)
end

--- A cursor at each quickfix item in this buffer.
local function add_at_quickfix()
	local buf, n = api.nvim_get_current_buf(), 0
	for _, item in ipairs(vim.fn.getqflist()) do
		if item.bufnr == buf and item.lnum > 0 then
			local line = api.nvim_buf_get_lines(
				buf,
				item.lnum - 1,
				item.lnum,
				false
			)[1] or ""
			api.nvim_buf_set_extmark(
				buf,
				NS,
				item.lnum - 1,
				math.min(math.max(item.col - 1, 0), #line),
				{}
			)
			n = n + 1
		end
	end
	if n == 0 then
		vim.notify("No quickfix items in this buffer", vim.log.levels.INFO)
	end
end

local function map(mode, lhs, rhs, desc, opts)
	vim.keymap.set(
		mode,
		lhs,
		rhs,
		vim.tbl_extend("force", { desc = desc }, opts or {})
	)
end

-- Add one at a time
map("n", "<leader>md", add_and_go(1), "Cursor here, go to next match")
map("n", "<leader>mD", add_and_go(-1), "Cursor here, go to previous match")
map(
	"x",
	"<leader>md",
	add_selection_and_go,
	"Cursor at selection, go to next match"
)
map("n", "<leader>mj", add_and_line(1), "Cursor here, go down")
map("n", "<leader>mk", add_and_line(-1), "Cursor here, go up")
map("n", "<M-Down>", add_and_line(1), "Cursor here, go down")
map("n", "<M-Up>", add_and_line(-1), "Cursor here, go up")
map("n", "<leader>mx", remove_here, "Remove cursor here")

-- Add many at once. zq is an operator Lua and <Cmd> mappings cannot drive,
-- so these are plain or <expr> mappings.
map("n", "<leader>ma", "zq*", "Cursor at every match of word")
map("x", "<leader>ma", function()
	set_search(selection_pattern())
	return "<Esc>zqgn"
end, "Cursor at every match of selection", { expr = true })
map("n", "<leader>mn", "zqgn", "Cursor at every search match")
map("x", "<leader>mn", "zqgn", "Cursor at every search match in selection")
map("x", "<leader>mw", "zqw", "Cursor at every word in selection")
map("n", "<leader>m/", add_at_pattern, "Cursor at every match of a pattern")
map("n", "<leader>mq", add_at_quickfix, "Cursor at each quickfix item")

-- Modes, clearing and restoring
map("n", "<leader>mf", "q=", "Toggle multicursor follow mode")
map("n", "<leader>mr", "gQ", "Restore last multicursors")
map("n", "<leader>mc", M.clear, "Clear all cursors")
map("n", "<Esc>", function()
	return active() and "<Cmd>lua require('configs.multicursor').clear()<CR>"
		or "<Cmd>nohlsearch<CR><Esc>"
end, "Clear cursors, else clear hlsearch", { expr = true })

return M
