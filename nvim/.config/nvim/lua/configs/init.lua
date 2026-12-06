local Configs = {}
local keys = require("configs.keys")
---------------------------------------------------------------------------
-- 00: Messages UI, globals, and startup helpers
---------------------------------------------------------------------------
Configs["00_base_start"] = function()
	-- vim.cmd([[colorscheme gore]]) -- (Only use when gore is base)
	vim.o.messagesopt = "hit-enter,history:500,progress:c,timeout:4000"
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

	-- Globals
	vim.g.mapleader = " "
	vim.g.maplocalleader = "\\"

	vim.g.loaded_python3_provider = 0
	vim.g.loaded_node_provider = 0
	vim.g.loaded_perl_provider = 0
	vim.g.loaded_ruby_provider = 0

	vim.g.netrw_liststyle = 1 -- Long listing view
	vim.g.netrw_sort_by = "size"

	-- Icons (keep your existing Config.icons and Config.kind_icons tables here, unchanged)
	Config.icons = {
		branch = " ",
		bullet = "•",
		open_bullet = "○",
		ok = "✔",
		d_chev = "∨",
		ellipses = "…",
		document = "≡",
		lock = "",
		r_chev = ">",
		warning = " ",
		error = " ",
		info = "󰌶 ",
		lsp = "\u{F048B}",
		formatter = "\u{F0262}",
		linter = "\u{F0A2E}",
	}

	Config.kind_icons = {
		Array = " 󰅪 ",
		BlockMappingPair = " 󰅩 ",
		Boolean = "  ",
		BreakStatement = " 󰙧 ",
		Call = " 󰃷 ",
		CaseStatement = " 󰨚 ",
		Class = "  ",
		Color = "  ",
		Constant = "  ",
		Constructor = " 󰆧 ",
		ContinueStatement = "  ",
		Copilot = "  ",
		Declaration = " 󰙠 ",
		Delete = " 󰩺 ",
		DoStatement = " 󰑖 ",
		Element = " 󰅩 ",
		Enum = "  ",
		EnumMember = "  ",
		Event = "  ",
		Field = "  ",
		File = "  ",
		Folder = "  ",
		ForStatement = "󰑖 ",
		Function = " 󰆧 ",
		GotoStatement = " 󰁔 ",
		Identifier = " 󰀫 ",
		IfStatement = " 󰇉 ",
		Interface = "  ",
		Keyword = "  ",
		List = " 󰅪 ",
		Log = " 󰦪 ",
		Lsp = "  ",
		Macro = " 󰁌 ",
		MarkdownH1 = " 󰉫 ",
		MarkdownH2 = " 󰉬 ",
		MarkdownH3 = " 󰉭 ",
		MarkdownH4 = " 󰉮 ",
		MarkdownH5 = " 󰉯 ",
		MarkdownH6 = " 󰉰 ",
		Method = " 󰆧 ",
		Module = " 󰅩 ",
		Namespace = " 󰅩 ",
		Null = " 󰢤 ",
		Number = " 󰎠 ",
		Object = " 󰅩 ",
		Operator = "  ",
		Package = " 󰆧 ",
		Pair = " 󰅪 ",
		Property = "  ",
		Reference = "  ",
		Regex = "  ",
		Repeat = " 󰑖 ",
		Return = " 󰌑 ",
		RuleSet = " 󰅩 ",
		Scope = " 󰅩 ",
		Section = " 󰅩 ",
		Snippet = "  ",
		Specifier = " 󰦪 ",
		Statement = " 󰅩 ",
		String = "  ",
		Struct = "  ",
		SwitchStatement = " 󰨙 ",
		Table = " 󰅩 ",
		Terminal = "  ",
		Text = " 󰀬 ",
		Type = "  ",
		TypeParameter = "  ",
		Unit = "  ",
		Value = "  ",
		Variable = "  ",
		WhileStatement = " 󰑖 ",
	}

	Config.nonprog_modes = {
		markdown = true,
		org = true,
		orgagenda = true,
		text = true,
	}

	-- Same icons as kind_icons, with a trailing space for completion menus
	Config.kind_icons_spaced = {}
	for key, value in pairs(Config.kind_icons) do
		Config.kind_icons_spaced[key] = value .. " "
	end

	local funcs = require("configs.funcs")
	-- Autocmd helpers. clear = true makes re-sourcing the config safe.
	local augroup =
		vim.api.nvim_create_augroup("custom-config", { clear = true })

	Config.new_autocmd = function(event, pattern, callback, desc)
		vim.api.nvim_create_autocmd(event, {
			group = augroup,
			pattern = pattern,
			callback = callback,
			desc = desc,
		})
	end

	Config.on_packchanged = function(plugin_name, kinds, callback, desc)
		Config.new_autocmd("PackChanged", "*", function(ev)
			local name, kind = ev.data.spec.name, ev.data.kind
			if not (name == plugin_name and vim.tbl_contains(kinds, kind)) then
				return
			end
			if not ev.data.active then
				vim.cmd.packadd(plugin_name)
			end
			callback(ev.data)
		end, desc)
	end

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

	Config.group_number = function(num, sep)
		if num < 1000 then
			return tostring(num)
		end

		local grouped = tostring(num)
			:reverse()
			:gsub("(%d%d%d)", "%1" .. sep:reverse())
			:reverse()
		return (grouped:gsub("^" .. vim.pesc(sep), ""))
	end
	-- Startup scheduling helpers. mini.misc replaces these once it loads.
	-- Until then they do the same job, using cinch when available.
	Config.time = Config.time
		or function(name, f)
			local Cinch = package.loaded["cinch"]
			return Cinch and Cinch.time and Cinch.time(name, f) or f
		end

	local config_lua = vim.fn.stdpath("config") .. "/lua/"

	-- Profile label: when `f` runs and where it was defined
	local function label(when, f)
		local info = debug.getinfo(f, "S")
		local file =
			info.source:gsub("^@", ""):gsub("^" .. vim.pesc(config_lua), "")
		return ("%s %s:%d"):format(when, file, info.linedefined)
	end

	local function safely(when, f)
		local Cinch = package.loaded["cinch"]
		f = Config.time(label(when, f), f)

		if Cinch and when == "now" then
			return Cinch.now(f)
		end
		if Cinch and when == "later" then
			return Cinch.later(f)
		end

		local function run()
			local ok, err = xpcall(f, debug.traceback)
			if not ok then
				vim.notify(err, vim.log.levels.ERROR)
			end
		end

		if when == "now" then
			return run()
		end
		if when == "later" then
			return vim.schedule(run)
		end

		local kind, what = when:match("^(%a+):(.+)$")
		if kind == "event" then
			vim.api.nvim_create_autocmd(what, { once = true, callback = run })
		elseif kind == "filetype" then
			vim.api.nvim_create_autocmd("FileType", {
				pattern = what,
				once = true,
				callback = run,
			})
		end
	end

	Config.now = Config.now or function(f)
		safely("now", f)
	end

	Config.later = Config.later or function(f)
		safely("later", f)
	end

	Config.now_if_args = Config.now_if_args
		or (vim.fn.argc(-1) > 0 and Config.now or Config.later)

	Config.later_if_args = Config.later_if_args
		or (vim.fn.argc(-1) > 0 and Config.later or Config.now)

	Config.on_event = Config.on_event
		or function(ev, f)
			safely("event:" .. ev, f)
		end

	Config.on_filetype = Config.on_filetype
		or function(ft, f)
			safely("filetype:" .. ft, f)
		end

	Config.hl_str = function(hl, str)
		return "%#" .. hl .. "#" .. str .. "%*"
	end
