-- ============================================================================
-- LSP CONFIGURATION
-- ============================================================================
local Langs = require("core.langs.00_langs")
local Lsp = {}
local lsp_augroup = vim.api.nvim_create_augroup("UserConfigLSP", {})

-- ============================================================================
-- LSP SESSION TOGGLES
-- ============================================================================

-- Exposed as `Config.lsp` (used by the tooling picker in 'plugin/ui/tooling.lua')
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

--- Start (or reuse) a client for `name` in one buffer, even if the config is disabled globally.
--- @param name string
--- @param bufnr integer
local function start_lsp_in_buf(name, bufnr)
	local config = get_lsp_config(name)
	if not config then
		vim.notify(
			string.format("[lsp] No config found for '%s'", name),
			vim.log.levels.WARN
		)
		return
	end
	config = vim.deepcopy(config)
	local start = function()
		vim.lsp.start(config, { bufnr = bufnr, silent = true })
	end
	if type(config.root_dir) == "function" then
		config.root_dir(bufnr, function(root_dir)
			config.root_dir = root_dir
			vim.schedule(start)
		end)
	else
		if not config.root_dir and config.root_markers then
			config.root_dir = vim.fs.root(bufnr, config.root_markers)
		end

		start()
	end
end

---@param client vim.lsp.Client
---@param method vim.lsp.protocol.Method.ClientToServer
---@param bufnr? integer some lsp support methods only in specific files
---@return boolean
local function client_supports_method(client, method, bufnr)
	return client:supports_method(method, bufnr)
end

--- Enable/disable an LSP for the session, globally or for one buffer.
--- @param name string
--- @param enabled boolean
--- @param bufnr? integer Buffer to override; nil applies globally
function Lsp.set_enabled(name, enabled, bufnr)
	lsp_toggles.set_enabled(name, enabled, bufnr)

	if bufnr then
		local clients = vim.lsp.get_clients({ name = name, bufnr = bufnr })
		if enabled then
			local running = vim.lsp.get_clients({ name = name })[1]
			if #clients > 0 then
				return
			elseif running and not get_lsp_config(name) then
				-- Started by a plugin (Copilot): no config to start from, attach the running one
				vim.lsp.buf_attach_client(bufnr, running.id)
			else
				start_lsp_in_buf(name, bufnr)
			end
		else
			for _, client in ipairs(clients) do
				vim.lsp.buf_detach_client(bufnr, client.id)
			end
		end
		return
	end

	if name == "GitHub Copilot" then
		-- Owned by copilot.vim, which would restart a stopped client: use its own switch
		vim.cmd("Copilot " .. (enabled and "enable" or "disable"))
		return
	end

	local config = get_lsp_config(name)
	if vim.lsp.is_enabled(name) then
		vim.lsp.enable(name, enabled)
	elseif not enabled then
		-- Not managed by `vim.lsp.enable` (started by a plugin): just stop it
		for _, client in ipairs(vim.lsp.get_clients({ name = name })) do
			client:stop()
		end
	elseif config and config.cmd then
		vim.lsp.enable(name, true)
	else
		vim.notify(
			string.format("[lsp] No config found for '%s'", name),
			vim.log.levels.WARN
		)
	end
end

