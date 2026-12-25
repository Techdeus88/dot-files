-- nvim-dap adapters/configurations, shared by modules/dap.lua and the dap keys
-- in configs/keymaps/plugins.lua
local _dap_initialized = false

local M = {}

--- Adapters and launch configurations, set up once, on the first debug key.
function M.init()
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

return M
