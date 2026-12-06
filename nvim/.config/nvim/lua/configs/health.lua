-- `:checkhealth configs`
local M = {}

local health = vim.health

local function check_startup()
	health.start("Startup")
	local ms = vim.g.ui_loaded_time
	if not ms then
		return health.info("no startup time recorded (no UI attached)")
	end
	local report = ms < 50 and health.ok or health.warn
	report(("UI ready %.1f ms after init.lua started"):format(ms))
end

local function check_sections()
	health.start("Config sections")
	local errors = require("configs.funcs.plugins").errors
	if not next(errors) then
		return health.ok("every section loaded")
	end
	for name, err in vim.spairs(errors) do
		health.error(name .. " failed", err)
	end
end

local function check_servers()
	health.start("Language servers")
	for _, name in ipairs(require("core.langs.10_languages").servers) do
		local config = vim.lsp.config[name]
		local cmd = config and config.cmd
		if not cmd then
			health.error(
				name .. " has no `cmd`",
				"Add one in lsp/" .. name .. ".lua"
			)
		elseif type(cmd) == "function" then
			health.info(
				name .. " picks its command at runtime, so it isn't checked"
			)
		elseif vim.fn.executable(cmd[1]) == 0 then
			health.warn(("%s: `%s` is not installed"):format(name, cmd[1]))
		else
			health.ok(name)
		end
	end
end

--- @param title string
--- @param by_ft table<string, any>
--- @param list fun(ft: string): { name: string, available: boolean }[]
local function check_tools(title, by_ft, list)
	health.start(title)
	local missing = {}
	for ft in vim.spairs(by_ft) do
		for _, tool in ipairs(list(ft)) do
			if not tool.available then
				missing[tool.name] = missing[tool.name] or {}
				table.insert(missing[tool.name], ft)
			end
		end
	end
	if not next(missing) then
		return health.ok("all installed")
	end
	for name, fts in vim.spairs(missing) do
		health.warn(
			("`%s` is not installed (%s)"):format(name, table.concat(fts, ", "))
		)
	end
end

local function check_linter_failures()
	local failures = require("langs.30_linters").failures()
	for name, message in vim.spairs(failures) do
		health.error(name .. " failed on its last run", message)
	end
end

function M.check()
	local formatting = require("langs.20_formatters")
	local linting = require("langs.30_linters")
	check_startup()
	check_sections()
	check_servers()
	check_tools("Formatters", formatting.formatters, function(ft)
		return formatting.list_formatters(ft, { all = true })
	end)
	check_tools("Linters", linting.linters_by_ft, function(ft)
		return linting.list_linters(ft, { all = true })
	end)
	check_linter_failures()
end

return M