-- LSP settings
function Lsp.setup_lsp()
	-- LSP keymaps (set when LSP attaches). Built-ins cover the rest: `K` hover,
	-- `grn` rename, `gra` code action, `grr` references, `gri` implementation,
	-- `grt` type definition, `gO` document symbols, `<C-s>` (Insert) signature help.
	vim.api.nvim_create_autocmd("LspAttach", {
		group = lsp_augroup,
		callback = function(ev)
			-- Semantic tokens off on purpose: tree-sitter highlighting only
			local client = vim.lsp.get_client_by_id(ev.data.client_id)
			if not client then
				return
			end
			local buf = ev.buf

			-- Create helper to attach keymaps for lsp-specifics
			local map = function(keys, func, desc, mode, expr)
				expr = expr or false
				vim.keymap.set(
					mode or "n",
					keys,
					func,
					{ expr = expr, buffer = buf, desc = "LSP: " .. desc }
				)
			end

			local _, Formatting = pcall(require, "core.langs.20_formatters")
			local _, Linting = pcall(require, "core.langs.30_linters")

			-- To remove the LSP layered highlights from being on top of treesitter highlights.
			client.server_capabilities.semanticTokensProvider = nil
			-- Inline completion (Copilot ghost text) from any LSP server that offers it
			-- if client:supports_method(vim.lsp.protocol.Methods.textDocument_inlineCompletion, ev.buf) then
			--     vim.lsp.inline_completion.enable(true, { bufnr = ev.buf })
			-- end
			-- Inline completion (0.12), e.g. Copilot LSP
			if
				client_supports_method(
					client,
					"textDocument/inlineCompletion",
					buf
				)
			then
				vim.lsp.inline_completion.enable(true, { bufnr = buf })
				map("<Tab>", function()
					if not vim.lsp.inline_completion.get() then
						return "<Tab>"
					end
				end, "Inline completion", "i", true)
				map(
					"<C-F>",
					vim.lsp.inline_completion.get,
					"LSP: accept inline completion",
					"i"
				)
				map(
					"<C-G>",
					vim.lsp.inline_completion.select,
					"LSP: switch inline completion",
					"i"
				)
			end
			-- Inlay hints
			if
				client_supports_method(client, "textDocument/inlayHint", buf)
			then
				vim.lsp.inlay_hint.enable(true, { bufnr = buf })
			end

			-- Format on save
			if
				client_supports_method(client, "textDocument/formatting", buf)
			then
				map("<leader>lf", function()
					Formatting.format(ev.buf)
				end, "Format document")
				-- In Visual mode `vim.lsp.buf.format()` formats the selection
				map("<leader>lF", function()
					vim.lsp.buf.format()
				end, "Format selection", "x")
			end

			if vim.bo[ev.buf].filetype ~= "rust" then
				map("K", vim.lsp.buf.hover, "Hover")
			end

			if
				client_supports_method(client, "textDocument/codeAction", buf)
			then
				map("ga", function()
					vim.lsp.buf.code_action({
						context = {
							only = { "source.organizeImports" },
							diagnostics = {},
						},
						apply = true,
						bufnr = ev.buf,
					})
					-- Format after the organize-imports edit has had time to apply
					vim.defer_fn(function()
						if vim.api.nvim_buf_is_valid(ev.buf) then
							require("langs.20_formatters").format(ev.buf)
						end
					end, 200)
				end, "Organize imports + format")
			end

			local highlight_augroup = vim.api.nvim_create_augroup(
				"techdeus-lsp-highlight",
				{ clear = false }
			)
			if
				client_supports_method(
					client,
					"textDocument/documentHighlight",
					buf
				)
			then
				-- One set per buffer, however many clients attach
				vim.api.nvim_clear_autocmds({
					group = highlight_augroup,
					buffer = ev.buf,
				})
				vim.api.nvim_create_autocmd({ "CursorHold", "CursorHoldI" }, {
					buffer = ev.buf,
					group = highlight_augroup,
					callback = vim.lsp.buf.document_highlight,
				})

				vim.api.nvim_create_autocmd({ "CursorMoved", "CursorMovedI" }, {
					buffer = ev.buf,
					group = highlight_augroup,
					callback = vim.lsp.buf.clear_references,
				})
			end

			-- Gitsigns: add specific keymaps for
			local gs_ok, gs = pcall(require, "gitsigns")
			if gs_ok then
				map("<leader>Gb", function()
					gs.blame_line({ full = false })
				end, "Blame line")
				map("<leader>Gd", gs.diffthis, "Diff against index")
				map("<leader>GD", function()
					gs.diffthis("~")
				end, "Diff against HEAD~")
				map("<leader>Gt", gs.toggle_signs, "Toggle signs")
				map("<leader>Gp", gs.preview_hunk, "Preview hunk")
				map(
					"<leader>Gs",
					":Gitsigns stage_hunk<CR>",
					"Stage/unstage hunk",
					{ "n", "x" }
				)
				map(
					"<leader>Gr",
					":Gitsigns reset_hunk<CR>",
					"Reset hunk",
					{ "n", "x" }
				)
				map("igh", gs.select_hunk, "Inside hunk", { "o", "x" })

				-- In diff mode the keys keep their built-in meaning
				local nav = function(key, direction)
					map(key, function()
						if vim.wo.diff then
							return vim.cmd.normal({ key, bang = true })
						end
						gs.nav_hunk(direction)
					end, direction .. " hunk")
				end

				nav("]h", "next")
				nav("[h", "prev")
				nav("]H", "last")
				nav("[H", "first")
			end
			map("<Leader>fo", function()
				vim.lsp.buf.format()
			end, "Format buffer with LSP")

			map("gd", vim.lsp.buf.definition, "Goto definition")
			map("gD", vim.lsp.buf.declaration, "Goto declaration")
			map("gld", vim.diagnostic.open_float, "Show line diagnostics")
			map("ghr", vim.lsp.buf.document_highlight, "Highlight references")
			map("ghc", vim.lsp.buf.clear_references, "Clear highlights")

			map(
				"<leader>ld",
				"<Cmd>vsplit | lua vim.lsp.buf.definition()<CR>",
				"Definition in vsplit"
			)
			map(
				"<leader>lt",
				'<Cmd>Pick lsp scope="type_definition"<CR>',
				"Type definition"
			)
			map(
				"<leader>li",
				'<Cmd>Pick lsp scope="implementation"<CR>',
				"Implementation"
			)
			map(
				"<leader>lr",
				'<Cmd>Pick lsp scope="references"<CR>',
				"References"
			)
			map(
				"<leader>ls",
				'<Cmd>Pick lsp scope="document_symbol"<CR>',
				"Document symbols"
			)
			map(
				"<leader>lS",
				'<Cmd>Pick lsp scope="workspace_symbol_live"<CR>',
				"Workspace symbols"
			)
			map("<leader>ln", vim.lsp.buf.rename, "Rename")
			map(
				"<leader>la",
				vim.lsp.buf.code_action,
				"Code action",
				{ "n", "x" }
			)
			map("<leader>lc", vim.lsp.buf.incoming_calls, "Incoming calls")
			map("<leader>lC", vim.lsp.buf.outgoing_calls, "Outgoing calls")
			map("<leader>lL", function()
				Linting.lint(ev.buf)
			end, "Lint buffer")
			map(
				"<leader>lwa",
				vim.lsp.buf.add_workspace_folder,
				"Add workspace folder"
			)
			map(
				"<leader>lwr",
				vim.lsp.buf.remove_workspace_folder,
				"Remove workspace folder"
			)
			map("<leader>lwl", function()
				print(vim.inspect(vim.lsp.buf.list_workspace_folders()))
			end, "List workspace folders")
			map("<leader>ll", vim.lsp.codelens.run, "Run codelens")
		end,
	})

	-- Keep buffer-disabled LSPs detached when `FileType` re-triggers auto-activation
	vim.api.nvim_create_autocmd("LspAttach", {
		group = lsp_augroup,
		callback = function(ev)
			local client = vim.lsp.get_client_by_id(ev.data.client_id)
			if
				not client
				or Lsp.buf_overrides(ev.buf)[client.name] ~= false
			then
				return
			end

			vim.schedule(function()
				if client.attached_buffers[ev.buf] then
					vim.lsp.buf_detach_client(ev.buf, client.id)
				end
			end)
		end,
	})

	vim.api.nvim_create_autocmd("LspDetach", {
		group = vim.api.nvim_create_augroup(
			"techdeus-lsp-detach",
			{ clear = true }
		),
		callback = function(event2)
			local others = vim.tbl_filter(
				function(client)
					return client.id ~= event2.data.client_id
				end,
				vim.lsp.get_clients({
					bufnr = event2.buf,
					method = "textDocument/documentHighlight",
				})
			)
			if #others > 0 then
				return
			end
			vim.lsp.util.buf_clear_references(event2.buf)
			vim.api.nvim_clear_autocmds({
				group = vim.api.nvim_create_augroup(
					"techdeus-lsp-highlight",
					{ clear = false }
				),
				buffer = event2.buf,
			})
		end,
	})
