--
-- Spec fields (lazy.nvim-like):
-- require("core.pack").setup({
--   spec = "plugins",          -- folder under lua/, absolute path, or a list of specs
--   recursive = false,         -- also read subfolders
--   colorscheme = "name",      -- or a function; optional, see below
--   on_error = function(errors) end,
-- })
-- Lower level: local specs, errors = pack.init(opts); pack.load(specs, opts)
--
-- "now" plugins load after everything is installed, colorschemes first: the plugin
-- shipping colors/<colorscheme>.lua|vim, then any plugin with a colors/ file, then the
-- rest in spec order.
--
--   version          passed to vim.pack (branch, tag, commit or vim.version.range)
--   deps / dependencies  specs loaded before this plugin
--   enabled = false  not installed, not loaded
--   cond = false     installed, not loaded
--   init(plugin)     runs at startup, before the plugin loads
--   config(plugin, opts) / opts   setup; with only opts, require(main).setup(opts)
--   main             module name for the opts-only setup
--   after(plugin)    runs right after config
--   load = "now"|"later"|"trigger"|"dep"  when to load the plugin (default: "later")
--   event            "Event", "Event pattern", "VeryLazy", or a list of them
--   ft, cmd, keys    lazy-load triggers
--   build            on install/update only: function, ":VimCmd" or a shell command
--
-- The same plugin may be specified more than once (in any file, or as a dependency);
-- its specs are merged in the order they are read, as lazy.nvim does:
--   opts                   chained: tables deep-merge, a function gets the opts so far
--                          and returns the new opts (or mutates and returns nothing)
--   event, ft, cmd, keys   added together
--   deps / dependencies    added together
--   src / [1], name        the first one given
--   anything else          the last one given (config, build, init, main, version, ...)
--
-- Every spec is normalised once, in build_plugins, into a pack.Plugin. Functions in a
-- spec (cond, enabled, init, opts, config, after, build) get that plugin object; it
-- reads through to the spec, so `plugin.opts`, `plugin.main` etc. still work.
local M = {}

---@class pack.Stat
---@field seq integer      load order (1 = first plugin packadd-ed)
---@field via string       what loaded it: now | later | event:X | ft:X | cmd:X | key:X | dep:parent | build
---@field mode string      now | later | trigger | dep (how it was declared/scheduled)
---@field at number        ms since nvim started (vim.g.start) when the load began
---@field deps_ms number   time spent loading its deps first
---@field packadd_ms number
---@field config_ms number init-free setup: opts/config
---@field after_ms number
---@field self_ms number   packadd + config + after (deps excluded)
---@field total_ms number  self + deps

---@alias pack.LoadMode "now"|"later"|"trigger"|"dep"
---@alias pack.State "pending"|"loading"|"loaded"|"failed"

---@class pack.Triggers
---@field event string[]
---@field ft string[]
---@field cmd string[]
---@field keys table[]

---@class pack.Plugin
---@field name string
---@field src string            full git URL
---@field version? string|vim.VersionRange
---@field spec table            every spec given for the plugin, merged (see merge_specs)
---@field frags table[]         those specs, in the order read
---@field deps string[]         names, loaded before this plugin
---@field top boolean           declared at top level (not only as a dependency)
---@field on_rtp boolean        its directory is on the runtimepath (packadd or packadd!)
---@field enabled boolean       spec.enabled, evaluated once
---@field cond boolean          spec.cond, evaluated once
---@field load pack.LoadMode    decided once, in build_plugins
---@field triggers pack.Triggers
---@field state pack.State
---@field stubs { cmds: string[], keys: { [1]: string, [2]: string }[] }
---@field stat? pack.Stat
---@field init_ms? number
---@field error? string         last packadd/config/after error

---@type table<string, pack.Plugin>
M.specs = {}
---@type table<string, boolean>  kept in step with plugin.state ~= "pending"
M.loaded = {}

---@type { order: string[], by_name: table<string, pack.Stat>, init_ms: table<string, number> }
M.stats = { order = {}, by_name = {}, init_ms = {} }

-- Small lazy-loading layer on top of vim.pack.
local hrtime = vim.uv.hrtime
local function ms(a, b)
	return (b - a) / 1e6
end
local function since_start(t)
	return vim.g.start and ms(vim.g.start, t) or 0
end

local function to_src(url)
	if url:find("^https?://") or url:find("^git@") or url:find("^ssh://") then
		return url
	end
	return "https://github.com/" .. url
end

local function extract_name(url)
	local name = url:gsub("/+$", ""):match("([^/:]+)$")
	return (name:gsub("%.git$", ""))
end

local function list(v)
	if v == nil then
		return {}
	end
	return type(v) == "table" and v or { v }
end

local function notify_err(name, what, err)
	vim.notify(("pack: %s %s failed:\n%s"):format(name, what, err), vim.log.levels.ERROR)
end

local function plugin_path(name)
	return vim.fs.joinpath(vim.fn.stdpath("data"), "site", "pack", "core", "opt", name)
end

local function has_setup(spec)
	return spec.config ~= nil or spec.opts ~= nil
end

-- ── Spec merging (lazy.nvim-style) ─────────────────────────

local LIST_KEYS = { event = true, ft = true, cmd = true, keys = true }
local FIRST_KEYS = { [1] = true, src = true, name = true }
-- Merged into pack.Plugin.deps by build_plugins instead
local SKIP_KEYS = { deps = true, dependencies = true }

--- Chain several `opts` (tables and functions) into one function
local function chain_opts(list_of_opts)
	return function(plugin, base)
		local opts = base or {}
		for _, v in ipairs(list_of_opts) do
			if type(v) == "function" then
				local res = v(plugin, opts)
				if res ~= nil then
					opts = res
				end
			elseif type(v) == "table" then
				opts = vim.tbl_deep_extend("force", opts, v)
			end
		end
		return opts
	end
end

