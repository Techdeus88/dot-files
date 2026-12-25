local Configs = {}
---------------------------------------------------------------------------
-- 00: Messages UI, globals, and startup helpers
---------------------------------------------------------------------------
Configs["00_base_start"] = function()
	-- Globals
	require("configs.global").global()
	Config.icons = require("configs.icons")

	local ok, cs = pcall(require, "configs.colorscheme")
	local scheme = cs.current_scheme()
	if ok and scheme == "deus" then
		vim.cmd.colorscheme(scheme)
	end
	vim.opt.messagesopt = "hit-enter,history:500,progress:c,timeout:4000"
	local ui2 = require("vim._core.ui2")
	-- enable() schedules four windows before the first draw: skip their ftplugin searches
	-- Messages and ui2 setup
	ui2.enable({
		enable = true,
		msg = {
			targets = {
				default = "msg",
				list_cmd = "pager",
				lua_error = "pager",
				rpc_error = "pager",
				shell_err = "pager",
				shell_out = "pager",
				verbose = "pager",
			},
			dialog = { height = 0.5 },
			help = { height = 0.5 },
			msg = { height = 0.5 },
			pager = { height = 0.5 },
		},
	})
	-- Hide the native write progress message. BufWritePost echoes its own,
	-- and 'shortmess' W no longer hides this one.
	local ui2_msgs = require("vim._core.ui2.messages")
	local original_msg_show = ui2_msgs.msg_show
	ui2_msgs.msg_show = function(
		kind,
		content,
		replace_last,
		history,
		append,
		id,
		trigger
	)
		if type(id) == "string" and id:find("^nvim%.bufwrite") then
			return
		end
		return original_msg_show(
			kind,
			content,
			replace_last,
			history,
			append,
			id,
			trigger
		)
	end
end
---------------------------------------------------------------------------
-- 10 to 60: Load the rest of the config in order
---------------------------------------------------------------------------
Configs["10_base_options"] = function()
	require("configs.options").global()
	require("configs.defer").setup()
	require("configs.cloak")
end

Configs["20_base_autocmds"] = function()
	require("configs.autocmds")
end

Configs["30_base_commands"] = function()
	require("configs.commands")
end

Configs["40_base_keys"] = function()
	local keys = require("configs.keys")
	keys.apply()
	-- require("configs.pairs")
end

Configs["50_base_configs"] = function()
	require("configs.session")
	require("configs.netrw")
	require("configs.jump")
	require("configs.multicursor")
end

Configs["60_base_langs"] = function()
	-- Remove Neovim's built-in LSP default mappings before Deus installs its own.
	pcall(vim.keymap.del, "n", "grn")
	pcall(vim.keymap.del, { "n", "v" }, "gra")
	pcall(vim.keymap.del, "n", "grr")
	pcall(vim.keymap.del, "n", "gri")
	pcall(vim.keymap.del, "n", "gO")
	pcall(vim.keymap.del, "i", "<C-s>")

	Config.now_if_args(function()
		require("core.langs")
	end)

	Config.now_if_args(function()
		require("core.langs.10_languages").setup_lsp()
	end)
	Config.now_if_args(function()
		require("core.langs.20_formatters")
	end)
	Config.now_if_args(function()
		require("core.langs.30_linters")
	end)
end

Configs["70_base_ui"] = function()
	Config.later_if_args(function()
		require("core.ui.dashboard").setup()
	end)
	Config.now_if_args(function()
		require("core.ui.tabline")
	end)
	Config.now_if_args(function()
		require("core.ui.statusline")
	end)
	-- Always now: a session resumed on VimEnter has 'statuscolumn' set in its windows,
	-- and they draw before anything deferred has loaded
	Config.now(function()
		require("core.ui.statuscolumn")
	end)
	Config.later(function()
		require("core.ui.tooling")
	end)
	Config.later(function()
		require("core.ui.terminal")
	end)
end

Configs["80_base_misc"] = function()
	Config.later(function()
		require("configs.peek")
		require("configs.lazygit")
		require("configs.markdown")
	end)
end

return Configs