end

local diagnostic_opts = {
	-- Show signs on top of any other sign, with icons per severity
	signs = {
		priority = 9999,
		severity = { min = "HINT", max = "ERROR" },
		text = {
			[vim.diagnostic.severity.ERROR] = "\u{f06a} ",
			[vim.diagnostic.severity.WARN] = "\u{f071} ",
			[vim.diagnostic.severity.HINT] = "\u{f0eb} ",
			[vim.diagnostic.severity.INFO] = "\u{f05a} ",
		},
	},
	-- Show all diagnostics as underline (for their messages type `<Leader>xd`)
	underline = { severity = { min = "HINT", max = "ERROR" } },
	-- Show more details immediately for errors on the current line
	virtual_lines = false,
	virtual_text = false,
	-- prefix = '●',
	-- spacing = 4,
	-- current_line = true,
	-- severity = { min = 'ERROR', max = 'ERROR' },
	-- },
	update_in_insert = false,
	severity_sort = true,
	float = { source = "if_many" },
}

-- Use `later()` to avoid sourcing `vim.diagnostic` on startup
Config.later(function()
	vim.diagnostic.config(diagnostic_opts)
end)

local capabilities = vim.lsp.protocol.make_client_capabilities()
vim.lsp.config("*", { capabilities = capabilities })

local rust_analyzer = "/opt/homebrew/bin/rust-analyzer"
vim.g.rustaceanvim = vim.tbl_deep_extend("force", vim.g.rustaceanvim or {}, {
	server = {
		capabilities = capabilities,
		-- rustup's proxy crashes when its rust-analyzer component is missing
		cmd = vim.fn.executable(rust_analyzer) == 1 and { rust_analyzer }
			or nil,
	},
})

Lsp.servers = {
	"basedpyright",
	"bashls",
	-- 'clangd',
	-- 'copilot',
	"cssls",
	"efm",
	"gopls",
	"harper_ls",
	"helm_ls",
	"html",
	"jdtls",
	"jsonls",
	"lua_ls",
	"mpls",
	"ruby_lsp",
	"sourcekit",
	"tailwindcss",
	"taplo",
	"texlab",
	"vtsls",
	"yamlls",
	"zls",
	"zuban",
}
vim.lsp.enable(Lsp.servers)

Config.lsp = Lsp
return Lsp
