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

return M
