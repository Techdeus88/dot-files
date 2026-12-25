local funcs = require("configs.funcs")
local icons = require("configs.icons")

local cmd = vim.api.nvim_create_user_command

cmd("CloseFloatWindows", function()
	funcs.close_float_windows()
end, { desc = "Close all floating windows" })

cmd("FocusFloatWindow", function()
	funcs.focus_float_window()
end, { desc = "Focus the next floating window" })

cmd("SetGlobalPath", function()
	funcs.set_global_path()
end, { desc = "Set the global working directory" })

cmd("SetWindowPath", function()
	funcs.set_window_path()
end, { desc = "Set the window-local working directory" })
-- Safe :w wrapped in pcall so write errors are non-fatal in macros/scripts.

cmd("Save", function()
	vim.schedule(function()
		pcall(vim.cmd, "w")
	end)
end, { desc = "Save the current buffer (safe :w)" })

cmd("SetCwdHere", function()
	local dir = vim.fn.expand("%:p:h")
	vim.cmd("cd " .. vim.fn.fnameescape(dir))
	print("CWD set to " .. dir)
end, { desc = "Set CWD to the directory of the current file" })

cmd("ScratchWrite", function(command)
	local lines = {}

	-- Grab visually selected or ranged lines if passed
	if command.range > 0 then
		lines = vim.api.nvim_buf_get_lines(
			0,
			command.line1 - 1,
			command.line2,
			false
		)
	end

	-- Append any inline text passed after :ScratchWrite
	if command.args ~= "" then
		table.insert(lines, command.args)
	end

	if #lines > 0 then
		funcs.append_to_scratch(lines, { ft = "markdown" })
	end
end, { nargs = "*", range = true, desc = "Send live lines to Snacks scratch" })

local function send_to_scratch(lines, opts)
	local default_opts = {
		win = {
			title = " Scratch ",
			title_pos = "center", -- Optional: "left" | "center" | "right"
			width = 70, -- columns, or a fraction like 0.6
			height = 0.7, -- fraction of the editor height
			border = "rounded", -- "single" | "double" | "solid" | "none" | ...
			backdrop = true, -- turn off the dimmed backdrop behind the float
			footer = " q to close ",
			footer_pos = "right",
			-- remap float highlight groups for this window only
			wo = {
				winhighlight = "NormalFloat:Normal,FloatBorder:Comment,FloatTitle:Title",
				relativenumber = false,
				signcolumn = "no",
				cursorline = false,
				wrap = false,
				number = false,
				colorcolumn = "",
			},
		},
	}
	-- Accept either a single string or a list of strings
	if type(lines) == "string" then
		lines = vim.split(lines, "\n")
	end

	opts = vim.tbl_deep_extend("force", default_opts, opts or {})
	-- Open the scratch buffer (returns a snacks.win object)
	local win = require("snacks").scratch.open(opts)

	if win and win.buf and vim.api.nvim_buf_is_valid(win.buf) then
		vim.bo[win.buf].modifiable = true
		vim.api.nvim_buf_set_lines(win.buf, 0, -1, false, {})
		-- Check if the buffer is currently empty to avoid a leading blank line
		local line_count = vim.api.nvim_buf_line_count(win.buf)
		local first_line = vim.api.nvim_buf_get_lines(win.buf, 0, 1, false)[1]
		local start_idx = (line_count == 1 and first_line == "") and 0 or -1

		vim.api.nvim_buf_set_lines(win.buf, start_idx, -1, false, lines)

		vim.bo[win.buf].modifiable = false
	end
end

cmd("LspInfo", function()
	local buf = vim.api.nvim_get_current_buf()
	local filetype = vim.bo[buf].filetype
	local clients = vim.lsp.get_clients({ bufnr = buf })
	local langs = require("core.langs.00_langs")
	local formatters = require("core.langs.20_formatters").list_formatters(0)
	local linters = require("core.langs.30_linters").list_linters(0)
	local f_names = {}
	local l_names = {}
	local out = {}

	local function add_text(text)
		if type(text) == "table" then
			for _, t in ipairs(text) do
				table.insert(out, t)
			end
		else
			table.insert(out, text)
		end
	end
	local is_formatters_empty = vim.tbl_isempty(formatters)
	local is_linters_empty = vim.tbl_isempty(linters)

	if is_formatters_empty then
		table.insert(f_names, "  ↳ None attached.")
	else
		for id, f in ipairs(formatters) do
			local label = f.name .. string.format(" [ID: %d]", id)
			table.insert(
				f_names,
				label .. (f.available and "" or " (unavailable)")
			)
		end
	end
	if is_linters_empty then
		table.insert(l_names, "  ↳ None attached.")
	else
		for id, l in ipairs(linters) do
			local label = l.name .. string.format(" [ID: %d]", id)
			table.insert(
				l_names,
				label .. (l.available and "" or " (unavailable)")
			)
		end
	end

	local active_formatters = table.concat(f_names, ", ")
	local active_linters = table.concat(l_names, ", ")

	-- 3. Draw a clean, scannable UI right in the command line
	add_text("========================================")
	add_text(string.format(" LSP & Tooling Status [Filetype: %s]", filetype))
	add_text("========================================")

	-- Render Active Language Servers
	add_text("Active LSP Clients:")
	if #clients == 0 then
		add_text("  ↳ None attached.")
	else
		for _, client in ipairs(clients) do
			add_text(
				"  "
					.. icons.status.success
					.. " "
					.. client.name
					.. " (ID: "
					.. client.id
					.. ")"
			)
			if client.config.root_dir then
				add_text("    Root: " .. client.config.root_dir)
			end

			local caps = {
				-- Show key capabilities
				hover = "hoverProvider",
				definition = "definitionProvider",
				references = "referencesProvider",
				formatting = "documentFormattingProvider",
				symbols = "documentSymbolProvider",
				inlineCompletion = "inlineCompletionProvider",
			}

			add_text("    " .. icons.misc.gear .. " Capabilities:")

			for name, cap in pairs(caps) do
				local has_cap = langs.supports_capability(client, cap, buf)
				add_text(
					"      "
						.. name
						.. ": "
						.. (has_cap and icons.git.staged or icons.git.unstaged)
				)
			end
		end
	end
	add_text("========================================")
	-- Render Native Standalone Linters & Formatters
	add_text("Standalone Formatters:")
	if is_formatters_empty then
		add_text("  ↳ None attached.")
	else
		add_text(string.format("  • %s", active_formatters))
	end
	add_text("========================================")

	add_text("Standalone Linters:")
	if is_linters_empty then
		add_text("  ↳ None attached.")
	else
		add_text(string.format("  • %s", active_linters))
	end
	add_text("========================================")

	send_to_scratch(out, {
		name = "lsp_info", -- Keeps this scratch buffer separate from your normal scratchpads
		-- Not markdown: the 4-space indents parse as code blocks and the
		-- "====" rules as setext headings, which md-render paints with a bg
		ft = "lspinfo",
		win = {
			title = " LSP Info ",
			title_pos = "center", -- Optional: "left" | "center" | "right"
		},
	})
end, {})

