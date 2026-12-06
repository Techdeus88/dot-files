local funcs = require("configs.funcs")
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

cmd("LspInfo", function()
	local buf = vim.api.nvim_get_current_buf()
	local filetype = vim.bo[buf].filetype
	local clients = vim.lsp.get_clients({ bufnr = buf })
	local formatters = require("langs.20_formatters").list_formatters(0)
	local linters = require("langs.30_linters").list_linters(0)
	local f_names = {}
	local l_names = {}

	for id, f in ipairs(formatters) do
		local label = f.name .. string.format(" [ID: %d]", id)
		table.insert(f_names, label .. (f.available and "" or " (unavailable)"))
	end

	for id, l in ipairs(linters) do
		local label = l.name .. string.format(" [ID: %d]", id)
		table.insert(l_names, label .. (l.available and "" or " (unavailable)"))
	end

	local active_formatters = table.concat(f_names, ", ")
	local active_linters = table.concat(l_names, ", ")

	-- 3. Draw a clean, scannable UI right in the command line
	print("========================================")
	print(string.format(" LSP & Tooling Status [Filetype: %s]", filetype))
	print("========================================")

	-- Render Active Language Servers
	print("\n   Active LSP Clients:")
	if #clients == 0 then
		print("  ↳ None attached.")
	else
		for _, client in ipairs(clients) do
			print(string.format("  • %s [ID: %d]", client.name, client.id))
		end
	end

	-- Render Native Standalone Linters & Formatters
	print("\n   Standalone Formatters:")
	print(string.format("  • %s", active_formatters))

	print("\n   Standalone Linters:")
	print(string.format("  • %s", active_linters))
	print("========================================")
end, {})
