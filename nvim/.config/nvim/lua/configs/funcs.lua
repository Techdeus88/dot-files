-- Public API aggregator for core.funcs.
-- Lazily resolves each function from its submodule on first access via an
-- __index metatable, caching the result, so that require("core.funcs") does not
-- eagerly load every submodule. On a name collision the earlier entry in
-- `submodules` wins (deterministic resolution order).
-- To use a specific submodule directly: require("configs.funcs.fs"), etc.
---@module "configs.funcs"

local submodules = {
	"configs.funcs.editor",
	"configs.funcs.fs",
	"configs.funcs.file",
	"configs.funcs.git",
	"configs.funcs.global",
	"configs.funcs.plugins",
	"configs.funcs.system",
	"configs.funcs.table",
	"configs.funcs.ui",
	"configs.funcs.window",
}

return setmetatable({}, {
	__index = function(t, key)
		for _, name in ipairs(submodules) do
			local value = require(name)[key]
			if value ~= nil then
				t[key] = value -- cache for subsequent lookups
				return value
			end
		end
		return nil
	end,
})