-- Buffer Management Commands
cmd("BufferCloseOthers", function()
	local closed_count = funcs.close_others()
	vim.notify(
		icons.status.folder .. " " .. closed_count .. " buffers closed",
		vim.log.levels.INFO
	)
end, {
	desc = "Close all buffers except current",
})

cmd("BufferCloseAll", function()
	local success = funcs.close_all()
	if success then
		vim.notify(
			icons.status.folder .. " All buffers closed",
			vim.log.levels.INFO
		)
	end
end, {
	desc = "Close all buffers (force)",
})

cmd("BufferInfo", function()
	funcs.print_buffer_info()
end, {
	desc = "Show current buffer information",
})

cmd("BufferStats", function()
	local stats = funcs.get_stats()
	print(icons.status.stats .. " Buffer Statistics:")
	print("  Total: " .. stats.total)
	print("  Listed: " .. stats.listed)
	print("  Modified: " .. stats.modified)
	print("  Files: " .. stats.files)
	print("  Scratch: " .. stats.scratch)
end, {
	desc = "Show buffer statistics",
})

-- Development Commands
cmd("EditConfig", function()
	vim.api.nvim_command("edit " .. vim.fn.stdpath("config") .. "/init.lua")
end, {
	desc = "Open init.lua",
})

cmd("ReloadConfig", function()
	-- Clear module cache
	for name, _ in pairs(package.loaded) do
		if name:match("^core") or name:match("^plugins") then
			package.loaded[name] = nil
		end
	end

	-- Reload configuration
	vim.api.nvim_command("source " .. vim.fn.stdpath("config") .. "/init.lua")
	vim.notify(
		icons.status.sync .. " Configuration reloaded",
		vim.log.levels.INFO
	)
end, {
	desc = "Reload Neovim configuration",
})

-- Git Integration Commands
cmd("GitInfo", function()
	funcs.print_git_info()
end, {
	desc = "Show git repository information",
})

cmd("GitStatus", function()
	if funcs.is_available() then
		vim.api.nvim_command("FzfLua git_status")
	else
		vim.notify("Git is not available", vim.log.levels.ERROR)
	end
end, {
	desc = "Show git status with fzf",
})

cmd("GitLog", function()
	if funcs.is_available() then
		vim.api.nvim_command("FzfLua git_commits")
	else
		vim.notify("Git is not available", vim.log.levels.ERROR)
	end
end, {
	desc = "Show git log with fzf",
})

-- Window Management Commands
cmd("WindowInfo", function()
	funcs.print_window_info()
end, {
	desc = "Show current window information",
})

cmd("WindowBalance", function()
	vim.cmd("wincmd =")
end, {
	desc = "Balance all windows",
})

cmd("WindowZoom", function()
	funcs.toggle_zoom()
end, {
	desc = "Toggle window zoom (maximize/restore)",
})

-- File Utilities Commands
cmd("FileInfo", function()
	local current_file = vim.fn.expand("%:p")
	if current_file ~= "" then
		funcs.print_file_info(current_file)
	else
		vim.notify("No file loaded in current buffer", vim.log.levels.WARN)
	end
end, {
	desc = "Show current file information",
})

-- Terminal Management Commands
cmd("TermH", function()
	funcs.toggle_horizontal_terminal()
end, {
	desc = "Toggle horizontal terminal",
})

cmd("TermV", function()
	funcs.toggle_vertical_terminal()
end, {
	desc = "Toggle vertical terminal",
})

cmd("TermF", function()
	funcs.toggle_floating_terminal()
end, {
	desc = "Toggle floating terminal",
})

cmd("TermClose", function()
	funcs.close_all_terminals()
end, {
	desc = "Close all terminals",
})

cmd("TermInfo", function()
	funcs.print_terminal_info()
end, {
	desc = "Show terminal information and keybindings",
})
