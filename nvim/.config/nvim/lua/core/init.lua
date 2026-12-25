local function getOS()
	local os_name = jit.os
	local os_short = {
		["OSX"] = "mac",
		["Linux"] = "linux",
		["Windows"] = "unsupported",
	}
	return os_short[os_name] or "other"
end

---@type "mac"|"linux"|"unsupported"|"other"
local os = getOS()

if os == "unsupported" then
	print("Your OS is not supported!")
else
	local pep = require("core.pep")
	local pack = require("core.pack")
	local funcs = require("configs.funcs")
	-- pep.init()

	funcs.configs("before")
	pack.setup({
		spec = "modules",
		colorscheme = require("configs.colorscheme").current_scheme,
		on_error = funcs.report_errors,
		confirm = false,
	})
	-- pep.load()
	funcs.configs("after")

	Config.os = os
end
