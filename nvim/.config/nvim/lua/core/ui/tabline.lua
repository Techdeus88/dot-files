-- ============================================================================
-- TABLINE
-- ============================================================================

local num_icons = {
	"󰎤 ",
	"󰎧 ",
	"󰎪 ",
	"󰎭 ",
	"󰎱 ",
	"󰎳 ",
	"󰎶 ",
	"󰎹 ",
	"󰎼 ",
	"󰽽 ",
}

-- Buffers that are actual files: listed, a normal buftype (quickfix, help,
-- terminal and plugin panes like Trouble set one) and a name
local function is_file(buf)
	return vim.api.nvim_buf_is_valid(buf)
		and vim.bo[buf].buflisted
		and vim.bo[buf].buftype == ""
		and vim.api.nvim_buf_get_name(buf) ~= ""
end

local function is_float(win)
	return vim.api.nvim_win_get_config(win).relative ~= ""
end

-- The files each tab page has had open, in the order they were first entered
-- there. Keyed by tabpage handle, which stays the same when tabs are moved or
-- closed around it; the tab number does not.
local tab_bufs = {}

local function remember(buf, tab)
	tab = tab or vim.api.nvim_get_current_tabpage()
	if not is_file(buf) then
		return
	end
	local list = tab_bufs[tab] or {}
	tab_bufs[tab] = list
	if not vim.tbl_contains(list, buf) then
		list[#list + 1] = buf
	end
end

-- A tab page's files: the ones entered there, plus any on screen in it that
-- weren't (a restored session lays windows out without entering each one)
local function file_buffers(tab)
	tab = tab or vim.api.nvim_get_current_tabpage()
	for _, win in ipairs(vim.api.nvim_tabpage_list_wins(tab)) do
		if not is_float(win) then
			remember(vim.api.nvim_win_get_buf(win), tab)
		end
	end
	return vim.tbl_filter(is_file, tab_bufs[tab] or {})
end

-- Listed files no tab page holds yet (a session's hidden `badd` buffers, or
-- ones opened before this module loaded) go to the current tab page
local function adopt_orphans()
	-- A restored session leaves each tab page the list it was saved with
	-- (configs/session.lua); that replaces whatever the tab page held before
	for _, tab in ipairs(vim.api.nvim_list_tabpages()) do
		local saved = vim.t[tab].tabline_bufs
		if saved then
			tab_bufs[tab] = vim.tbl_filter(is_file, saved)
			vim.t[tab].tabline_bufs = nil
		end
	end
	-- Files on screen belong to the tab page they're on, whichever that is
	for _, tab in ipairs(vim.api.nvim_list_tabpages()) do
		file_buffers(tab)
	end
	local held = {}
	for _, list in pairs(tab_bufs) do
		for _, buf in ipairs(list) do
			held[buf] = true
		end
	end
	for _, buf in ipairs(vim.api.nvim_list_bufs()) do
		if not held[buf] then
			remember(buf)
		end
	end
end

local scope = vim.api.nvim_create_augroup("UserConfigTablineScope", { clear = true })

vim.api.nvim_create_autocmd("BufEnter", {
	group = scope,
	callback = function(ev)
		-- A picker's preview is a float; the file isn't open in the tab yet
		if not is_float(0) then
			remember(ev.buf)
		end
	end,
})

vim.api.nvim_create_autocmd({ "BufDelete", "BufWipeout" }, {
	group = scope,
	callback = function(ev)
		for _, list in pairs(tab_bufs) do
			for i = #list, 1, -1 do
				if list[i] == ev.buf then
					table.remove(list, i)
				end
			end
		end
	end,
})

vim.api.nvim_create_autocmd("TabClosed", {
	group = scope,
	callback = function()
		for tab in pairs(tab_bufs) do
			if not vim.api.nvim_tabpage_is_valid(tab) then
				tab_bufs[tab] = nil
			end
		end
	end,
})

vim.api.nvim_create_autocmd("SessionLoadPost", {
	group = scope,
	callback = adopt_orphans,
})

-- A tab page's files, for configs/session.lua to save
Config.ui.tab_files = file_buffers

adopt_orphans()

-- ----------------------------------------------------------------------------
-- Tab names: `t:tabname`, asked for once when a tab page is created
-- ----------------------------------------------------------------------------

---Ask for a tab page's name. Empty clears it, <Esc> leaves it as it was.
---@param tab? integer tabpage handle, the current one by default
local function name_tab(tab)
	tab = tab or vim.api.nvim_get_current_tabpage()
	vim.ui.input(
		{ prompt = "Tab name: ", default = vim.t[tab].tabname or "" },
		function(input)
			if input == nil or not vim.api.nvim_tabpage_is_valid(tab) then
				return
			end
			input = vim.trim(input)
			vim.t[tab].tabname = input ~= "" and input or nil
			vim.cmd.redrawtabline()
		end
	)
end

vim.api.nvim_create_autocmd("TabNewEntered", {
	group = scope,
	callback = function()
		-- Not for `nvim -p` or the tab pages a session puts back
		if vim.v.vim_did_enter == 0 or vim.g.SessionLoad == 1 then
			return
		end
		local tab = vim.api.nvim_get_current_tabpage()
		-- Scheduled so `:tabnew file` has put its buffer in the window first
		vim.schedule(function()
			if tab ~= vim.api.nvim_get_current_tabpage() then
				return
			end
			-- Plugin and help tabs (diff views, git UIs, `:tab help`) aren't asked
			if vim.bo.buftype ~= "" then
				return
			end
			name_tab(tab)
		end)
	end,
})

vim.api.nvim_create_user_command("TabRename", function(args)
	if args.args == "" then
		return name_tab()
	end
	vim.t.tabname = args.args
	vim.cmd.redrawtabline()
end, { nargs = "?", desc = "Name the current tab page (prompts without an argument)" })

-- Always-visible base component: folder icon and the CWD's directory name only.
-- Its background is the tabline's, a couple of shades lighter, so it reads as
-- bleeding into the buffer items next to it.
local function set_base_hl()
	local function bg_of(name)
		return vim.api.nvim_get_hl(0, { name = name, link = false }).bg
	end
	local bg = bg_of("TabLineFill") or bg_of("Normal")
	local fg = vim.api.nvim_get_hl(0, { name = "Normal", link = false }).fg
	if not bg then
		return vim.api.nvim_set_hl(0, "TabLineBase", { link = "TabLineFill" })
	end
	-- Blend each channel 8% towards white
	local lighter = 0
	for shift = 16, 0, -8 do
		local c = math.floor(
			bit.band(bit.rshift(bg, shift), 0xff) * 0.92 + 255 * 0.08 + 0.5
		)
		lighter = lighter + bit.lshift(c, shift)
	end
	vim.api.nvim_set_hl(0, "TabLineBase", { bg = lighter, fg = fg })
end

set_base_hl()

vim.api.nvim_create_autocmd("ColorScheme", {
	group = vim.api.nvim_create_augroup(
		"UserConfigTablineBase",
		{ clear = true }
	),
	callback = set_base_hl,
})

local width = vim.fn.strdisplaywidth

-- '%' is special in a tabline string: unescaped, a file named `%{expr}` would have
-- its expression evaluated on every redraw
local function escape(s)
	return (s:gsub("%%", "%%%%"))
end

---@return string format, integer cells
local function base()
	local cwd = vim.fn.getcwd()
	local dir = cwd == "/" and "~/" or vim.fn.fnamemodify(cwd, ":t")
	local text = ("  󰉋 %s  "):format(dir)
	return "%#TabLineBase#" .. escape(text), width(text)
end

-- Tab pages, right-aligned: the number, then the name given with :TabRename
---@return string format, integer cells
local function tabs()
	local n = vim.fn.tabpagenr("$")
	local cur = vim.fn.tabpagenr()
	local out, cells = { "%=" }, 0 -- everything after `%=` sits at the right edge
	for t = 1, n do
		local hl = t == cur and "%#TabLineSel#" or "%#TabLine#"
		local name = vim.fn.gettabvar(t, "tabname", "")
		local label = name == "" and (" %d "):format(t)
			or (" %d %s "):format(t, name)
		cells = cells + width(label) + 2 -- the close button and the space after it
		-- %<t>T ... %T: left-click jumps to tab t
		-- %<t>X ✕ %X: a close button for that tab
		out[#out + 1] = ("%%%dT%s%s%%%dX✕%%X %%T"):format(
			t,
			hl,
			escape(label),
			t
		)
	end
	return table.concat(out) .. "%#TabLineFill#", cells
end

-- Which items to draw when they don't all fit: the active one, then its neighbours
-- on both sides for as long as there's room
---@param items { cells: integer }[]
---@param active integer
---@param room integer cells available for items
---@return integer first
---@return integer last
local function visible_range(items, active, room)
	local total = 0
	for _, it in ipairs(items) do
		total = total + it.cells
	end
	if total <= room then
		return 1, #items
	end
	local first, last = active, active
	-- 4: the "‹ " and " ›" that mark hidden items
	local left = room - 4 - items[active].cells
	while true do
		local grew = false
		if last < #items and items[last + 1].cells <= left then
			last, grew = last + 1, true
			left = left - items[last].cells
		end
		if first > 1 and items[first - 1].cells <= left then
			first, grew = first - 1, true
			left = left - items[first].cells
		end
		if not grew then
			return first, last
		end
	end
end

-- The file last active, so the items stay put while a non-file window has focus
local last_active

function Config.tb_render()
	local current = vim.api.nvim_get_current_buf()
	local items, active = {}, 1
	for i, buf in ipairs(file_buffers()) do
		local name = vim.fn.fnamemodify(vim.api.nvim_buf_get_name(buf), ":t")
		local icon = num_icons[i] or (tostring(i) .. " ")
		local modified = vim.bo[buf].modified and "● " or ""
		local text = (" %s%s %s"):format(icon, name, modified)
		items[i] = { buf = buf, text = text, cells = width(text) }
		if buf == current then
			active, last_active = i, buf
		elseif buf == last_active and active == 1 then
			active = i
		end
	end

	local base_str, base_cells = base()
	local tabs_str, tabs_cells = tabs()
	local out = { base_str }
	if #items > 0 then
		local room = vim.o.columns - base_cells - tabs_cells
		local first, last = visible_range(items, active, room)
		if first > 1 then
			out[#out + 1] = "%#TabLine#‹ "
		end
		for i = first, last do
			local it = items[i]
			-- %<buf>@...@ ... %X makes the item clickable; the click handler gets the buffer number
			out[#out + 1] = ("%%%d@v:lua.Config.tb_click@%s%s%%X"):format(
				it.buf,
				it.buf == current and "%#TabLineSel#" or "%#TabLine#",
				escape(it.text)
			)
		end
		if last < #items then
			out[#out + 1] = "%#TabLine# ›"
		end
	end
	return table.concat(out) .. "%#TabLineFill#" .. tabs_str
end

function Config.tb_click(buf, _, button, _)
	if not vim.api.nvim_buf_is_valid(buf) then
		return
	end
	if button == "l" then
		vim.api.nvim_set_current_buf(buf)
	elseif button == "m" then
		local ok, bufremove = pcall(require, "mini.bufremove")
		if ok then
			bufremove.delete(buf)
		else
			vim.api.nvim_buf_delete(buf, {})
		end
	end
end

-- Close the tab if this is its only window (and not the last tab), otherwise
-- delete the buffer with 'mini.bufremove' to keep the window layout
local function smart_close_buffer()
	local is_normal = function(win)
		return vim.api.nvim_win_get_config(win).relative == ""
	end
	local wins = vim.tbl_filter(is_normal, vim.api.nvim_tabpage_list_wins(0))
	if #wins == 1 and vim.fn.tabpagenr("$") > 1 then
		vim.cmd("tabclose")
	else
		require("mini.bufremove").delete()
	end
end
vim.keymap.set(
	"n",
	"<leader>bd",
	smart_close_buffer,
	{ desc = "Smart close buffer/tab" }
)

-- Cycle through the tabline's items, wrapping; from a non-file window (quickfix,
-- help) <Tab> goes to the first file and <S-Tab> to the last
local function cycle(step)
	local bufs = file_buffers()
	if #bufs == 0 then
		return
	end
	local at = vim.fn.index(bufs, vim.api.nvim_get_current_buf())
	local next_i = at < 0 and (step > 0 and 1 or #bufs)
		or ((at + step) % #bufs + 1)
	vim.api.nvim_set_current_buf(bufs[next_i])
end
-- Plain `<Tab>` is also `<C-i>` (jump forward) in terminals without CSI-u key encoding;
-- Ghostty sends CSI-u, so there both keys work
vim.keymap.set("n", "<Tab>", function()
	cycle(1)
end, { desc = "Next file (tabline)" })
vim.keymap.set("n", "<S-Tab>", function()
	cycle(-1)
end, { desc = "Previous file (tabline)" })
-- No <leader><Tab> twins: <leader><Tab> is the tabs group (configs/keymaps/tab.lua)

vim.o.showtabline = 2
vim.o.tabline = "%!v:lua.Config.tb_render()"

-- Filetypes that get no tabline. Read on every check, so other files can add to it.
Config.ui.tabline_ignore_ft = Config.ui.tabline_ignore_ft
	or { "dashboard", "snacks_dashboard" }

-- What showtabline was before an ignored buffer hid it; nil while nothing is hidden,
-- so a manual toggle in configs/init.lua is left alone
local tl_saved
local function tl_update()
	-- Floats (pickers, notifications) open over the window; keep its state under them
	if vim.api.nvim_win_get_config(0).relative ~= "" then
		return
	end
	local ignored =
		vim.tbl_contains(Config.ui.tabline_ignore_ft, vim.bo.filetype)
	if ignored and vim.o.showtabline ~= 0 then
		tl_saved, vim.o.showtabline = vim.o.showtabline, 0
	elseif not ignored and tl_saved then
		vim.o.showtabline, tl_saved = tl_saved, nil
	end
end

vim.api.nvim_create_autocmd({ "BufEnter", "WinEnter", "FileType" }, {
	group = vim.api.nvim_create_augroup("UserConfigTabline", { clear = true }),
	callback = tl_update,
})
-- Loaded in `later` without file args, after the dashboard is already up
tl_update()
