-- Runtime plugins that are off, or can wait until the first screen is drawn
local M = {}

-- cinch's `disable_runtime` sources every runtime plugin itself, which is slower
local disabled = {
	"gzip",
	"nvim_net_plugin",
	"nvim_zip_plugin",
	"remote_plugins",
	"tarPlugin",
	"tutor_mode_plugin",
}

local function defer(name)
	local guard = "loaded_" .. name
	vim.g[guard] = 1
	Config.later(function()
		vim.g[guard] = nil
		vim.cmd.runtime({ "plugin/" .. name .. ".vim", bang = true })
	end)
end

function M.setup()
	for _, name in ipairs(disabled) do
		vim.g["loaded_" .. name] = 1
	end
	vim.g.termfeatures = { osc52 = false }
	defer("matchit")
	if not require("configs.funcs.global").opens_directory() then
		defer("netrwPlugin")
	end
end

return M
