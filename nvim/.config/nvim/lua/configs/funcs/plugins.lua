local M = {}

M.before_below = 40

-- After-phase configs that wait for the `later` queue: nothing needs them until you type.
M.deferred = { [""] = true }

M.merge = function(tbl1, tbl2)
	if type(tbl1) == "table" and type(tbl2) == "table" then
		for k, v in pairs(tbl2) do
			if type(v) == "table" and type(tbl1[k] or false) == "table" then
				M.merge(tbl1[k], v)
			else
				tbl1[k] = v
			end
		end
	end
	return tbl1
end

local merged
local function load_configs()
	if not merged then
		local user_configs = {}
		merged = M.merge(vim.deepcopy(require("configs")), user_configs)
	end
	return merged
end

M.errors = {} -- section name -> traceback, for `:checkhealth configs`

local function run(key, f)
	local ok, err = xpcall(f, debug.traceback)
	if not ok then
		M.errors[key] = err
		vim.notify(
			("config %s failed:\n%s"):format(key, err),
			vim.log.levels.ERROR
		)
	end
end

M.configs = function(phase)
	local configs = load_configs()
	local keys = vim.tbl_keys(configs)
	table.sort(keys)
	for _, key in ipairs(keys) do
		local f = configs[key]
		local before = (tonumber(key:match("^(%d+)")) or math.huge)
			< M.before_below
		if type(f) == "function" and before == (phase == "before") then
			if phase == "after" and M.deferred[key] then
				vim.schedule(function()
					run(key, f)
				end)
			else
				run(key, f)
			end
		end
	end
end

-- The snapshots directory (version sets + the `active` marker).
---@return string
M.snapshot_dir = function()
	return Config.deus_path .. "/.snapshots"
end

-- Reads the active snapshot name from <snapshot_dir>/active; "default" when unset.
---@return string  Active snapshot name
M.get_snapshot = function()
	local f = io.open(M.snapshot_dir() .. "/active", "r")
	if f then
		local name = (f:read("*a") or ""):gsub("%s+", "")
		f:close()
		if name ~= "" then
			return name
		end
	end
	return "default"
end

-- Reads the active version snapshot, decoded ({ plugins = {…}, mason = {…} }), or {}.
---@return table
M.read_snapshot = function()
	local f = io.open(M.snapshot_dir() .. "/" .. M.get_snapshot(), "r")
	if not f then
		return {}
	end
	local content = f:read("*a")
	f:close()
	local ok, data = pcall(vim.json.decode, content)
	return (ok and type(data) == "table") and data or {}
end

---@return string|nil                       Commit hash, or nil if not pinned
M.get_commit = function(plugin, plugins_snapshot)
	if type(plugins_snapshot) ~= "table" then
		return nil
	end
	-- A snapshot is `{ plugins = {…}, mason = {…} }`. (The flat lazy-lock shape it used to also
	-- accept is gone with the lockfile that had it — no backward compatibility.)
	-- A missing `plugins` key is NOT an error: `read_snapshot` returns `{}` when the snapshot file
	-- is absent, and every plugin then legitimately tracks HEAD. Indexing it unguarded threw
	-- `attempt to index a nil value` for the FIRST plugin the loader asked about, which aborted
	-- `lvim-pack.setup` and left the editor with no plugins at all.
	local plugins = plugins_snapshot.plugins
	if type(plugins) ~= "table" then
		return nil
	end
	local entry = plugins[plugin]
	if type(entry) ~= "table" then
		return nil
	end
	return entry.commit or entry.tag or entry.branch or nil
end

function M.saved_theme()
	local path = vim.fn.stdpath("state") .. "/theme.txt"
	local ok, lines = pcall(vim.fn.readfile, path, "", 1) -- first line only
	if not ok or not lines[1] then
		return nil
	end
	local name = vim.trim(lines[1])
	return name
end

return M