end
---------------------------------------------------------------------------
-- 10 to 60: Load the rest of the config in order
---------------------------------------------------------------------------
Configs["10_base_options"] = function()
	require("configs.options").global()
	require("configs.defer").setup()
end

Configs["20_base_autocmds"] = function()
	require("configs.autocmds")
end

Configs["30_base_commands"] = function()
	require("configs.commands")
end

Configs["40_base_keys"] = function()
	keys.apply()
	require("configs.pairs")
end

Configs["50_base_ui"] = function()
	Config.later_if_args(function()
		require("core.ui.dashboard").setup()
	end)
	Config.now_if_args(function()
		require("core.ui.tabline")
	end)
	Config.now_if_args(function()
		require("core.ui.statusline")
	end)
	Config.later(function()
		require("core.ui.tooling")
	end)
	Config.later(function()
		require("core.ui.terminal")
	end)
end

Configs["60_base_langs"] = function()
	local Cinch = require("cinch")
	-- Remove Neovim's built-in LSP default mappings before Deus installs its own.
	pcall(vim.keymap.del, "n", "grn")
	pcall(vim.keymap.del, { "n", "v" }, "gra")
	pcall(vim.keymap.del, "n", "grr")
	pcall(vim.keymap.del, "n", "gri")
	pcall(vim.keymap.del, "n", "gO")
	pcall(vim.keymap.del, "i", "<C-s>")

	Cinch.later(function()
		require("core.langs.10_languages").setup_lsp()
	end, { replay = true })
	Cinch.later(function()
		require("core.langs.20_formatters")
	end, { replay = true })
	Cinch.later(function()
		require("core.langs.30_linters")
	end, { replay = true })
end

return Configs
