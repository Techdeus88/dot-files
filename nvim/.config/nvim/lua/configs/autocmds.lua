-- ~/.config/nvim-new/lua/configs/autocmds.lua
local autocmd = vim.api.nvim_create_autocmd
local funcs = require("configs.funcs")

local function augroup(name, opts)
	opts = opts or { clear = true }
	return vim.api.nvim_create_augroup("user_" .. name, opts)
end

-- go to last loc when opening a buffer
autocmd("BufReadPost", {
	group = augroup("last_loc"),
	callback = function(event)
		local buf = event.buf
		if vim.bo[buf].filetype == "gitcommit" or vim.b[buf].lazyvim_last_loc then
			return
		end
		vim.b[buf].lazyvim_last_loc = true
		local mark = vim.api.nvim_buf_get_mark(buf, '"')
		if mark[1] > 0 and mark[1] <= vim.api.nvim_buf_line_count(buf) then
			funcs.npcall(vim.api.nvim_win_set_cursor, 0, mark)
		end
	end,
})

autocmd("FileType", {
	group = augroup("iskeyword_kebab"),
	pattern = {
		"css",
		"scss",
		"less",
		"html",
		"htmldjango",
		"blade",
		"typescriptreact",
		"javascriptreact",
	},
	callback = function()
		vim.opt_local.iskeyword:append("-")
	end,
})

local insert_ui_perf = augroup("insert_ui_perf")
autocmd("InsertEnter", {
	group = insert_ui_perf,
	callback = function()
		vim.wo.cursorline = false
		vim.wo.number = true -- keep absolute numbers
	end,
})

autocmd("InsertLeave", {
	group = insert_ui_perf,
	callback = function()
		vim.wo.cursorline = true
	end,
})

-- make it easier to close man-files when opened inline
autocmd("FileType", {
	group = augroup("man_unlisted"),
	pattern = { "man" },
	callback = function(event)
		vim.bo[event.buf].buflisted = false
	end,
})

-- close some filetypes with <q>
autocmd("FileType", {
	group = augroup("close_with_q"),
	pattern = {
		"checkhealth",
		"gitsigns-blame",
		"grug-far",
		"help",
		"oil",
		"qf",
		"startuptime",
		"terminal",
	},
	callback = function(event)
		vim.bo[event.buf].buflisted = false
		vim.schedule(function()
			-- The buffer is gone by the time this runs when the session hop
			-- closed it in between, and a keymap on it then raises E920.
			if not vim.api.nvim_buf_is_valid(event.buf) then
				return
			end
			vim.keymap.set("n", "q", function()
				local ok = pcall(vim.cmd.close)
				if not ok then
					funcs.npcall(vim.api.nvim_buf_delete, event.buf, { force = true })
				end
			end, {
				buffer = event.buf,
				silent = true,
				desc = "Quit buffer",
			})
		end)
	end,
})

-- auto-delete terminal buffers when process exits to suppress "process exit N" message
-- (callers that want the output to stick around, e.g. a one-shot diff command,
-- set vim.b.keep_term_on_exit to opt out)
autocmd("TermClose", {
	group = augroup("terminal_close"),
	callback = function(event)
		if vim.b[event.buf].keep_term_on_exit then
			return
		end
		vim.cmd("silent! bdelete! " .. event.buf)
	end,
})

-- Wrap the text filetypes. Spell is left off: toggle it with :set spell, and
-- pick a language with :set spelllang=fr or :set spelllang=en.
autocmd("FileType", {
	group = augroup("wrap_spell"),
	pattern = { "text", "plaintex", "typst", "gitcommit", "markdown" },
	callback = function()
		vim.opt_local.wrap = true
	end,
})

-- Fix conceallevel for json files
autocmd("FileType", {
	group = augroup("json_conceal"),
	pattern = { "json", "jsonc", "json5" },
	callback = function()
		vim.opt_local.conceallevel = 0
	end,
})

-- Auto create dir when saving a file, in case some intermediate directory does not exist
autocmd("BufWritePre", {
	group = augroup("auto_create_dir"),
	callback = function(event)
		if event.match:match("^%w%w+:[\\/][\\/]") then
			return
		end
		local file = vim.uv.fs_realpath(event.match) or event.match
		vim.fn.mkdir(vim.fn.fnamemodify(file, ":p:h"), "p")
	end,
})

---------------------------------------------------------------------------
-- startup timings (requires vim.g.start to be set at the top of init.lua)
---------------------------------------------------------------------------
autocmd("VimEnter", {
	once = true,
	callback = function()
		vim.g.startup_ms = (vim.uv.hrtime() - vim.g.start) / 1e6
	end,
})

autocmd("UIEnter", {
	once = true,
	callback = function()
		vim.g.ui_loaded_ms = (vim.uv.hrtime() - vim.g.start) / 1e6
	end,
})

