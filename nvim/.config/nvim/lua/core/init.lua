local home = os.getenv("HOME") or ""
local function getOS()
	-- return jit.os
	return vim.uv.os_uname().sysname
end
local os_name = getOS()

---@type "mac"|"linux"|"unsupported"|"other"
local os

if os_name == "OSX" then
	os = "mac"
elseif os_name == "Linux" then
	os = "linux"
elseif os_name == "Windows" then
	os = "unsupported"
else
	os = "other"
end
-- Paths come from `vim.fn.stdpath`, NOT from `$HOME .. "/.config/nvim"`: stdpath is the only
-- resolver that honours NVIM_APPNAME (`NVIM_APPNAME=nvim nvim` → `~/.config/nvim`) as
-- well as XDG_CONFIG_HOME / XDG_CACHE_HOME. With the path hardcoded, an install in any directory
-- other than `~/.config/nvim` read its `.snapshots`, `.version` and `.configs` from a foreign
-- directory — the snapshot came back empty and the plugin loader never started.
_G.Config = {
	cache_path = vim.fn.stdpath("cache"),
	home = home,
	os = os,
	remote_cache = {},
	state_cache = {},
	deus_path = vim.fn.stdpath("config"),
	ui = {},
}

if Config.os == "unsupported" then
	print("Your OS is not supported!")
else
	local cinch_path = vim.fn.stdpath("data")
		.. "/site/pack/core/opt/cinch.nvim"

	if not vim.uv.fs_stat(cinch_path) then
		local cinch_repo = "https://github.com/Techdeus88/cinch.nvim"
		local out = vim.fn.system({
			"git",
			"clone",
			"--filter=blob:none",
			cinch_repo,
			cinch_path,
		})
		if vim.v.shell_error ~= 0 then
			vim.api.nvim_echo({
				{ "Failed to clone cinch.nvim:\n", "ErrorMsg" },
				{ out, "WarningMsg" },
				{ "\nPress any key to exit..." },
			}, true, {})
			vim.fn.getchar()
			vim.cmd.cquit()
		end
	end

	vim.cmd.packadd("cinch.nvim")
	local funcs = require("configs.funcs")

	funcs.configs("before")
	require("cinch").setup({
		budget = 5,
		build_timeout = 300,
		confirm = false,
		extensions = {}, -- groups = {}
		features = { "messages", "stats", "updates", "ui" }, -- "groups"
		self = true,
		spec = { "plugins" },
		stats = { zero = "init" },
		ui = { colorscheme = "oxide", start_tall = false, start_even = true },
	})
	funcs.configs("after")
end
