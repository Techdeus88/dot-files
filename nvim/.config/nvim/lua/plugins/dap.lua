local _dap_initialized = false

local function init_dap()
	if _dap_initialized then
		return
	end

	_dap_initialized = true

	local dap = require("dap")

	local js_debug_path = vim.fn.expand("$HOME/js-debug/src/dapDebugServer.js")

	dap.adapters["pwa-node"] = {
		type = "server",
		host = "localhost",
		port = "${port}",
		executable = {
			command = "node",
			args = { js_debug_path, "${port}" },
		},
	}

	dap.adapters["node"] = function(cb, config)
		if config.type == "node" then
			config.type = "pwa-node"
		end
		local a = dap.adapters["pwa-node"]
		if type(a) == "function" then
			a(cb, config)
		else
			cb(a)
		end
	end

	-- Disable default nvim-dap behavior of automatically loading .vscode/launch.json
	---@diagnostic disable-next-line: duplicate-set-field
	dap.providers.configs["dap.launch.json"] = function()
		return {}
	end

	local js_filetypes =
		{ "typescript", "javascript", "typescriptreact", "javascriptreact" }
	for _, ft in ipairs(js_filetypes) do
		dap.configurations[ft] = {
			{
				type = "pwa-node",
				request = "attach",
				name = "Nvim Debug App",
				port = 9229,
				address = "localhost",
				localRoot = vim.fn.getcwd(),
				remoteRoot = "/usr/src/app",
				sourceMaps = true,
				protocol = "inspector",
				cwd = vim.fn.getcwd(),
			},
			{
				type = "pwa-node",
				request = "launch",
				name = "Nvim Mocha Tests",
				program = vim.fn.getcwd() .. "/node_modules/mocha/bin/_mocha",
				args = {
					"--require",
					"ts-node/register/transpile-only",
					"--require",
					"source-map-support/register",
					"--reporter",
					"spec",
					"--colors",
					vim.fn.getcwd() .. "/tests/unit/**/*.[tj]s",
				},
				internalConsoleOptions = "openOnSessionStart",
				skipFiles = { "<node_internals>/**" },
				sourceMaps = true,
				protocol = "inspector",
				cwd = vim.fn.getcwd(),
			},
			{
				type = "pwa-node",
				request = "launch",
				name = "Launch TypeScript File",
				cwd = "${workspaceFolder}",
				runtimeExecutable = "npx",
				runtimeArgs = { "tsx", "${file}" },
				sourceMaps = true,
				protocol = "inspector",
				skipFiles = { "<node_internals>/**" },
			},
			{
				type = "pwa-node",
				request = "attach",
				name = "Attach to Running Node Process",
				processId = require("dap.utils").pick_process,
				cwd = "${workspaceFolder}",
				sourceMaps = true,
			},
		}
	end
end

return {
	{
		"mfussenegger/nvim-dap",
		version = "b516f20b",
		cmd = { "DapNew", "DapToggleBreakpoint" },
		keys = {
			{
				"<leader>db",
				function()
					init_dap()
					require("dap").toggle_breakpoint()
				end,
				desc = "Toggle Breakpoint",
			},
			{
				"<leader>dB",
				function()
					init_dap()
					require("dap").list_breakpoints()
					vim.cmd("copen")
				end,
				desc = "List Breakpoints",
			},
			{
				"<leader>dc",
				function()
					init_dap()
					require("dap").continue()
				end,
				desc = "Run/Continue",
			},
			{
				"<leader>dC",
				function()
					init_dap()
					require("dap").run_to_cursor()
				end,
				desc = "Run to Cursor",
			},
			{
				"<leader>dg",
				function()
					init_dap()
					require("dap").goto_()
				end,
				desc = "Go to Line (No Execute)",
			},
			{
				"<leader>di",
				function()
					init_dap()
					require("dap").step_into()
				end,
				desc = "Step Into",
			},
			{
				"<leader>dj",
				function()
					init_dap()
					require("dap").down()
				end,
				desc = "Down",
			},
			{
				"<leader>dk",
				function()
					init_dap()
					require("dap").up()
				end,
				desc = "Up",
			},
			{
				"<leader>dl",
				function()
					init_dap()
					require("dap").run_last()
				end,
				desc = "Run Last",
			},
			{
				"<leader>do",
				function()
					init_dap()
					require("dap").step_out()
				end,
				desc = "Step Out",
			},
			{
				"<leader>dO",
				function()
					init_dap()
					require("dap").step_over()
				end,
				desc = "Step Over",
			},
			{
				"<leader>dP",
				function()
					init_dap()
					require("dap").pause()
				end,
				desc = "Pause",
			},
			{
				"<leader>dr",
				function()
					init_dap()
					vim.cmd("DapViewJump repl")
				end,
				desc = "Toggle REPL",
			},
			{
				"<leader>ds",
				function()
					init_dap()
					require("dap").session()
				end,
				desc = "Session",
			},
			{
				"<leader>dt",
				function()
					init_dap()
					require("dap").terminate()
				end,
				desc = "Terminate",
			},
			{
				"<leader>dh",
				function()
					init_dap()
					require("dap-view").hover()
				end,
				desc = "DAP Hover",
			},
			{
				"<leader>du",
				function()
					init_dap()
					vim.cmd("DapViewToggle")
				end,
				desc = "DAP View Toggle",
			},
			{
				"<leader>dw",
				function()
					init_dap()
					vim.cmd("DapViewWatch")
				end,
				mode = "x",
				desc = "DAP Watch Selection",
			},
		},
	},
	{
		"igorlfs/nvim-dap-view",
		deps = { "mfussenegger/nvim-dap" },
		version = vim.version.range("1.*"),
		cmd = {
			"DapViewJump",
			"DapViewToggle",
			"DapViewWatch",
		},
		config = function()
			-- nvim-dap-view setup
			require("dap-view").setup({
				auto_toggle = true,
				winbar = {
					controls = {
						enabled = true,
					},
				},
				windows = {
					size = 0.4,
					position = "right",
				},
				virtual_text = {
					enabled = true,
				},
				keymaps = {
					base = {
						next_view = "<Tab>",
						prev_view = "<S-Tab>",
					},
				},
			})
		end,
	},
}
