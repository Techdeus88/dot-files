-- Editor-aware utilities: Treesitter-based comment removal.
-- (Helm detection moved to `vim.filetype.add` in configs/base/init.lua — detection is Neovim's own
-- mechanism, not something to fix up afterwards with an autocmd.)
---@module "core.funcs.editor"
local M = {}

function M.terminal()
	local env = vim.env
	if vim.g.neovide then
		return "neovide"
	end -- a GUI, not a terminal
	if env.KITTY_WINDOW_ID then
		return "kitty"
	end
	if env.WEZTERM_PANE then
		return "wezterm"
	end
	if env.GHOSTTY_RESOURCES_DIR then
		return "ghostty"
	end
	if env.ALACRITTY_WINDOW_ID then
		return "alacritty"
	end
	if env.ITERM_SESSION_ID then
		return "iterm"
	end
	if env.TERM_PROGRAM == "vscode" then
		return "vscode"
	end
	if env.TERM_PROGRAM == "Apple_Terminal" then
		return "apple"
	end
	return env.TERM_PROGRAM or env.TERM or "unknown"
end

--- Trailing-edge debounce: `fn` runs once, `ms` after the last call.
---@param fn fun(...)
---@param ms integer
---@return fun(...) call, fun() cancel
function M.debounce(fn, ms)
	local timer = assert(vim.uv.new_timer())
	local unpack_ = table.unpack or unpack
	local function call(...)
		local args = { ... }
		timer:stop()
		timer:start(
			ms,
			0,
			vim.schedule_wrap(function()
				fn(unpack_(args))
			end)
		)
	end
	local function cancel()
		timer:stop()
	end
	return call, cancel
end

function M.write_scratch(lines, ft)
	local win = require("snacks").scratch({ ft = ft or "markdown" })
	if win and win.buf and vim.api.nvim_buf_is_valid(win.buf) then
		vim.api.nvim_buf_set_lines(win.buf, 0, -1, false, lines)
	end
end

function M.append_to_scratch(lines, opts)
	opts = opts or {}
	-- Normalize a single string into a list of lines
	if type(lines) == "string" then
		lines = vim.split(lines, "\n", { plain = true })
	end

	local win = require("snacks").scratch.open(opts)
	if not (win and win.buf and vim.api.nvim_buf_is_valid(win.buf)) then
		return
	end

	-- Append to the end (or replace line 1 if the buffer is currently empty)
	-- j
	local line_count = vim.api.nvim_buf_line_count(win.buf)
	local first_line = vim.api.nvim_buf_get_lines(win.buf, 0, 1, false)[1]
	local start_idx = (line_count == 1 and first_line == "") and 0 or line_count

	vim.api.nvim_buf_set_lines(win.buf, start_idx, -1, false, lines)
end