---------------------------------------------------------------------------
-- Yank highlight
---------------------------------------------------------------------------
autocmd("TextYankPost", {
	group = augroup("YankHighlight", { clear = true }),
	pattern = "*",
	callback = function()
		vim.hl.hl_op()
	end,
})

---------------------------------------------------------------------------
-- Resize splits when the window is resized
---------------------------------------------------------------------------
-- 'autoread' gets its own file watchers, so a file changed outside nvim is read
local resize_timer
autocmd("VimResized", {
	group = augroup("resize_splits"),
	callback = function()
		if resize_timer then
			resize_timer:stop()
			resize_timer:close()
		end
		local tab = vim.fn.tabpagenr()
		resize_timer = vim.defer_fn(function()
			resize_timer = nil
			vim.cmd("tabdo wincmd =")
			vim.cmd("tabnext " .. tab)
		end, 100)
	end,
})

---------------------------------------------------------------------------
-- Set tab-spacing to 2 for particular filetypes
---------------------------------------------------------------------------
autocmd("FileType", {
	pattern = {
		"c",
		"cpp",
		"dart",
		"haskell",
		"objc",
		"objcpp",
		"ruby",
		"markdown",
		"org",
		"javascript",
		"typescript",
		"javascriptreact",
		"typescriptreact",
		"json",
		"html",
		"css",
	},
	callback = function()
		vim.opt_local.tabstop = 2
		vim.opt_local.shiftwidth = 2
	end,
	group = augroup("TwoSpaceIndent", { clear = true }),
})
---------------------------------------------------------------------------
-- Tree-sitter highlighting, without waiting for the nvim-treesitter plugin
---------------------------------------------------------------------------
local max_highlight_bytes = 1.5 * 1024 * 1024
-- Prose filetypes: plain Vim syntax instead of tree-sitter highlighting
local ts_disabled_fts = { markdown = true, text = true }

autocmd("FileType", {
	group = augroup("TreesitterStart", { clear = true }),
	callback = function(ev)
		local started = vim.b[ev.buf].ts_highlight -- some built-in ftplugins start it
		local size = vim.fn.getfsize(vim.api.nvim_buf_get_name(ev.buf))
		if started or size >= max_highlight_bytes or ts_disabled_fts[ev.match] then
			return
		end
		if vim.bo[ev.buf].buftype == "" then
			pcall(vim.treesitter.start, ev.buf)
		elseif ev.match ~= "dashboard" then
			vim.schedule(function()
				if vim.api.nvim_buf_is_valid(ev.buf) then
					pcall(vim.treesitter.start, ev.buf)
				end
			end)
		end
	end,
})

---------------------------------------------------------------------------
-- Netrw buffer mappings
---------------------------------------------------------------------------
autocmd("FileType", {
	group = augroup("NetrwMappings", { clear = true }),
	pattern = "netrw",
	callback = function(ev)
		local buf = ev.buf
		local map = function(lhs, rhs, opts)
			opts = vim.tbl_extend("force", { buffer = buf, silent = true }, opts or {})
			vim.keymap.set("n", lhs, rhs, opts)
		end

		map("<C-c>", "<cmd>bd<CR>", { desc = "Close netrw buffer" })
		map("<Tab>", "mf", { remap = true, desc = "Mark file" })
		map("<S-Tab>", "mF", { remap = true, desc = "Unmark all files" })

		map("%", function()
			local dir = vim.b.netrw_curdir or vim.fn.expand("%:p:h")
			vim.ui.input({ prompt = "Enter filename: " }, function(input)
				if not input or input == "" then
					return
				end
				vim.fn.system({ "touch", dir .. "/" .. input })
				vim.api.nvim_feedkeys(vim.keycode("<C-l>"), "n", false)
			end)
		end, { desc = "Create file" })
	end,
})

---------------------------------------------------------------------------
-- Save message
---------------------------------------------------------------------------
local function format_size(bytes)
	if bytes < 1024 then
		return bytes .. "B"
	end
	local units, i = { "KB", "MB", "GB" }, 0
	repeat
		bytes, i = bytes / 1024, i + 1
	until bytes < 1024 or i == #units
	return ("%.1f%s"):format(bytes, units[i])
end

autocmd("BufWritePost", {
	group = augroup("SaveMessage", { clear = true }),
	callback = function(ev)
		local path = vim.api.nvim_buf_get_name(ev.buf)
		local name = vim.fn.fnamemodify(path, ":t")
		local lines = vim.api.nvim_buf_line_count(ev.buf)
		local size = format_size(math.max(vim.fn.getfsize(path), 0))

		vim.api.nvim_echo({
			{
				"Saved: " .. name .. " | " .. os.date("%H:%M:%S") .. "\n",
				"DiagnosticOk",
			},
			{
				("%d %s | %s filesize"):format(lines, lines == 1 and "line" or "lines", size),
				"Comment",
			},
		}, false, {})
	end,
})

