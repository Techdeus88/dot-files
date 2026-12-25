-- ============================================================================
-- LSP CONFIGURATION
-- ============================================================================
local Langs = require("core.langs.00_langs")
-- List+preview floating picker for multi-result LSP locations (replaces the default quickfix list).
-- Code actions are routed there too: in 0.11+ vim.lsp.buf.code_action funnels
-- results to vim.ui.select with kind == 'codeaction', and picker.select answers.
local picker = require("configs.picker")

local Lsp = {}
local highlight_augroup = vim.api.nvim_create_augroup("techdeus-lsp-highlight", {})
local inlay_augroup = vim.api.nvim_create_augroup("techdeus-lsp-inlay", {})

-- ============================================================================
-- LSP SESSION TOGGLES
-- ============================================================================

-- Exposed as `Config.lsp` (used by the tooling picker in 'core/ui/tooling.lua')
-- Global state is `vim.lsp.is_enabled()`; per-buffer overrides live in `vim.b.disabled_lsps`

-- Clients started by a plugin (e.g. copilot.vim's 'GitHub Copilot') never go through
-- `vim.lsp.enable()`, so a running client counts as enabled too
local lsp_toggles = Langs.session_toggles("disabled_lsps", function(name)
	return vim.lsp.is_enabled(name) or #vim.lsp.get_clients({ name = name }) > 0
end)
Lsp.is_enabled = lsp_toggles.is_enabled
Lsp.buf_overrides = lsp_toggles.buf_overrides

--- @param name string
--- @return vim.lsp.Config|nil
local function get_lsp_config(name)
	local ok, config = pcall(function()
		return vim.lsp.config[name]
	end)
	return ok and config or nil
end

local function warn_no_config(name)
	vim.notify(("[lsp] No config found for '%s'"):format(name), vim.log.levels.WARN)
end

--- Start (or reuse) a client for `name` in one buffer, even if the config is disabled globally.
--- @param name string
--- @param bufnr integer
local function start_lsp_in_buf(name, bufnr)
	local config = get_lsp_config(name)
	if not config then
		return warn_no_config(name)
	end
	config = vim.deepcopy(config)
	local function start()
		vim.lsp.start(config, { bufnr = bufnr, silent = true })
	end
	if type(config.root_dir) == "function" then
		config.root_dir(bufnr, function(root_dir)
			config.root_dir = root_dir
			vim.schedule(start)
		end)
		return
	end
	if not config.root_dir and config.root_markers then
		config.root_dir = vim.fs.root(bufnr, config.root_markers)
	end
	start()
end

--- Enable/disable an LSP for the session, globally or for one buffer.
--- @param name string
--- @param enabled boolean
--- @param bufnr? integer Buffer to override; nil applies globally
function Lsp.set_enabled(name, enabled, bufnr)
	lsp_toggles.set_enabled(name, enabled, bufnr)

	if bufnr then
		local clients = vim.lsp.get_clients({ name = name, bufnr = bufnr })
		if not enabled then
			for _, client in ipairs(clients) do
				vim.lsp.buf_detach_client(bufnr, client.id)
			end
		elseif #clients == 0 then
			local running = vim.lsp.get_clients({ name = name })[1]
			if running and not get_lsp_config(name) then
				-- Started by a plugin (Copilot): no config to start from, attach the running one
				vim.lsp.buf_attach_client(bufnr, running.id)
			else
				start_lsp_in_buf(name, bufnr)
			end
		end
		return
	end

	if name == "GitHub Copilot" then
		-- Owned by copilot.vim, which would restart a stopped client: use its own switch
		vim.cmd("Copilot " .. (enabled and "enable" or "disable"))
		return
	end

	if vim.lsp.is_enabled(name) then
		vim.lsp.enable(name, enabled)
	elseif not enabled then
		-- Not managed by `vim.lsp.enable` (started by a plugin): just stop it
		for _, client in ipairs(vim.lsp.get_clients({ name = name })) do
			client:stop()
		end
	elseif (get_lsp_config(name) or {}).cmd then
		vim.lsp.enable(name, true)
	else
		warn_no_config(name)
	end
end

-- ============================================================================
-- PICKER-BACKED ACTIONS
-- ============================================================================

local function jump_to(item)
	local name = item.filename and item.filename ~= "" and item.filename or vim.api.nvim_buf_get_name(item.bufnr)
	vim.cmd.edit(vim.fn.fnameescape(name))
	vim.api.nvim_win_set_cursor(0, { item.lnum, math.max((item.col or 1) - 1, 0) })
	vim.cmd("normal! zz")
end

-- One place to go is a jump, not a choice. A picker with a single row costs a
-- keystroke on every gd and flashes a float for nothing.
local function on_list(list)
	if #list.items == 1 then
		return jump_to(list.items[1])
	end
	picker.locations(list.items, list.title)
end

-- A pull-based workspace diagnostic exists only on some servers. tsserver
-- publishes per file instead, and its silence on workspace/diagnostic is
-- indistinguishable from a clean project, so the list is built from what the
-- buffers have reported.
local function workspace_diagnostics()
	if #vim.lsp.get_clients({ bufnr = 0, method = "workspace/diagnostic" }) > 0 then
		return vim.lsp.buf.workspace_diagnostics()
	end
	local reported = vim.diagnostic.get(nil)
	if #reported == 0 then
		vim.notify("none reported", vim.log.levels.INFO, { title = "diagnostics" })
		return
	end
	vim.diagnostic.setqflist({ items = reported })
	picker.diagnostics(reported, "Workspace Diagnostics")
end

-- An empty query lists what the server has already indexed, which is the
-- whole project after the first file opens, and the picker filters it locally.
local function workspace_symbols()
	vim.ui.input({ prompt = "Workspace symbol: " }, function(query)
		if query ~= nil then
			vim.lsp.buf.workspace_symbol(query, { on_list = on_list })
		end
	end)
end

local function merge_results(results)
	local merged = {}
	for _, res in pairs(results) do
		vim.list_extend(merged, res.result or {})
	end
	return merged
end

-- `vim.lsp.buf.incoming_calls` takes no `on_list` and opens the plain quickfix
-- window, so both requests are made here and the rows go to the picker.
local function call_hierarchy(method, title)
	local bufnr = vim.api.nvim_get_current_buf()
	local prepare = "textDocument/prepareCallHierarchy"
	if not next(vim.lsp.get_clients({ bufnr = bufnr, method = prepare })) then
		vim.notify(method .. " is not supported", vim.log.levels.WARN)
		return
	end
	local function show(calls)
		local items = {}
		for _, call in ipairs(calls) do
			local node = call.from or call.to
			local range = (call.fromRanges or {})[1] or node.selectionRange
			items[#items + 1] = {
				filename = vim.uri.to_fname(node.uri),
				lnum = range.start.line + 1,
				col = range.start.character + 1,
				text = node.name,
			}
		end
		if #items == 0 then
			vim.notify("no calls", vim.log.levels.INFO)
			return
		end
		picker.locations(items, title)
	end
	local function fetch(item)
		vim.lsp.buf_request_all(bufnr, method, { item = item }, function(calls)
			show(merge_results(calls))
		end)
	end
	local win = vim.api.nvim_get_current_win()
	vim.lsp.buf_request_all(bufnr, prepare, function(client)
		return vim.lsp.util.make_position_params(win, client.offset_encoding)
	end, function(results)
		local resolved = merge_results(results)
		if #resolved == 0 then
			vim.notify("no symbol under the cursor", vim.log.levels.WARN)
		elseif #resolved == 1 then
			fetch(resolved[1])
		else
			vim.ui.select(resolved, {
				prompt = "Call hierarchy item:",
				format_item = function(item)
					return item.name
				end,
			}, fetch)
		end
	end)
end

-- nvim sends only the diagnostics under the cursor, so off the error tsserver
-- offers no fix for it. Aim at the nearest diagnostic on the line, as VSCode does.
-- tsserver answers every refactor it knows, most disabled with a reason, and
-- VSCode keeps those out of the quick fix menu too.
-- A selection is its own range, for extracting the selected code.
local function code_action()
	local row, col = unpack(vim.api.nvim_win_get_cursor(0))
	local target
	local selecting = vim.api.nvim_get_mode().mode:find("^[vV]") ~= nil
	for _, d in ipairs(selecting and {} or vim.diagnostic.get(0, { lnum = row - 1 })) do
		local stop = d.end_lnum > d.lnum and math.huge or d.end_col
		if d.col <= col and col < stop then
			target = nil
			break
		end
		if not target or math.abs(d.col - col) < math.abs(target - col) then
			target = d.col
		end
	end
	vim.lsp.buf.code_action({
		range = target and { start = { row, target }, ["end"] = { row, target } } or nil,
		filter = function(action)
			return not action.disabled
		end,
	})
end

local function fix_all()
	if vim.fn.exists(":LspOxlintFixAll") > 0 then
		vim.cmd("LspOxlintFixAll")
	elseif vim.fn.exists(":LspEslintFixAll") > 0 then
		vim.cmd("LspEslintFixAll")
	else
		vim.lsp.buf.code_action({
			apply = true,
			context = { only = { "source.fixAll" }, diagnostics = {} },
		})
	end
end

local function format(bufnr)
	require("core.langs.20_formatters").format(bufnr)
end

--- Apply a code action's edit and command, then call `done`. `exec_cmd` only reports
--- back for commands the server runs, so the other cases continue right away.
--- @param client vim.lsp.Client
--- @param bufnr integer
--- @param action lsp.CodeAction
--- @param done fun()
local function apply_action(client, bufnr, action, done)
	if action.edit then
		vim.lsp.util.apply_workspace_edit(action.edit, client.offset_encoding)
	end
	local command = action.command
	if not command then
		return done()
	end
	local name = command.command
	local is_local = client.commands[name] or vim.lsp.commands[name]
	local provider = client.server_capabilities.executeCommandProvider or {}
	if is_local or not vim.list_contains(provider.commands or {}, name) then
		client:exec_cmd(command, { bufnr = bufnr })
		return done()
	end
	client:exec_cmd(command, { bufnr = bufnr }, function()
		done()
	end)
end

--- Organize imports with one client, then call `done` (also when it has nothing to do).
--- @param client vim.lsp.Client
--- @param bufnr integer
--- @param done fun()
local function organize_imports(client, bufnr, done)
	local kind = "source.organizeImports"
	local last = vim.api.nvim_buf_line_count(bufnr)
	local params = vim.lsp.util.make_given_range_params({ 1, 0 }, { last, 0 }, bufnr, client.offset_encoding)
	params.context = { only = { kind }, diagnostics = {}, triggerKind = 1 }

	-- An edit computed for older text would land in the wrong place
	local tick = vim.api.nvim_buf_get_changedtick(bufnr)
	local function is_stale()
		return not vim.api.nvim_buf_is_valid(bufnr) or vim.api.nvim_buf_get_changedtick(bufnr) ~= tick
	end

	local sent = client:request("textDocument/codeAction", params, function(_, actions)
		local action = vim.iter(actions or {}):find(function(a)
			return not a.disabled and type(a.kind) == "string" and vim.startswith(a.kind, kind)
		end)
		if not action or is_stale() then
			return done()
		end
		if (action.edit and action.command) or not client:supports_method("codeAction/resolve", bufnr) then
			return apply_action(client, bufnr, action, done)
		end
		local resolving = client:request("codeAction/resolve", action, function(err, resolved)
			if is_stale() then
				return done()
			end
			apply_action(client, bufnr, not err and resolved or action, done)
		end, bufnr)
		if not resolving then
			done()
		end
	end, bufnr)
	if not sent then
		done()
	end
end

--- Organize imports with each client in turn, then format once every edit has landed.
--- @param bufnr integer
local function organize_and_format(bufnr)
	local clients = vim.lsp.get_clients({
		bufnr = bufnr,
		method = "textDocument/codeAction",
	})
	local function step(i)
		if not vim.api.nvim_buf_is_valid(bufnr) then
			return
		end
		if not clients[i] then
			return format(bufnr)
		end
		organize_imports(clients[i], bufnr, function()
			step(i + 1)
		end)
	end
	step(1)
end

-- ============================================================================
-- KEYMAPS
-- ============================================================================

-- Global: every multi-result list goes through `on_list`
local nav_keymaps = {
	{
		keys = { "gd" },
		desc = "Goto Definition",
		func = function()
			vim.lsp.buf.definition({ on_list = on_list })
		end,
	},
	{
		keys = { "gD" },
		desc = "Goto Declaration",
		func = function()
			vim.lsp.buf.declaration({ on_list = on_list })
		end,
	},
	{
		keys = { "gR", "grr" },
		desc = "References",
		func = function()
			vim.lsp.buf.references(nil, { on_list = on_list })
		end,
	},
	{
		keys = { "gI", "gri" },
		desc = "Goto Implementation",
		func = function()
			vim.lsp.buf.implementation({ on_list = on_list })
		end,
	},
	{
		keys = { "gy", "grt" },
		desc = "Goto Type Definition",
		func = function()
			vim.lsp.buf.type_definition({ on_list = on_list })
		end,
	},
	{
		keys = { "<leader>ss", "gO" },
		desc = "Document Symbols",
		func = function()
			vim.lsp.buf.document_symbol({ on_list = on_list })
		end,
	},
	{
		keys = { "<leader>sS" },
		desc = "Workspace Symbols",
		func = workspace_symbols,
	},
	{
		keys = { "<leader>cI" },
		desc = "Incoming Calls",
		func = function()
			call_hierarchy("callHierarchy/incomingCalls", "Incoming Calls")
		end,
	},
	{
		keys = { "<leader>cO" },
		desc = "Outgoing Calls",
		func = function()
			call_hierarchy("callHierarchy/outgoingCalls", "Outgoing Calls")
		end,
	},
}
for _, km in ipairs(nav_keymaps) do
	for _, lhs in ipairs(km.keys) do
		vim.keymap.set("n", lhs, km.func, { desc = km.desc })
	end
end

-- Buffer-local, set on LspAttach. `has` = server capability required to bind.
local attach_keymaps = {
	{
		keys = { "<leader>ca", "gra" },
		func = code_action,
		desc = "Code Actions",
		mode = { "n", "x" },
	},
	{ keys = { "<leader>cl" }, func = fix_all, desc = "LSP Fix All" },
	{
		keys = { "<leader>cr" },
		func = vim.lsp.buf.rename,
		desc = "Code Rename",
	},
	{
		keys = { "<leader>lk", "K" },
		func = vim.lsp.buf.hover,
		desc = "Hover Documentation",
		has = "hoverProvider",
	},
	{
		keys = { "grx" },
		func = vim.lsp.codelens.run,
		desc = "Run Codelens",
		has = "codeLensProvider",
	},
	{
		keys = { "<leader>cw" },
		func = workspace_diagnostics,
		desc = "Workspace Diagnostics",
	},
	{
		keys = { "<leader>cR" },
		func = "<Cmd>lsp restart<CR>",
		desc = "Restart LSP",
	},
	{
		keys = { "<leader>li" },
		func = "<Cmd>LspInfo<CR>",
		desc = "LSP Info",
	},
}

-- ============================================================================
-- LSP ATTACH / DETACH
-- ============================================================================

function Lsp.setup_lsp()
	local group = vim.api.nvim_create_augroup("UserConfigLSP", { clear = true })

	-- LSP keymaps (set when LSP attaches). Built-ins cover the rest: `K` hover,
	-- `grn` rename, `gra` code action, `grr` references, `gri` implementation,
	-- `grt` type definition, `gO` document symbols, `<C-s>` (Insert) signature help.
	vim.api.nvim_create_autocmd("LspAttach", {
		group = group,
		callback = function(ev)
			local buf = ev.buf
			local client = vim.lsp.get_client_by_id(ev.data.client_id)
			if not client then
				return
			end

			-- Keep buffer-disabled LSPs detached when `FileType` re-triggers auto-activation
			if Lsp.buf_overrides(buf)[client.name] == false then
				vim.schedule(function()
					if client.attached_buffers[buf] then
						vim.lsp.buf_detach_client(buf, client.id)
					end
				end)
				return
			end

			local function map(keys, func, desc, mode, expr)
				vim.keymap.set(mode or "n", keys, func, { expr = expr, buffer = buf, desc = "LSP: " .. desc })
			end
			local function supports(method)
				return client:supports_method(method, buf)
			end

			-- Rebinding is idempotent, so several clients on one buffer are fine
			for _, km in ipairs(attach_keymaps) do
				if not km.has or client.server_capabilities[km.has] then
					for _, lhs in ipairs(km.keys) do
						map(lhs, km.func, km.desc, km.mode)
					end
				end
			end

			-- Inline completion (Copilot ghost text) from any LSP server that offers it
			-- if client:supports_method(vim.lsp.protocol.Methods.textDocument_inlineCompletion, ev.buf) then
			--     vim.lsp.inline_completion.enable(true, { bufnr = ev.buf })
			-- end
			-- Inline completion (0.12), e.g. Copilot LSP
			if supports("textDocument/inlineCompletion") then
				vim.lsp.inline_completion.enable(true, { bufnr = buf })
				map("<Tab>", function()
					if not vim.lsp.inline_completion.get() then
						return "<Tab>"
					end
				end, "Inline completion", "i", true)
				map("<C-F>", vim.lsp.inline_completion.get, "Accept inline completion", "i")
				map("<C-G>", vim.lsp.inline_completion.select, "Switch inline completion", "i")
			end

			-- Hints are in the way of the text being written, so they go for
			-- the length of an insert session. InsertLeave asks the buffer
			-- (`vim.b.inlay_hints_off`) instead of turning them back on outright.
			if supports("textDocument/inlayHint") then
				vim.lsp.inlay_hint.enable(not vim.b[buf].inlay_hints_off, { bufnr = buf })
				vim.api.nvim_clear_autocmds({
					group = inlay_augroup,
					buffer = buf,
				})
				vim.api.nvim_create_autocmd({ "InsertEnter", "InsertLeave" }, {
					group = inlay_augroup,
					buffer = buf,
					callback = function(a)
						vim.lsp.inlay_hint.enable(
							a.event == "InsertLeave" and not vim.b[buf].inlay_hints_off,
							{ bufnr = buf }
						)
					end,
				})
			end

			if supports("textDocument/codeLens") then
				vim.lsp.codelens.enable(true, { bufnr = buf })
			end

			if supports("textDocument/linkedEditingRange") then
				vim.lsp.linked_editing_range.enable(true, { client_id = client.id })
			end

			if supports("textDocument/onTypeFormatting") then
				vim.lsp.on_type_formatting.enable(true, { client_id = client.id })
			end

			if supports("textDocument/documentColor") then
				vim.lsp.document_color.enable(true, { bufnr = buf }, { style = "virtual" })
			end

			if supports("textDocument/formatting") then
				map("<leader>lf", function()
					format(buf)
				end, "Format document")
				-- In Visual mode `vim.lsp.buf.format()` formats the selection
				map("<leader>lF", vim.lsp.buf.format, "Format selection", "x")
			end

			if supports("textDocument/codeAction") then
				map("ga", function()
					organize_and_format(buf)
				end, "Organize imports + format")
			end

			if supports("textDocument/documentHighlight") then
				-- One set per buffer, however many clients attach
				vim.api.nvim_clear_autocmds({
					group = highlight_augroup,
					buffer = buf,
				})
				vim.api.nvim_create_autocmd({ "CursorHold", "CursorHoldI" }, {
					group = highlight_augroup,
					buffer = buf,
					callback = vim.lsp.buf.document_highlight,
				})
				vim.api.nvim_create_autocmd({ "CursorMoved", "CursorMovedI" }, {
					group = highlight_augroup,
					buffer = buf,
					callback = vim.lsp.buf.clear_references,
				})
			end

			-- map("gd", vim.lsp.buf.definition, "Goto definition")
			-- map("gD", vim.lsp.buf.declaration, "Goto declaration")
			-- map("gld", vim.diagnostic.open_float, "Show line diagnostics")
			-- map(
			-- 	"ghr",
			-- 	vim.lsp.buf.document_highlight,
			-- 	"Highlight references"
			-- )
			-- map("ghc", vim.lsp.buf.clear_references, "Clear highlights")
			--
			-- map(
			-- 	"<leader>ld",
			-- 	"<Cmd>vsplit | lua vim.lsp.buf.definition()<CR>",
			-- 	"Definition in vsplit"
			-- )
			-- map(
			-- 	"<leader>lt",
			-- 	'<Cmd>Pick lsp scope="type_definition"<CR>',
			-- 	"Type definition"
			-- )
			-- map(
			-- 	"<leader>li",
			-- 	'<Cmd>Pick lsp scope="implementation"<CR>',
			-- 	"Implementation"
			-- )
			-- map(
			-- 	"<leader>lr",
			-- 	'<Cmd>Pick lsp scope="references"<CR>',
			-- 	"References"
			-- )
			-- map(
			-- 	"<leader>ls",
			-- 	'<Cmd>Pick lsp scope="document_symbol"<CR>',
			-- 	"Document symbols"
			-- )
			-- map(
			-- 	"<leader>lS",
			-- 	'<Cmd>Pick lsp scope="workspace_symbol_live"<CR>',
			-- 	"Workspace symbols"
			-- )
			-- map("<leader>ln", vim.lsp.buf.rename, "Rename")
			-- map(
			-- 	"<leader>la",
			-- 	vim.lsp.buf.code_action,
			-- 	"Code action",
			-- 	{ "n", "x" }
			-- )
			-- map("<leader>lc", vim.lsp.buf.incoming_calls, "Incoming calls")
			-- map("<leader>lC", vim.lsp.buf.outgoing_calls, "Outgoing calls")
			-- map("<leader>lL", function()
			-- 	require("core.langs.30_linters").lint(buf)
			-- end, "Lint buffer")
			-- map(
			-- 	"<leader>lwa",
			-- 	vim.lsp.buf.add_workspace_folder,
			-- 	"Add workspace folder"
			-- )
			-- map(
			-- 	"<leader>lwr",
			-- 	vim.lsp.buf.remove_workspace_folder,
			-- 	"Remove workspace folder"
			-- )
			-- map("<leader>lwl", function()
			-- 	print(vim.inspect(vim.lsp.buf.list_workspace_folders()))
			-- end, "List workspace folders")
			-- map("<leader>ll", vim.lsp.codelens.run, "Run codelens")
		end,
	})

	-- Clear highlight autocmds once no remaining client can highlight
	vim.api.nvim_create_autocmd("LspDetach", {
		group = group,
		callback = function(ev)
			for _, client in
				ipairs(vim.lsp.get_clients({
					bufnr = ev.buf,
					method = "textDocument/documentHighlight",
				}))
			do
				if client.id ~= ev.data.client_id then
					return
				end
			end
			vim.lsp.util.buf_clear_references(ev.buf)
			vim.api.nvim_clear_autocmds({
				group = highlight_augroup,
				buffer = ev.buf,
			})
		end,
	})
end

-- ============================================================================
-- SERVERS
-- ============================================================================

Lsp.servers = {
	"bashls",
	"cssls",
	"denols",
	"gopls",
	"harper_ls",
	"helm_ls",
	"html",
	"jdtls",
	"jsonls",
	"lua_ls",
	"ruby_lsp",
	"sourcekit",
	"tailwindcss",
	"taplo",
	"texlab",
	"vtsls",
	"yamlls",
	"zls",
	"zuban",
	-- "basedpyright",
	-- 'clangd',
	-- 'copilot',
	-- "mpls",
}
vim.lsp.enable(Lsp.servers)
-- Semantic tokens off on purpose: tree-sitter highlighting only
vim.lsp.semantic_tokens.enable(false)

return Lsp
