local M = {}

-- Read the saved scheme from colorscheme.txt (stdpath("data")); falls back to
-- configs.colorscheme.default_scheme if the file is missing or holds an unknown name
function M.get_colorscheme()
	local ok, cs = pcall(require, "configs.colorscheme")
	if not ok then
		return "oxide"
	end
	return cs.current_scheme()
end

function M.terminal()
	local env = vim.env
	if vim.g.neovide then
		return "neovide"
	end -- a GUI, not a terminal
	if env.REX_BLOCK or env.REX_SESSION then
		return "rex"
	end -- first: Rex runs Ghostty's engine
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

function M.npcall(fn, ...)
	local ok, res = pcall(fn, ...)
	if ok then
		return res
	end
end

--- Was nvim started with a directory, as in `nvim .`?
function M.opens_directory()
	return vim.iter(vim.fn.argv()):any(function(arg)
		return vim.fn.isdirectory(arg) == 1
	end)
end

return M