--- Get all valid buffers
---@param listed_only boolean|nil Only return listed buffers (default: true)
---@return table List of buffer numbers
function M.get_valid_buffers(listed_only)
	listed_only = listed_only ~= false

	local all_bufs = vim.api.nvim_list_bufs()
	local buffers = {}
	for i = 1, #all_bufs do
		local bufnr = all_bufs[i]
		if vim.api.nvim_buf_is_valid(bufnr) then
			if not listed_only or vim.bo[bufnr].buflisted then
				buffers[#buffers + 1] = bufnr
			end
		end
	end
	return buffers
end

-- REMOVED: is_modified() - Only used by close_buffer() which is unused
-- REMOVED: is_empty() - Unused
-- REMOVED: has_file() - Unused
-- REMOVED: get_file_path() - Only used by close_buffer() which is unused
-- REMOVED: close_buffer() - Unused (keymaps use native bdelete commands)

--- Close all buffers except current
---@param force boolean|nil Force close without saving
---@return number Number of closed buffers
function M.close_others(force)
	local current_buf = vim.api.nvim_get_current_buf()
	local buffers = M.get_valid_buffers(true)
	local closed_count = 0

	for _, bufnr in ipairs(buffers) do
		if bufnr ~= current_buf and vim.bo[bufnr].buftype == "" then
			local ok = pcall(
				vim.api.nvim_buf_delete,
				bufnr,
				{ force = force or false }
			)
			if ok then
				closed_count = closed_count + 1
			end
		end
	end

	return closed_count
end

--- Close all buffers
---@param force boolean|nil Force close without saving
---@return boolean success
function M.close_all(force)
	if not force then
		local choice = vim.fn.confirm(
			"Close all buffers? Unsaved changes will be lost!",
			"&Yes\n&No",
			2
		)
		if choice ~= 1 then
			return false
		end
	end

	vim.api.nvim_command("%bdelete" .. (force and "!" or ""))
	vim.api.nvim_command("enew")
	return true
end

-- A plain loop rather than an iterator chain: nvim_list_bufs gives the checker
-- a generic element, and a loop says what an element is without a cast.
local function listed()
	local out = {}
	for _, buf in ipairs(vim.api.nvim_list_bufs()) do
		if vim.bo[buf].buflisted then
			out[#out + 1] = buf
		end
	end
	return out
end

-- Terminals report themselves as modified forever but have nothing to save.
local function unsaved(buf)
	return vim.bo[buf].modified and vim.bo[buf].buftype == ""
end

local function survivor(doomed)
	local cur = vim.api.nvim_get_current_buf()
	if not doomed[cur] and vim.bo[cur].buflisted then
		return cur
	end
	local alt = vim.fn.bufnr("#")
	if
		alt > 0
		and vim.api.nvim_buf_is_valid(alt)
		and not doomed[alt]
		and vim.bo[alt].buflisted
	then
		return alt
	end
	for _, buf in ipairs(listed()) do
		if not doomed[buf] then
			return buf
		end
	end
	return vim.api.nvim_create_buf(true, false)
end

---The buffer an action about "this file" means. In a quickfix window that is
---the entry under the cursor, because the list is where a failing run leaves
---you and the next keypress is about the file it points at.
---@return integer
function M.target()
	local buf = vim.api.nvim_get_current_buf()
	if vim.bo[buf].buftype == "quickfix" then
		local idx = vim.fn.getqflist({ idx = 0 }).idx
		local entry = vim.fn.getqflist({ items = 0 }).items[idx or 0]
		if entry and entry.bufnr and entry.bufnr > 0 then
			return entry.bufnr
		end
	end
	return buf
end

function M.close_other_buffers()
	local cur = vim.api.nvim_get_current_buf()
	for _, buf in ipairs(vim.api.nvim_list_bufs()) do
		if
			buf ~= cur
			and vim.bo[buf].buflisted
			and not vim.bo[buf].modified
			and vim.bo[buf].buftype == ""
		then
			vim.api.nvim_buf_delete(buf, {})
		end
	end
end

---@param side "left"|"right"|"other"
function M.relative(side)
	local bufs = listed()
	local cur = vim.api.nvim_get_current_buf()
	-- Not vim.fn.index(): it answers 0-based with -1 for a miss.
	local idx = 0
	for i, buf in ipairs(bufs) do
		if buf == cur then
			idx = i
			break
		end
	end
	if idx == 0 then
		return side == "other" and bufs or {}
	end
	if side == "left" then
		return vim.list_slice(bufs, 1, idx - 1)
	end
	if side == "right" then
		return vim.list_slice(bufs, idx + 1)
	end
	return vim.list_extend(
		vim.list_slice(bufs, 1, idx - 1),
		vim.list_slice(bufs, idx + 1)
	)
end

---@param targets integer[]
---@param force boolean? discard unsaved changes instead of asking
function M.close(targets, force)
	local doomed = {}
	local dirty = {}
	for _, buf in ipairs(targets) do
		if vim.api.nvim_buf_is_valid(buf) then
			if unsaved(buf) then
				dirty[#dirty + 1] = buf
			else
				doomed[buf] = true
			end
		end
	end

	-- One question for the whole command: a prompt per buffer turns closing ten
	-- of them into ten keystrokes. Cancel means nothing closes, so a "no" is not
	-- half an answer.
	if #dirty > 0 then
		if not force then
			local ask = ("%d buffer(s) have unsaved changes. Discard?"):format(
				#dirty
			)
			if vim.fn.confirm(ask, "&Discard\n&Cancel", 2) ~= 1 then
				return
			end
		end
		for _, buf in ipairs(dirty) do
			doomed[buf] = true
		end
	end

	if not next(doomed) then
		return
	end

	-- Windows have to move off the doomed buffers first: otherwise Neovim picks
	-- each replacement itself and reads a file from disk that the next iteration
	-- deletes again.
	local keep = survivor(doomed)
	for _, win in ipairs(vim.api.nvim_list_wins()) do
		if doomed[vim.api.nvim_win_get_buf(win)] then
			vim.api.nvim_win_set_buf(win, keep)
		end
	end
	for buf in pairs(doomed) do
		local ok, err = pcall(vim.api.nvim_buf_delete, buf, { force = true })
		if not ok then
			vim.notify(
				"could not close buffer " .. buf .. ": " .. tostring(err),
				vim.log.levels.ERROR
			)
		end
	end
	vim.cmd.redrawtabline()
end

-- Get buffer statistics
---@return table Statistics about buffers
function M.get_stats()
	local all_buffers = vim.api.nvim_list_bufs()

	-- PERFORMANCE: Single-pass counting instead of multiple function calls
	local stats = {
		total = #all_buffers,
		valid = 0,
		listed = 0,
		modified = 0,
		files = 0,
		scratch = 0,
	}

	for _, bufnr in ipairs(all_buffers) do
		if vim.api.nvim_buf_is_valid(bufnr) then
			stats.valid = stats.valid + 1

			if vim.bo[bufnr].buflisted then
				stats.listed = stats.listed + 1
			end

			if vim.bo[bufnr].modified then
				stats.modified = stats.modified + 1
			end

			if vim.bo[bufnr].buftype == "" then
				local name = vim.api.nvim_buf_get_name(bufnr)
				if name ~= "" then
					stats.files = stats.files + 1
				else
					stats.scratch = stats.scratch + 1
				end
			end
		end
	end

	return stats
end

--- Pretty print buffer information
---@param bufnr integer|nil Buffer number (current buffer if nil)
function M.print_buffer_info(bufnr)
	bufnr = bufnr or vim.api.nvim_get_current_buf()

	local info = {
		bufnr = bufnr,
		name = vim.api.nvim_buf_get_name(bufnr),
		filetype = vim.bo[bufnr].filetype,
		modified = vim.bo[bufnr].modified,
		readonly = vim.bo[bufnr].readonly,
		lines = vim.api.nvim_buf_line_count(bufnr),
		size_bytes = vim.api.nvim_buf_get_offset(
			bufnr,
			vim.api.nvim_buf_line_count(bufnr)
		),
		buftype = vim.bo[bufnr].buftype,
		buflisted = vim.bo[bufnr].buflisted,
	}

	print(require("configs.icons").kind_icons.List .. " Buffer Information:")
	print("  Buffer Number: " .. info.bufnr)
	print("  File: " .. (info.name ~= "" and info.name or "[No Name]"))
	print("  Type: " .. (info.filetype ~= "" and info.filetype or "none"))
	print(
		"  Buffer Type: " .. (info.buftype ~= "" and info.buftype or "normal")
	)
	print("  Lines: " .. info.lines)
	print("  Size: " .. math.floor(info.size_bytes / 1024) .. " KB")
	print("  Modified: " .. (info.modified and "Yes" or "No"))
	print("  Read-only: " .. (info.readonly and "Yes" or "No"))
	print("  Listed: " .. (info.buflisted and "Yes" or "No"))
end

return M