--- Merge every spec given for one plugin, in the order read, into a new table.
--- The specs themselves are left untouched.
---@param frags table[]
---@return table
local function merge_specs(frags)
	if #frags == 1 then
		return frags[1]
	end
	local out, opts = {}, {}
	for _, f in ipairs(frags) do
		for k, v in pairs(f) do
			if SKIP_KEYS[k] then
				-- handled by the caller
			elseif k == "opts" then
				opts[#opts + 1] = v
			elseif LIST_KEYS[k] then
				local acc = out[k] or {}
				for _, item in ipairs(list(v)) do
					-- dedupe plain triggers ("InsertEnter"); key specs are tables
					if type(item) ~= "string" or not vim.list_contains(acc, item) then
						acc[#acc + 1] = item
					end
				end
				out[k] = acc
			elseif FIRST_KEYS[k] then
				if out[k] == nil then
					out[k] = v
				end
			else
				out[k] = v
			end
		end
	end
	if #opts == 1 then
		out.opts = opts[1]
	elseif #opts > 1 then
		out.opts = chain_opts(opts)
	end
	return out
end

-- ── Plugin object ──────────────────────────────────────────

-- Fields the plugin does not have read through to its spec (opts, main, build, ...)
local Plugin = {
	__index = function(self, key)
		return rawget(self, "spec")[key]
	end,
}

---@return pack.Plugin
local function new_plugin(name, url, spec, top)
	return setmetatable({
		name = name,
		src = to_src(url),
		version = spec.version,
		spec = spec,
		deps = {},
		frags = { spec },
		top = top,
		on_rtp = false,
		enabled = true,
		cond = true,
		load = "later",
		triggers = { event = {}, ft = {}, cmd = {}, keys = {} },
		state = "pending",
		stubs = { cmds = {}, keys = {} },
	}, Plugin)
end

-- `enabled` / `cond`: nil means yes; a function gets the plugin, and an error means no
local function check(v, plugin)
	if v == nil then
		return true
	end
	if type(v) == "function" then
		local ok, res = pcall(v, plugin)
		return ok and res ~= false
	end
	return v ~= false
end

---@param p pack.Plugin
local function has_triggers(p)
	local t = p.triggers
	return #t.event > 0 or #t.ft > 0 or #t.cmd > 0 or #t.keys > 0
end

---@param p pack.Plugin
---@return pack.LoadMode
local function resolve_load(p)
	if has_triggers(p) then
		return "trigger"
	end
	local load = p.spec.load
	if load == "now" or load == "later" then
		return load
	end
	-- A bare dependency loads with the plugin that needs it
	if not p.top and not has_setup(p.spec) then
		return "dep"
	end
	return "later"
end

--- Flatten file specs into a vim.pack list, filling M.specs (keyed by name).
---@return vim.pack.Spec[]
local function build_plugins(specs)
	local touched, seen = {}, {}

	local function add(spec, top)
		if type(spec) == "string" then
			spec = { spec }
		end
		if type(spec) ~= "table" then
			return
		end
		local url = type(spec[1]) == "string" and spec[1] or spec.src
		if not url then
			return
		end
		local name = spec.name or extract_name(url)

		-- Dependencies first, so they come before the plugin in the list
		local deps = {}
		for _, dep in ipairs(list(spec.deps or spec.dependencies)) do
			local dep_name = add(dep, false)
			if dep_name then
				deps[#deps + 1] = dep_name
			end
		end

		local p = M.specs[name]
		if not p then
			p = new_plugin(name, url, spec, top)
			M.specs[name] = p
		else
			p.frags[#p.frags + 1] = spec
		end
		p.top = p.top or top
		for _, d in ipairs(deps) do
			if not vim.list_contains(p.deps, d) then
				p.deps[#p.deps + 1] = d
			end
		end

		if not seen[name] then
			seen[name] = true
			touched[#touched + 1] = p
		end
		return name
	end
	for _, spec in ipairs(specs) do
		add(spec, true)
	end

	-- Everything below needs the final, merged spec
	local plugins = {}
	for _, p in ipairs(touched) do
		p.spec = merge_specs(p.frags)
		local s = p.spec
		p.src = to_src(s[1] or s.src)
		p.version = s.version
		p.triggers = {
			event = list(s.event),
			ft = list(s.ft),
			cmd = list(s.cmd),
			keys = list(s.keys),
		}
		p.enabled = check(s.enabled, p)
		p.cond = check(s.cond, p)
		p.load = resolve_load(p)
		-- enabled = false: not installed
		if p.enabled then
			plugins[#plugins + 1] = {
				src = p.src,
				name = p.name,
				version = p.version,
				data = {
					load = p.load,
					enabled = p.enabled,
					cond = p.cond,
				},
			}
		end
	end
	_G.Config_specs = M.specs
	return plugins
end

---@param p? pack.Plugin
local function active(p)
	return p ~= nil and p.enabled and p.cond
end

-- Module to require for an opts-only spec
---@param p pack.Plugin
local function main_module(p)
	if p.spec.main then
		return p.spec.main
	end
	local name = p.name
	local function norm(s)
		return (s:lower():gsub("%.lua$", ""):gsub("^n?vim[%-_]", ""):gsub("[%.%-_]n?vim$", ""):gsub("[%.%-_]", ""))
	end
	local mods = {}
	for entry in vim.fs.dir(vim.fs.joinpath(plugin_path(name), "lua")) do
		mods[#mods + 1] = (entry:gsub("%.lua$", ""))
	end
	for _, mod in ipairs(mods) do
		if norm(mod) == norm(name) then
			return mod
		end
	end
	if #mods == 1 then
		return mods[1]
	end
	return (name:gsub("%.nvim$", ""):gsub("%.lua$", ""))
end

-- "later" work waits for `User BaseLater` (fired on UIEnter, see configs/autocmds.lua),
-- "later" work waits for `UIEnter` (fired on UIEnter, see configs/autocmds.lua),
-- then runs in queue order: spec order, deps before the plugins that need them.
local later_queue, later_fired = {}, false

local function run_later(f)
	local ok, err = xpcall(f, debug.traceback)
	if not ok then
		vim.notify("pack: later failed:\n" .. err, vim.log.levels.ERROR)
	end
end

--- Run `f` once `UIEnter` has fired (right away, scheduled, if it already has).
vim.api.nvim_create_autocmd("UIEnter", {
	once = true,
	group = vim.api.nvim_create_augroup("core-pack-later", { clear = true }),
	desc = "pack: load later plugins",
	callback = function()
		later_fired = true
		local queue = later_queue
		later_queue = {}
		for _, f in ipairs(queue) do
			run_later(f)
		end
	end,
})

--- Run `f` once `UIEnter` has fired (right away, scheduled, if it already has).
local function later(f)
	if later_fired then
		return vim.schedule(function()
			run_later(f)
		end)
	end
	later_queue[#later_queue + 1] = f
end

-- Remove the placeholder commands and keymaps that trigger a lazy load
---@param p pack.Plugin
local function del_stubs(p)
	local s = p.stubs
	p.stubs = { cmds = {}, keys = {} }
	for _, cmd in ipairs(s.cmds) do
		pcall(vim.api.nvim_del_user_command, cmd)
	end
	for _, k in ipairs(s.keys) do
		pcall(vim.keymap.del, k[1], k[2])
	end
end

local function mode_of(via)
	local kind = via:match("^(%w+)")
	if kind == "now" or kind == "later" or kind == "dep" then
		return kind
	end
	return "trigger"
end

-- Run a spec hook; on error, mark the plugin failed and report it
---@param p pack.Plugin
local function run_hook(p, what, f, ...)
	local ok, err = xpcall(f, debug.traceback, ...)
	if not ok then
		p.state, p.error = "failed", err
		notify_err(p.name, what, err)
	end
	return ok
end

--- Load a plugin (and its deps): packadd, config/opts, after.
---@param name string
---@param via? string what caused the load (see pack.Stat.via)
local function load(name, via)
	local p = M.specs[name]
	if not active(p) or p.state ~= "pending" then
		return
	end
	---@cast p pack.Plugin
	via = via or "manual"
	p.state = "loading"
	M.loaded[name] = true
	local t0 = hrtime()
	for _, dep in ipairs(p.deps) do
		load(dep, "dep:" .. name)
	end
	del_stubs(p)

	-- Sequence is taken after the deps, so it matches packadd order
	local stats = M.stats
	stats.order[#stats.order + 1] = name
	local stat = { seq = #stats.order, via = via, mode = mode_of(via) }
	stats.by_name[name] = stat
	p.stat = stat
	local t1 = hrtime()
	stat.at = since_start(t1)
	stat.deps_ms = ms(t0, t1)

	local function finish(t_pack, t_cfg, t_after)
		stat.packadd_ms = ms(t1, t_pack)
		stat.config_ms = ms(t_pack, t_cfg or t_pack)
		stat.after_ms = ms(t_cfg or t_pack, t_after or t_cfg or t_pack)
		stat.self_ms = stat.packadd_ms + stat.config_ms + stat.after_ms
		stat.total_ms = stat.self_ms + stat.deps_ms
		if p.state == "loading" then
			p.state = "loaded"
		end
	end

	local ok, err = pcall(vim.cmd.packadd, name)
	local t_pack = hrtime()
	p.on_rtp = p.on_rtp or ok
	if not ok then
		p.state, p.error = "failed", err
		finish(t_pack)
		return notify_err(name, "packadd", err)
	end

	local spec = p.spec
	run_hook(p, "config", function()
		local opts = spec.opts
		if type(opts) == "function" then
			opts = opts(p, {})
		end
		if spec.config then
			spec.config(p, opts)
		elseif opts ~= nil then
			require(main_module(p)).setup(opts)
		end
	end)
	local t_cfg = hrtime()

	if spec.after then
		run_hook(p, "after", spec.after, p)
	end
	finish(t_pack, t_cfg, hrtime())
end

-- Autocmd count per group for an event, so a lazy load can replay the
-- triggering event to the handlers the plugin just created (as lazy.nvim does)
local function autocmd_ids(event)
	local counts = {}
	for _, au in ipairs(vim.api.nvim_get_autocmds({ event = event })) do
		if au.group then
			counts[au.group] = (counts[au.group] or 0) + 1
		end
	end
	return counts
end

local function replay(event, before, ev)
	local groups = {}
	for group, n in pairs(autocmd_ids(event)) do
		if n > (before[group] or 0) then
			groups[group] = true
		end
	end
	for group in pairs(groups) do
		pcall(vim.api.nvim_exec_autocmds, event, {
			group = group,
			buffer = vim.api.nvim_buf_is_valid(ev.buf) and ev.buf or nil,
			modeline = false,
			data = ev.data,
		})
	end
end

---@param p pack.Plugin
local function on_event(p, event)
	local name = p.name
	if event == "VeryLazy" then
		local lazy_load = vim.schedule_wrap(function()
			load(name, "event:VeryLazy")
		end)
		if vim.v.vim_did_enter == 1 then
			return lazy_load()
		end
		return vim.api.nvim_create_autocmd("UIEnter", { once = true, callback = load })
	end
	local ev_name, pattern = event:match("^(%S+)%s+(.+)$")
	ev_name = ev_name or event
	vim.api.nvim_create_autocmd(ev_name, {
		once = true,
		pattern = pattern,
		desc = "pack: load " .. name,
		callback = function(ev)
			if p.state ~= "pending" then
				return
			end
			local before = autocmd_ids(ev_name)
			load(name, "event:" .. event)
			replay(ev_name, before, ev)
		end,
	})
end

---@param p pack.Plugin
local function on_ft(p, fts)
	local name = p.name
	vim.api.nvim_create_autocmd("FileType", {
		once = true,
		pattern = fts,
		desc = "pack: load " .. name,
		callback = function(ev)
			if p.state ~= "pending" then
				return
			end
			local before = autocmd_ids("FileType")
			load(name, "ft:" .. ev.match)
			-- ftplugin files shipped by the plugin missed this buffer
			local dir = plugin_path(name)
			vim.api.nvim_buf_call(ev.buf, function()
				for _, sub in ipairs({ "ftplugin", "after/ftplugin" }) do
					for _, ext in ipairs({ "vim", "lua" }) do
						local f = vim.fs.joinpath(dir, sub, ev.match .. "." .. ext)
						if vim.uv.fs_stat(f) then
							pcall(vim.cmd.source, f)
						end
					end
				end
			end)
			replay("FileType", before, ev)
		end,
	})
end

---@param p pack.Plugin
local function on_cmd(p, cmd)
	local name = p.name
	table.insert(p.stubs.cmds, cmd)
	vim.api.nvim_create_user_command(cmd, function(args)
		load(name, "cmd:" .. cmd)
		local range = args.range == 1 and tostring(args.line1)
			or args.range == 2 and ("%d,%d"):format(args.line1, args.line2)
			or ""
		vim.cmd(("%s%s%s %s"):format(range, cmd, args.bang and "!" or "", args.args))
	end, {
		nargs = "*",
		bang = true,
		range = true,
		desc = "pack: load " .. name,
		complete = function(_, line)
			load(name, "cmd:" .. cmd .. " (complete)")
			return vim.fn.getcompletion(line, "cmdline")
		end,
	})
end

local key_opts = {
	"desc",
	"silent",
	"nowait",
	"expr",
	"remap",
	"noremap",
	"buffer",
	"unique",
	"replace_keycodes",
}

---@param p pack.Plugin
local function on_key(p, k)
	local name = p.name
	if type(k) == "string" then
		k = { k }
	end
	local lhs, rhs = k[1], k[2]
	local opts = {}
	for _, o in ipairs(key_opts) do
		opts[o] = k[o]
	end
	for _, mode in ipairs(list(k.mode or "n")) do
		if type(rhs) == "function" then
			-- Permanent mapping that makes sure the plugin is loaded first
			vim.keymap.set(mode, lhs, function(...)
				load(name, "key:" .. lhs)
				return rhs(...)
			end, opts)
		else
			table.insert(p.stubs.keys, { mode, lhs })
			vim.keymap.set(mode, lhs, function()
				load(name, "key:" .. lhs) -- deletes this stub
				if rhs then
					vim.keymap.set(mode, lhs, rhs, opts)
				end
				vim.api.nvim_feedkeys(vim.keycode(lhs), "m", false)
			end, { desc = k.desc })
		end
	end
end

-- "now" plugins, in spec order; install_plugins sorts and loads them
---@type string[]
local now_queue = {}

-- 2 = ships the configured scheme (colors/<scheme>.lua|vim), 1 = ships any colorscheme
-- (a .lua/.vim file in colors/), 0 = neither. Needs the plugin installed.
---@param name string
---@param scheme? string
---@return integer
local function colorscheme_rank(name, scheme)
	local dir = vim.fs.joinpath(plugin_path(name), "colors")
	if not vim.uv.fs_stat(dir) then
		return 0
	end
	if scheme then
		for _, ext in ipairs({ ".lua", ".vim" }) do
			if vim.uv.fs_stat(vim.fs.joinpath(dir, scheme .. ext)) then
				return 2
			end
		end
	end
	for file in vim.fs.dir(dir) do
		if file:match("%.lua$") or file:match("%.vim$") then
			return 1
		end
	end
	return 0
end

--- Set up how one plugin loads: called from vim.pack.add's `load`.
local function setup_plugin(name)
	local p = M.specs[name]
	if not active(p) then
		return
	end
	---@cast p pack.Plugin

	if p.spec.init then
		local t = hrtime()
		local ok = run_hook(p, "init", p.spec.init, p)
		p.init_ms = ms(t, hrtime())
		M.stats.init_ms[name] = p.init_ms
		-- run_hook marked it "failed", so load() is a no-op from here: registering
		-- cmd/key stubs would make them re-trigger themselves forever
		if not ok then
			return
		end
	end

	if p.load == "now" then
		-- Loaded by install_plugins once everything is installed, colorschemes first
		now_queue[#now_queue + 1] = name
	elseif p.load == "later" then
		later(function()
			load(name, "later")
		end)
	elseif p.load == "trigger" then
		local t = p.triggers
		for _, event in ipairs(t.event) do
			on_event(p, event)
		end
		if #t.ft > 0 then
			on_ft(p, t.ft)
		end
		for _, cmd in ipairs(t.cmd) do
			on_cmd(p, cmd)
		end
		for _, k in ipairs(t.keys) do
			on_key(p, k)
		end
	end
	-- "dep": loads with the plugin that needs it
end

local function run_build(name)
	local p = M.specs[name]
	local build = p and p.spec.build
	if not build then
		return
	end
	if type(build) == "string" and build:sub(1, 1) == ":" then
		-- An Ex command needs the plugin's commands: load it fully
		load(name, "build")
	elseif p.state == "pending" then
		-- Runtimepath only: plugin/ is not sourced and config does not run. A full load
		-- here would start the plugin before its build is done (fff schedules indexing,
		-- and a blocking build that pumps the loop with vim.wait runs that indexing against
		-- a missing binary). It also keeps lazy triggers in place. The normal load
		-- (later/trigger) still sources plugin/ afterwards.
		-- Deps go on the runtimepath first: a build that requires the plugin's
		-- modules (blink.cmp needs blink.lib) would otherwise fail, and a failed
		-- require leaves a sentinel in package.loaded that breaks the real load
		-- later with "loop or previous error loading module".
		local function add_rtp(n)
			local d = M.specs[n]
			if not d or d.on_rtp or d.state ~= "pending" then
				return
			end
			-- Set before the deps: also stops a dependency cycle
			d.on_rtp = true
			for _, dep in ipairs(d.deps) do
				add_rtp(dep)
			end
			d.on_rtp = pcall(vim.cmd.packadd, { n, bang = true })
		end
		add_rtp(name)
	end
	if type(build) == "function" then
		local ok, err = xpcall(build, debug.traceback, p)
		if not ok then
			notify_err(name, "build", err)
		end
	elseif type(build) == "string" and build:sub(1, 1) == ":" then
		local ok, err = pcall(function()
			vim.cmd(build:sub(2))
		end)
		if not ok then
			notify_err(name, "build", err)
		end
	elseif type(build) == "string" then
		vim.notify(("pack: building %s (%s)"):format(name, build))
		vim.system({ "sh", "-c", build }, { cwd = plugin_path(name), text = true }, function(res)
			vim.schedule(function()
				if res.code == 0 then
					vim.notify(("pack: built %s"):format(name))
				else
					notify_err(name, "build", (res.stderr or "") .. (res.stdout or ""))
				end
			end)
		end)
	end
end

--- Run `build` after a plugin is installed or updated (never on a plain start).
local function setup_build_hook()
	vim.api.nvim_create_autocmd("PackChanged", {
		group = vim.api.nvim_create_augroup("core-pack-build", { clear = true }),
		callback = function(ev)
			local kind, name = ev.data.kind, ev.data.spec.name
			if kind == "install" or kind == "update" then
				-- After startup, so deps and configs are in place
				vim.schedule(function()
					run_build(name)
				end)
			end
		end,
	})
end

--- Plugins vim.pack has on disk that no spec mentions.
local function orphans()
	local out = {}
	for _, p in ipairs(vim.pack.get(nil, { info = false })) do
		if not M.specs[p.spec.name] then
			out[#out + 1] = p.spec.name
		end
	end
	return out
end

--- Read plugin specs from every .lua file under a path.
--- `root` is a module path ("plugins", "core.langs") or a directory ("~/x", "/abs", "./rel").
--- Each file returns either a single spec or a list of them.
---@param root string
---@param opts? { recursive?: boolean }
---@return table[] specs, string[] errors
local function read_specs(root, opts)
	opts = opts or {}
	local dir = root:find("^[/~.]") and vim.fs.normalize(root)
		or vim.fs.joinpath(vim.fn.stdpath("config"), "lua", (root:gsub("%.", "/")))

	-- Collect the files, sorted so 00_index.lua loads first
	local files = {}
	for name, kind in vim.fs.dir(dir, { depth = opts.recursive and math.huge or 1 }) do
		if kind == "file" and name:sub(-4) == ".lua" then
			files[#files + 1] = vim.fs.joinpath(dir, name)
		end
	end
	table.sort(files)

	local specs, errors = {}, {}
	local function add(value)
		if type(value) ~= "table" then
			return
		end
		if type(value[1]) == "string" or value.src or value.dir then
			specs[#specs + 1] = value
		else -- a list of specs
			for _, v in ipairs(value) do
				add(v)
			end
		end
	end
	for _, file in ipairs(files) do
		-- loadfile, not require: no stale copies in package.loaded on re-read
		local chunk, err = loadfile(file)
		local ok, res = chunk ~= nil, err
		if chunk then
			ok, res = pcall(chunk)
		end
		if ok then
			add(res)
		else
			errors[#errors + 1] = ("%s: %s"):format(file, res)
		end
	end

	return specs, errors
end

---@param scheme? string  active colorscheme name, see colorscheme_rank
local function install_plugins(plugins, scheme, confirm)
	now_queue = {}
	vim.pack.add(plugins, {
		load = function(plug_data)
			setup_plugin(plug_data.spec.name)
		end,
		confirm = confirm,
	})

	-- Everything is installed now, so colors/ can be checked: colorschemes load
	-- first, everything else keeps spec order (table.sort is unstable: tie-break on it)
	local rank, pos = {}, {}
	for i, name in ipairs(now_queue) do
		rank[name], pos[name] = colorscheme_rank(name, scheme), i
	end
	table.sort(now_queue, function(a, b)
		if rank[a] ~= rank[b] then
			return rank[a] > rank[b]
		end
		return pos[a] < pos[b]
	end)
	local queue = now_queue
	now_queue = {}
	for _, name in ipairs(queue) do
		load(name, "now")
	end
end

-- ── vim.pack report ────────────────────────────────────────
-- Two views in one window, shown as a float (`:PackReport`) or as a split on the right
-- taking half the editor (`:PackReport split` / `:PackReportSplit`):
--   overview  one row per plugin; <CR> opens the plugin under the cursor
--   plugin    one plugin at a time; h / l step back and forward through the list
-- <Tab> switches views, q closes.
--
-- The report is drawn as plain, pre-aligned text with extmark highlights rather than
-- markdown: a markdown renderer shows the raw source of the cursor line (backticks,
-- `|` pipes, `\|` escapes), so rows shifted as the cursor moved. Plain text has nothing
-- to conceal, so what you see stays put.

-- Longest a cell gets: a whole `opts` table would otherwise be thousands of columns wide
local cell_max = 80
local pack_win
-- Layout of the open report window: "float" or "split"
local pack_layout
-- The open report, for the live-update handlers: set by send_to_scratch, cleared when
-- its buffer is wiped
local live_report

-- Cut `s` to cell_max columns, with an ellipsis when it is cut.
local function clip(s)
	if vim.fn.strdisplaywidth(s) > cell_max then
		return vim.fn.strcharpart(s, 0, cell_max - 1) .. "…"
	end
	return s
end

-- A value as one cell: lists joined, tables inline, on one line
local function cell(v)
	if v == nil then
		return "-"
	end
	if type(v) == "table" then
		v = vim.islist(v) and table.concat(vim.tbl_map(tostring, v), ", ")
			or vim.inspect(v, { newline = " ", indent = "" })
	end
	return clip((tostring(v):gsub("[\r\n]+", " ")))
end

-- Pep fields worth showing, in display order
local pep_keys = {
	"build",
	"load",
	"init",
	"opts",
	"config",
	"after",
	"event",
	"ft",
	"cmd",
	"keys",
	"deps",
	"main",
	"cond",
}

-- How a plugin is set to load, as decided in build_plugins
local function load_label(name)
	local p = M.specs[name]
	if not p then
		return "-"
	end
	if not p.enabled then
		return "disabled"
	end
	if not p.cond then
		return "off"
	end
	return p.load
end

-- A report is a list of lines, each a list of { text, hl? } chunks
local Report = {}
Report.__index = Report

local function new_report()
	return setmetatable({ lines = {} }, Report)
end

function Report:add(...)
	self.lines[#self.lines + 1] = { ... }
end

-- A line centered in the window
function Report:center(...)
	self.lines[#self.lines + 1] = { center = true, ... }
end

function Report:blank()
	self.lines[#self.lines + 1] = {}
end

-- A box-drawn table. `cols` = { { title, hl? }, ... }; each row a list of cells, where a
-- cell is a string or { text, hl }. Column widths fit the widest cell; header titles are
-- centered in their column. `opts.center` centers the whole table in the window.
function Report:table(cols, rows, opts)
	local center = opts and opts.center or nil
	local widths = {}
	for i, c in ipairs(cols) do
		widths[i] = vim.fn.strdisplaywidth(c[1])
	end
	for _, r in ipairs(rows) do
		for i, c in ipairs(r) do
			local text = type(c) == "table" and c[1] or c
			widths[i] = math.max(widths[i], vim.fn.strdisplaywidth(text))
		end
	end
	local function rule(l, m, r)
		local parts = {}
		for i, w in ipairs(widths) do
			parts[i] = ("─"):rep(w + 2)
		end
		self.lines[#self.lines + 1] = {
			center = center,
			{ l .. table.concat(parts, m) .. r, "FloatBorder" },
		}
	end
	local function row(cells, default_hl, centered)
		local chunks = { center = center, { "│", "FloatBorder" } }
		for i, c in ipairs(cells) do
			local text, hl = c, default_hl
			if type(c) == "table" then
				text, hl = c[1], c[2] or default_hl
			end
			local pad = widths[i] - vim.fn.strdisplaywidth(text)
			local left = centered and math.floor(pad / 2) or 0
			chunks[#chunks + 1] = { (" "):rep(left + 1) }
			chunks[#chunks + 1] = { text, hl }
			chunks[#chunks + 1] = { (" "):rep(pad - left + 1) }
			chunks[#chunks + 1] = { "│", "FloatBorder" }
		end
		self.lines[#self.lines + 1] = chunks
	end
	rule("┌", "┬", "┐")
	row(
		vim.tbl_map(function(c)
			return c[1]
		end, cols),
		"Title",
		true
	)
	rule("├", "┼", "┤")
	for _, r in ipairs(rows) do
		row(r)
	end
	rule("└", "┴", "┘")
end

-- Blank space kept between the text and the window border: columns each side, lines
-- above and below
local margin_x, margin_y = 2, 1

local function line_width(chunks)
	local w = 0
	for _, ch in ipairs(chunks) do
		w = w + vim.fn.strdisplaywidth(ch[1])
	end
	return w
end

-- Display width of the widest line, margins left out
function Report:width()
	local widest = 0
	for _, chunks in ipairs(self.lines) do
		widest = math.max(widest, line_width(chunks))
	end
	return widest
end

-- Plain text of every line, and the highlights as { row, col_start, col_end, group }.
-- `inner` is the width between the margins, which centered lines are centered in.
function Report:render(inner)
	local text, hls = {}, {}
	for _ = 1, margin_y do
		text[#text + 1] = ""
	end
	for _, chunks in ipairs(self.lines) do
		local indent = margin_x
		if chunks.center then
			indent = indent + math.max(0, math.floor((inner - line_width(chunks)) / 2))
		end
		local parts, col = { (" "):rep(indent) }, indent
		for _, ch in ipairs(chunks) do
			parts[#parts + 1] = ch[1]
			if ch[2] then
				hls[#hls + 1] = { #text, col, col + #ch[1], ch[2] }
			end
			col = col + #ch[1]
		end
		text[#text + 1] = #chunks == 0 and "" or table.concat(parts)
	end
	for _ = 1, margin_y do
		text[#text + 1] = ""
	end
	return text, hls
end

local function fmt_ms(v)
	return v and ("%.2f"):format(v) or "-"
end

-- Self time colored by cost
local function ms_hl(v)
	if not v then
		return "Comment"
	end
	return v >= 10 and "DiagnosticError" or v >= 3 and "DiagnosticWarn" or "DiagnosticOk"
end

local sort_modes = { "order", "self", "name" }
local sort_label = {
	name = "name",
	order = "load order: now → later → trigger",
	self = "self time",
}

-- The phase a plugin loaded in: now, later or trigger. A dependency takes the phase of
-- the plugin that pulled it in. Not loaded yet: its declared load mode.
local phase_rank = { now = 1, later = 2, trigger = 3, dep = 4 }
local function phase(name, seen)
	local st = M.stats.by_name[name]
	if not st then
		return load_label(name)
	end
	local parent = st.via:match("^dep:(.+)$")
	seen = seen or {}
	if parent and not seen[parent] then
		seen[parent] = true
		return phase(parent, seen)
	end
	return st.mode
end

local function sort_plugs(plugs, mode)
	local by = M.stats.by_name
	local ph = {}
	for _, p in ipairs(plugs) do
		ph[p.spec.name] = phase(p.spec.name)
	end
	table.sort(plugs, function(a, b)
		local na, nb = a.spec.name, b.spec.name
		local sa, sb = by[na], by[nb]
		if mode ~= "name" and (sa or sb) and (not sa or not sb) then
			return sa ~= nil -- loaded ones first
		end
		if mode == "order" then
			local ra, rb = phase_rank[ph[na]] or 9, phase_rank[ph[nb]] or 9
			if ra ~= rb then
				return ra < rb
			end
			if sa and sb then
				return sa.seq < sb.seq
			end
		elseif mode == "self" and sa and sb and sa.self_ms ~= sb.self_ms then
			return (sa.self_ms or 0) > (sb.self_ms or 0)
		end
		return na:lower() < nb:lower()
	end)
end

local function yes_no(b)
	return b and { "yes", "DiagnosticOk" } or { "no", "DiagnosticError" }
end

-- Live update status per plugin name, fed by vim.pack's Progress / PackChanged events
-- (see "live updates" below). Kept across report opens, so a report opened after an
-- update still shows what changed; cleared when the next update starts.
---@type table<string, { phase: string, old_rev?: string, new_rev?: string }>
local live_status = {}

local short = function(rev)
	return rev and rev:sub(1, 7) or "-"
end

-- The status cell at the end of an overview row, or nil when there is nothing to say
local function status_chunk(name)
	local s = live_status[name]
	if not s then
		return nil
	end
	if s.phase == "checking" then
		return { "⟳ checking", "DiagnosticWarn" }
	elseif s.phase == "fetched" then
		return { "✓ fetched", "DiagnosticInfo" }
	elseif s.phase == "updating" then
		return { "⟳ updating", "DiagnosticWarn" }
	elseif s.phase == "installing" then
		return { "⟳ installing", "DiagnosticWarn" }
	elseif s.phase == "installed" then
		return { "✓ installed", "DiagnosticOk" }
	elseif s.phase == "updated" then
		if s.old_rev and s.new_rev and s.old_rev ~= s.new_rev then
			return { ("↑ %s→%s"):format(short(s.old_rev), short(s.new_rev)), "DiagnosticOk" }
		end
		return { "✓ updated", "DiagnosticOk" }
	end
end

-- One overview line, single-spaced: <icon> <name> <commit> <load time>ms <loaded by> [status]
local function overview_row(p)
	local st = M.stats.by_name[p.spec.name]
	local chunks = {
		st and { "●", "DiagnosticOk" } or { "○", "Comment" },
		{ " " },
		{ p.spec.name, st and "Identifier" or "Comment" },
		{ " " },
		{ short(p.rev), "PackReportCommit" },
		{ " " },
		{ st and (fmt_ms(st.self_ms) .. "ms") or "-", ms_hl(st and st.self_ms) },
		{ " " },
		{ st and cell(st.via) or load_label(p.spec.name), "PackReportLoadedBy" },
	}
	local status = status_chunk(p.spec.name)
	if status then
		chunks[#chunks + 1] = { "  " }
		chunks[#chunks + 1] = status
	end
	return chunks
end

-- Overview: one row per plugin. Returns the report and the line of the first plugin row.
local function overview_report(plugs, sort)
	local r = new_report()
	local by = M.stats.by_name
	local n, self_sum, now_sum = 0, 0, 0
	for _, st in pairs(by) do
		n = n + 1
		self_sum = self_sum + (st.self_ms or 0)
		if st.mode == "now" then
			now_sum = now_sum + (st.total_ms or 0) -- deps included: they load for it
		end
	end
	r:center({ ("Pep plugins (%d)"):format(#plugs), "Title" })
	r:center({
		("Snapshot %s   loaded %d   plugin time %.1fms   now %.1fms   startup %s"):format(
			os.date("%Y-%m-%d %H:%M"),
			n,
			self_sum,
			now_sum,
			vim.g.startup_ms and ("%.1fms"):format(vim.g.startup_ms) or "-"
		),
		"Comment",
	})
	r:center({
		("<CR> open plugin   <Tab> plugin view   h/l cycle   s sort (%s)   q close"):format(sort_label[sort]),
		"Comment",
	})
	r:blank()
	for _, p in ipairs(plugs) do
		r:add(unpack(overview_row(p)))
	end
	-- Top margin, title, snapshot, hint, blank: plugins start on the line after
	return r, margin_y + 5
end

-- One plugin: what vim.pack knows, then how Pep handles it
local function plugin_report(plugs, idx)
	local p = plugs[idx]
	local r = new_report()
	r:center({ "‹ ", "Comment" }, { p.spec.name, "Title" }, { (" ›   %d / %d"):format(idx, #plugs), "Comment" })
	r:center({ "h prev   l next   <Tab> overview   q close", "Comment" })
	r:blank()
	r:add({ "vim.pack", "Special" })
	r:table({ { "Property" }, { "Value" } }, {
		{ "src", { cell(p.spec.src), "String" } },
		{ "version", cell(p.spec.version or "default branch") },
		{ "rev", { cell(p.rev), "String" } },
		{ "active", yes_no(p.active) },
		{ "path", { cell(vim.fn.fnamemodify(p.path, ":~")), "Directory" } },
	})
	r:blank()
	r:add({ "Load", "Special" })
	local st = M.stats.by_name[p.spec.name]
	local init_ms = M.stats.init_ms[p.spec.name]
	if st then
		r:table({ { "Metric" }, { "Value" } }, {
			{
				{ "sequence", "Identifier" },
				("%d of %d"):format(st.seq, #M.stats.order),
			},
			{ { "mode", "Identifier" }, { st.mode, "Special" } },
			{ { "loaded by", "Identifier" }, { cell(st.via), "Type" } },
			{ { "at", "Identifier" }, fmt_ms(st.at) .. " ms after start" },
			{
				{ "init", "Identifier" },
				init_ms and (fmt_ms(init_ms) .. " ms") or "-",
			},
			{ { "deps", "Identifier" }, fmt_ms(st.deps_ms) .. " ms" },
			{ { "packadd", "Identifier" }, fmt_ms(st.packadd_ms) .. " ms" },
			{ { "config", "Identifier" }, fmt_ms(st.config_ms) .. " ms" },
			{ { "after", "Identifier" }, fmt_ms(st.after_ms) .. " ms" },
			{
				{ "self", "Identifier" },
				{ fmt_ms(st.self_ms) .. " ms", ms_hl(st.self_ms) },
			},
			{ { "total", "Identifier" }, fmt_ms(st.total_ms) .. " ms" },
		})
	else
		r:add({ "Not loaded yet.", "Comment" })
		if init_ms then
			r:add({ ("init took %s ms"):format(fmt_ms(init_ms)), "Comment" })
		end
	end
	r:blank()
	r:add({ "Pep", "Special" })
	local pm = M.specs[p.spec.name]
	local rows = {}
	if pm then
		rows[#rows + 1] = {
			{ "state", "Identifier" },
			{
				pm.state,
				pm.state == "failed" and "DiagnosticError" or pm.state == "loaded" and "DiagnosticOk" or "Comment",
			},
		}
		if pm.error then
			rows[#rows + 1] = {
				{ "error", "Identifier" },
				{ cell(pm.error), "DiagnosticError" },
			}
		end
		for _, key in ipairs(pep_keys) do
			local v
			if key == "load" then
				v = load_label(pm.name)
			elseif key == "deps" or key == "cond" then
				v = pm[key]
			else
				v = pm.spec[key]
			end
			-- Empty lists say nothing; leave them out
			if v ~= nil and not (type(v) == "table" and vim.tbl_isempty(v)) then
				rows[#rows + 1] = { { key, "Identifier" }, cell(v) }
			end
		end
	end
	if pm == nil then
		r:add({ "Not in your config (lockfile only).", "Comment" })
	elseif #rows == 0 then
		r:add({ "No stored data.", "Comment" })
	else
		r:table({ { "Field" }, { "Value" } }, rows)
	end
	return r
end

local pack_ns = vim.api.nvim_create_namespace("pack_report")

-- Overview row colors; `default` so a colorscheme or your config can override them
vim.api.nvim_set_hl(0, "PackReportCommit", { default = true, link = "Constant" })
vim.api.nvim_set_hl(0, "PackReportLoadedBy", { default = true, link = "DiagnosticInfo" })

-- Share of the editor width the split layout takes
local split_ratio = 0.5

---@param layout? "float"|"split"
local function send_to_scratch(layout)
	layout = layout == "split" and "split" or "float"
	if pack_win and pack_win:valid() then
		local same = pack_layout == layout
		pack_win:close()
		pack_win = nil
		-- Same layout again toggles it off; the other layout swaps the window over
		if same then
			return
		end
	end
	local plugs = vim.pack.get(nil, { info = false })
	if #plugs == 0 then
		return vim.notify("vim.pack has no plugins", vim.log.levels.INFO)
	end
	local state = { view = "overview", idx = 1, sort = "order" }
	sort_plugs(plugs, state.sort)

	-- One width for every view, so the float does not resize as you cycle
	local overview, first_row = overview_report(plugs, state.sort)
	state.overview_cursor = first_row
	local widest = overview:width()
	for i = 1, #plugs do
		widest = math.max(widest, plugin_report(plugs, i):width())
	end
	local width = math.min(math.max(widest + 2 * margin_x, 40), vim.o.columns - 4)
	if layout == "split" then
		-- The split is a fixed share of the editor; wider content scrolls sideways
		width = math.floor(vim.o.columns * split_ratio)
	end
	local inner = math.max(width - 2 * margin_x, 1)

	local buf = vim.api.nvim_create_buf(false, true)
	vim.bo[buf].filetype = "packreport"

	local function draw()
		local rep = state.view == "overview" and overview or plugin_report(plugs, state.idx)
		local text, hls = rep:render(inner)
		vim.bo[buf].modifiable = true
		vim.api.nvim_buf_set_lines(buf, 0, -1, false, text)
		vim.bo[buf].modifiable = false
		vim.api.nvim_buf_clear_namespace(buf, pack_ns, 0, -1)
		for _, h in ipairs(hls) do
			vim.api.nvim_buf_set_extmark(buf, pack_ns, h[1], h[2], { end_col = h[3], hl_group = h[4] })
		end
		if pack_win and pack_win:valid() then
			local cursor = state.view == "overview" and { state.overview_cursor, 0 } or { margin_y + 1, 0 }
			cursor[1] = math.min(cursor[1], #text)
			vim.api.nvim_win_set_cursor(pack_win.win, cursor)
			vim.api.nvim_win_call(pack_win.win, function()
				-- Start at the top so the title and the table's top rule stay in view
				vim.fn.winrestview({ topline = 1, leftcol = 0 })
			end)
		end
	end

	local function show_plugin(idx)
		if state.view == "overview" then
			state.overview_cursor = vim.api.nvim_win_get_cursor(pack_win.win)[1]
		end
		state.view = "plugin"
		state.idx = (idx - 1) % #plugs + 1
		draw()
	end

	local function show_overview()
		state.view = "overview"
		state.overview_cursor = first_row + state.idx - 1
		draw()
	end

	-- The plugin under the cursor in the overview, if it is on a plugin row
	local function plugin_at_cursor()
		local i = vim.api.nvim_win_get_cursor(pack_win.win)[1] - first_row + 1
		return (i >= 1 and i <= #plugs) and i or nil
	end

	-- Hand the report to the live-update handlers
	live_report = {
		buf = buf,
		plugs = plugs,
		state = state,
		first_row = first_row,
		inner = inner,
		row_of = {},
		draw = draw,
		-- Rebuild the cached overview from the current plugs / live_status
		rebuild = function()
			overview = overview_report(plugs, state.sort)
			return overview
		end,
	}
	local function index_rows()
		live_report.row_of = {}
		for i, p in ipairs(plugs) do
			live_report.row_of[p.spec.name] = i
		end
	end
	index_rows()
	vim.api.nvim_create_autocmd("BufWipeout", {
		buffer = buf,
		once = true,
		callback = function()
			if live_report and live_report.buf == buf then
				live_report = nil
			end
		end,
	})

	draw()
	local snacks = package.loaded["snacks"]
	if not snacks then
		return
	end

	local title = " Pep.nvim / vim.pack "
	local placement = layout == "split"
			and {
				position = "right",
				width = split_ratio,
				-- Splits have no border title, so the title goes in the winbar
				wo = { winbar = "%#Title#%=" .. title .. "%=", winfixwidth = true },
			}
		-- Set explicitly: snacks' "scratch" style only exists once snacks.scratch is
		-- required, otherwise the float silently gets no border, title or footer
		or {
			position = "float",
			border = "rounded",
			title = title,
			title_pos = "center",
			footer = " <CR> open  <Tab> view  h/l cycle  s sort  q close ",
			footer_pos = "center",
			width = width,
			height = 0.85,
			backdrop = false,
			wo = { winhighlight = "NormalFloat:Normal,FloatBorder:FloatBorder,FloatTitle:FloatTitle" },
		}

	pack_layout = layout
	pack_win = snacks.win(vim.tbl_deep_extend("force", {
		buf = buf,
		bo = {
			buftype = "nofile",
			bufhidden = "wipe",
			buflisted = false,
			modifiable = false,
		},
		wo = {
			number = false,
			relativenumber = false,
			signcolumn = "no",
			foldcolumn = "0",
			statuscolumn = "",
			spell = false,
			wrap = false,
			conceallevel = 0,
			cursorline = true,
		},
		keys = {
			q = "close",
			h = function()
				if state.view == "plugin" then
					show_plugin(state.idx - 1)
				else
					show_plugin(plugin_at_cursor() or #plugs)
				end
			end,
			l = function()
				if state.view == "plugin" then
					show_plugin(state.idx + 1)
				else
					show_plugin(plugin_at_cursor() or 1)
				end
			end,
			["<CR>"] = function()
				if state.view == "overview" then
					local i = plugin_at_cursor()
					if i then
						show_plugin(i)
					end
				end
			end,
			["<Tab>"] = function()
				if state.view == "overview" then
					show_plugin(plugin_at_cursor() or state.idx)
				else
					show_overview()
				end
			end,
			s = function()
				local i = 1
				for k, m in ipairs(sort_modes) do
					if m == state.sort then
						i = k % #sort_modes + 1
					end
				end
				state.sort = sort_modes[i]
				sort_plugs(plugs, state.sort)
				index_rows()
				overview = overview_report(plugs, state.sort)
				if state.view == "overview" then
					state.overview_cursor = first_row
					draw()
				end
			end,
			["<BS>"] = function()
				if state.view == "plugin" then
					show_overview()
				end
			end,
		},
	}, placement))
	vim.api.nvim_win_set_cursor(pack_win.win, { first_row, 0 })
	vim.api.nvim_win_call(pack_win.win, function()
		vim.fn.winrestview({ topline = 1, leftcol = 0 })
	end)
end

vim.api.nvim_create_user_command("PackReport", function(o)
	send_to_scratch(o.args ~= "" and o.args or nil)
end, {
	nargs = "?",
	complete = function()
		return { "float", "split" }
	end,
	desc = "Show vim.pack / Pep plugin report (float, or split on the right)",
})
vim.api.nvim_create_user_command("PackReportSplit", function()
	send_to_scratch("split")
end, { desc = "Show vim.pack / Pep plugin report in a right split" })
-- Pep / vim.pack report
vim.keymap.set("n", "<leader>pP", function()
	send_to_scratch("float")
end, { desc = "Print Plugin vim.pack" })
vim.keymap.set("n", "<leader>pV", function()
	send_to_scratch("split")
end, { desc = "Print Plugin vim.pack (split)" })

-- ── vim.pack report: live updates ──────────────────────────
-- Rows change as vim.pack works, from two sources:
--   Progress (source "vim.pack")  one message as each plugin finishes a step, the text
--     "<action> (n/N) - <name>"; the run's first and last messages name no plugin.
--     vim.pack runs inside vim.wait and redraws after each message, so edits show at once.
--   PackChangedPre / PackChanged  fired for every plugin at once, before and after the
--     apply / install step: used to mark rows queued, and to read the old and new rev.
-- Only the changed lines are rewritten, so the cursor and scroll stay where they are.
-- The Progress text is not an API: if vim.pack rewords it, rows just stop updating.

-- Rewrite the overview lines of `names` (every plugin when nil) in the open report
local function live_redraw(names)
	local R = live_report
	if not (R and vim.api.nvim_buf_is_valid(R.buf)) then
		return
	end
	local overview = R.rebuild()
	if R.state.view ~= "overview" then
		-- The plugin view shows the rev: redraw it when its plugin changed
		local cur = R.plugs[R.state.idx]
		if cur and (not names or vim.tbl_contains(names, cur.spec.name)) then
			R.draw()
		end
		return
	end
	local text, hls = overview:render(R.inner)
	local rows = {}
	for _, name in ipairs(names or vim.tbl_keys(R.row_of)) do
		local i = R.row_of[name]
		if i then
			rows[R.first_row + i - 2] = true -- 0-based buffer row
		end
	end
	vim.bo[R.buf].modifiable = true
	for row in pairs(rows) do
		vim.api.nvim_buf_set_lines(R.buf, row, row + 1, false, { text[row + 1] })
		vim.api.nvim_buf_clear_namespace(R.buf, pack_ns, row, row + 1)
	end
	vim.bo[R.buf].modifiable = false
	for _, h in ipairs(hls) do
		if rows[h[1]] then
			vim.api.nvim_buf_set_extmark(R.buf, pack_ns, h[1], h[2], { end_col = h[3], hl_group = h[4] })
		end
	end
end

-- The rev vim.pack has for `name`, or nil
local function pack_rev(name)
	local ok, res = pcall(vim.pack.get, { name }, { info = false })
	return ok and res[1] and res[1].rev or nil
end

-- Keep the open report's copy of `name` at its current rev
local function live_sync_rev(name, rev)
	local R = live_report
	local i = R and R.row_of[name]
	if i and rev then
		R.plugs[i].rev = rev
	end
end

local live_group = vim.api.nvim_create_augroup("core-pack-report-live", { clear = true })

vim.api.nvim_create_autocmd("Progress", {
	group = live_group,
	pattern = "vim.pack",
	callback = function(ev)
		local d = ev.data or {}
		local text = type(d.text) == "table" and table.concat(d.text) or tostring(d.text or "")
		local action, name = text:match("^(.-) %(%d+/%d+%) %- (.+)$")
		action = action or text:match("^(.-) %(%d+/%d+%)$") or ""
		local fetching = action:find("updates") and not action:find("^Applying")
		if name then
			local s = live_status[name] or {}
			live_status[name] = s
			if fetching then
				s.phase = "fetched"
			elseif action:find("^Applying") then
				s.phase = "updated"
			elseif action:find("^Installing") then
				s.phase = "installed"
			end
			live_redraw({ name })
		elseif fetching and d.status == "running" then
			-- A new check starts: forget the last run and mark every plugin as checking.
			-- vim.pack.update() may cover only some; the rest are cleared when it ends.
			live_status = {}
			for _, p in ipairs(vim.pack.get(nil, { info = false })) do
				live_status[p.spec.name] = { phase = "checking" }
			end
			live_redraw()
		elseif fetching and d.status == "success" then
			for n, s in pairs(live_status) do
				if s.phase == "checking" then
					live_status[n] = nil
				end
			end
			live_redraw()
		end
	end,
})

vim.api.nvim_create_autocmd("PackChangedPre", {
	group = live_group,
	callback = function(ev)
		local kind, name = ev.data.kind, ev.data.spec.name
		if kind == "update" then
			local s = live_status[name] or {}
			s.phase, s.old_rev = "updating", pack_rev(name)
			live_status[name] = s
		elseif kind == "install" then
			live_status[name] = { phase = "installing" }
		else
			return
		end
		live_redraw({ name })
	end,
})

vim.api.nvim_create_autocmd("PackChanged", {
	group = live_group,
	callback = function(ev)
		local kind, name = ev.data.kind, ev.data.spec.name
		if kind ~= "update" and kind ~= "install" then
			return
		end
		local rev = pack_rev(name)
		local s = live_status[name] or {}
		s.phase, s.new_rev = kind == "update" and "updated" or "installed", rev
		live_status[name] = s
		live_sync_rev(name, rev)
		live_redraw({ name })
	end,
})

---@class pack.SetupOpts
---@field spec? string|table[]               folder under lua/ (default "plugins"), an absolute path, or a list of specs
---@field recursive? boolean                 also read subfolders of `spec`
---@field confirm? boolean                  ask before installing missing plugins (default true)
---@field colorscheme? string|fun():string?  active scheme: the plugin shipping colors/<name> loads first
---@field on_error? fun(errors: string[])    spec read errors (default: vim.notify)

---@type pack.SetupOpts
local defaults = { spec = "plugins", recursive = false, confirm = true }
local did_setup = false

---@param errors string[]
---@param on_error? fun(errors: string[])
local function report_errors(errors, on_error)
	if #errors == 0 then
		return
	end
	if on_error then
		on_error(errors)
	else
		vim.notify(
			"Errors reading plugin specs:\n" .. table.concat(errors, "\n"),
			vim.log.levels.ERROR,
			{ title = "Pack" }
		)
	end
end

--- Read the specs without loading anything.
---@param opts? pack.SetupOpts
---@return table[] specs, string[] errors
M.init = function(opts)
	opts = vim.tbl_extend("force", defaults, opts or {})
	if type(opts.spec) == "table" then
		return opts.spec, {}
	end
	return read_specs(opts.spec, { recursive = opts.recursive })
end

--- Install and load `specs` (read from opts.spec when nil).
---@param specs? table[]
---@param opts? pack.SetupOpts
M.load = function(specs, opts)
	opts = vim.tbl_extend("force", defaults, opts or {})
	if specs == nil then
		local errors
		specs, errors = M.init(opts)
		report_errors(errors, opts.on_error)
	end
	local scheme = opts.colorscheme
	if type(scheme) == "function" then
		scheme = scheme()
	end

	local plugins = build_plugins(specs)
	setup_build_hook()
	install_plugins(plugins, type(scheme) == "string" and scheme or nil, opts.confirm)
end

--- Read the specs and load them. Runs once; later calls do nothing.
---@param opts? pack.SetupOpts
M.setup = function(opts)
	if did_setup then
		return
	end
	did_setup = true
	M.load(nil, opts)
end

local function readonly(t)
	return setmetatable({}, {
		__index = t,
		__newindex = function()
			error("core.pack state is read-only", 2)
		end,
		__pairs = function()
			return pairs(t)
		end, -- LuaJIT ignores __pairs; use vim.tbl_keys(t) or index directly
	})
end

function M.all()
	return M.specs
end -- all specs
function M.get(name)
	return M.specs[name]
end -- single plugin lookup

function M.is_loaded(name)
	return M.loaded[name] == true
end -- single plugin loaded check

function M.loaded_plugins()
	local out = {}
	local count = 0
	for name, loaded in pairs(M.loaded) do
		if loaded == true then
			out[#out + 1] = name
			count = #out
		end
	end
	return out, count
end -- all plugins loaded check

---@alias pack.Filter pack.LoadMode|pack.LoadMode[]|fun(p: pack.Plugin): boolean

---@class pack.FilterOpts
---@field all? boolean        include plugins with enabled = false or cond = false (default false)
---@field sort? "name"|"seq"  by name (default), or by load order (not-yet-loaded plugins last, by name)

--- Plugins matching a load mode, a list of modes, or a predicate.
--- The returned list is new, but the plugin objects in it are the live ones: read, don't write.
---   pack.filter("now")
---   pack.filter({ "later", "trigger" }, { sort = "seq" })
---   pack.filter(function(p) return #p.triggers.ft > 0 end)
---@param by pack.Filter
---@param opts? pack.FilterOpts
---@return pack.Plugin[] plugins, integer count
function M.filter(by, opts)
	opts = opts or {}
	local match
	if type(by) == "function" then
		match = by
	else
		local modes = {}
		for _, m in ipairs(type(by) == "table" and by or { by }) do
			modes[m] = true
		end
		match = function(p)
			return modes[p.load] == true
		end
	end

	local out = {}
	for _, p in pairs(M.specs) do
		if (opts.all or (p.enabled and p.cond)) and match(p) then
			out[#out + 1] = p
		end
	end

	if opts.sort == "seq" then
		table.sort(out, function(a, b)
			local sa, sb = a.stat and a.stat.seq, b.stat and b.stat.seq
			if sa and sb then
				return sa < sb
			elseif sa or sb then
				return sa ~= nil
			end
			return a.name < b.name
		end)
	else
		table.sort(out, function(a, b)
			return a.name < b.name
		end)
	end
	return out, #out
end

function M.get_startup_time()
	return vim.g.startup_ms
end

--- PLUGIN names grouped by load mode: { now = {...}, later = {...}, trigger = {...}, dep = {...} }.
---@param opts? pack.FilterOpts
---@return table<pack.LoadMode, string[]>
function M.by_mode(opts)
	local groups = { now = {}, later = {}, trigger = {}, dep = {} }
	for _, p in
		ipairs(M.filter(function()
			return true
		end, opts))
	do
		local g = groups[p.load]
		if g then
			g[#g + 1] = p.name
		end
	end
	return groups
end

--- Read-only window onto the state. `count` and `loaded_count` are computed on every read,
--- so they are never stale (specs fill in during setup, `loaded` grows as plugins load).
---   pack.view.specs[name]   pack.view.loaded[name]   pack.view.stats.by_name[name]
---   pack.view.count         number of plugins with a spec (enabled or not)
---   pack.view.loaded_count  number of plugins loaded so far
local view_fields = {
	specs = readonly(M.specs),
	loaded = readonly(M.loaded),
	stats = readonly(M.stats),
}
local view_computed = {
	count = function()
		local n = 0
		for _ in pairs(M.specs) do
			n = n + 1
		end
		return n
	end,
	loaded_count = function()
		return select(2, M.loaded_plugins())
	end,
}
---@type { specs: table<string, pack.Plugin>, loaded: table<string, boolean>, stats: table, count: integer, loaded_count: integer }
M.view = setmetatable({}, {
	__index = function(_, k)
		local f = view_computed[k]
		if f then
			return f()
		end
		return view_fields[k]
	end,
	__newindex = function()
		error("core.pack view is read-only", 2)
	end,
})

return M