---------------------------------------------------------------------------
-- LSP progress notifications
---------------------------------------------------------------------------
local progress = vim.defaulttable()
local spinner = { "⠋", "⠙", "⠹", "⠸", "⠼", "⠴", "⠦", "⠧", "⠇", "⠏" }
local pending, flush_timer = {}, nil

local function flush()
	flush_timer = nil
	for _, p in pairs(pending) do
		vim.notify(p.msg, vim.log.levels.INFO, {
			id = "lsp_progress",
			title = p.name,
			opts = function(notif)
				notif.icon = p.busy and spinner[math.floor(vim.uv.hrtime() / (1e6 * 80)) % #spinner + 1] or " "
			end,
		})
	end
	pending = {}
end

autocmd("LspProgress", {
	group = augroup("LspProgressNotify", { clear = true }),
	---@param ev {data: {client_id: integer, params: lsp.ProgressParams}}
	callback = function(ev)
		local client = vim.lsp.get_client_by_id(ev.data.client_id)
		local value = ev.data.params.value
		if not client or type(value) ~= "table" then
			return
		end

		-- Update the entry for this token, or append a new one
		local token = ev.data.params.token
		local items = progress[client.id]
		local entry
		for _, item in ipairs(items) do
			if item.token == token then
				entry = item
				break
			end
		end
		if not entry then
			entry = { token = token }
			items[#items + 1] = entry
		end

		entry.done = value.kind == "end"
		local pct = entry.done and 100 or value.percentage or 100
		entry.msg = ("[%3d%%] %s%s"):format(pct, value.title or "", value.message and (" " .. value.message) or "")
		-- messages: every token's line (finished ones included, so "100%" shows once)
		-- active:   tokens still running; kept for the next event
		local messages, active = {}, {}
		for _, item in ipairs(items) do
			messages[#messages + 1] = item.msg
			if not item.done then
				active[#active + 1] = item
			end
		end
		progress[client.id] = active

		-- Remember the latest state per client; one timer sends it to the screen
		pending[client.id] = {
			name = client.name,
			msg = table.concat(messages, "\n"),
			busy = #active > 0,
		}
		if not flush_timer then
			flush_timer = vim.defer_fn(flush, 200)
		end
	end,
})

local ns = vim.api.nvim_create_namespace("search_count_vt")
local function show_search_count()
	vim.api.nvim_buf_clear_namespace(0, ns, 0, -1)
	if vim.v.hlsearch == 0 or vim.fn.getreg("/") == "" then
		return
	end

	local ok, sc = pcall(vim.fn.searchcount, { maxcount = 999, timeout = 10 })
	-- only show when the cursor is actually sitting on a match
	if not ok or sc.total == 0 or sc.exact_match == 0 then
		return
	end

	local total = sc.incomplete == 2 and (">" .. sc.maxcount) or sc.total
	local row = vim.api.nvim_win_get_cursor(0)[1] - 1
	vim.api.nvim_buf_set_extmark(0, ns, row, 0, {
		virt_text = {
			{ ("  %d of %s"):format(sc.current, total), "Comment" },
		},
		virt_text_pos = "eol", -- or 'right_align'
	})
end

local grp = vim.api.nvim_create_augroup("SearchCountVT", { clear = true })
local debounce = require("configs.funcs.editor").debounce
local draw_search_count = debounce(show_search_count, 80)

autocmd("CursorMoved", {
	group = grp,
	callback = function()
		vim.api.nvim_buf_clear_namespace(0, ns, 0, -1)
		draw_search_count()
	end,
})

autocmd("CmdlineLeave", {
	group = grp,
	pattern = { "/", "?" },
	callback = function()
		draw_search_count()
	end,
})

-- Config.new_autocmd("User", "BlinkCmpMenuOpen", function()
-- 	require("copilot.suggestion").dismiss()
-- 	vim.b.copilot_suggestion_hidden = true
-- end, "Dismiss copilot suggestion when cmp menu opens")

-- Config.new_autocmd("User", "BlinkCmpMenuClose", function()
-- 	vim.b.copilot_suggestion_hidden = false
-- end, "Restore copilot suggestion when cmp menu closes")

-- Commits, pushes and pulls don't touch HEAD's file, so also refresh on these
Config.new_autocmd({ "FocusGained", "BufWritePost" }, "*", function()
	for root in pairs(Config.state_cache) do
		funcs.schedule_refresh(root)
	end
end, "Refresh git state")

Config.new_autocmd("User", "NeogitStatusRefreshed", function()
	for root in pairs(Config.state_cache) do
		funcs.refresh_git_state(root)
	end
end, "Refresh git state after Neogit")
