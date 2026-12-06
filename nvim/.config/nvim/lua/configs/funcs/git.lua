local M = {}
local root_markers = { ".git", "Makefile", "package.json", "Cargo.toml" }

M.get_path_root = function(path)
	if path == "" then
		return
	end

	local is_cur = path == vim.api.nvim_buf_get_name(0)
	if is_cur and vim.b.path_root then
		return vim.b.path_root
	end

	local root = vim.fs.root(path, root_markers)
	if not root then
		return nil
	end
	if is_cur then
		vim.b.path_root = root
	end
	return root
end

M.git_cmd = function(root, ...)
	local job = vim.system({ "git", "-C", root, ... }, { text = true }):wait()

	if job.code ~= 0 then
		return nil, job.stderr
	end
	return vim.trim(job.stdout)
end

M.is_git_repo = function(dir)
	dir = dir or vim.uv.cwd()
	return vim.fs.find(".git", { path = dir, upward = true })[1] ~= nil
end

--- `.git` is a directory in normal repos and a "gitdir: <path>" file in worktrees/submodules
--- @param root string
--- @return string|nil
local function git_dir_of(root)
	local dot_git = root .. "/.git"
	if vim.fn.isdirectory(dot_git) == 1 then
		return dot_git
	end
	local f = io.open(dot_git, "r")
	if not f then
		return nil
	end
	local dir = (f:read("*l") or ""):match("^gitdir: (.+)$")
	f:close()
	if not dir then
		return nil
	end
	if not dir:match("^/") then
		dir = root .. "/" .. dir
	end
	return vim.fs.normalize(dir)
end

--- @param out string `git status --porcelain=v2 --branch` output
--- @return table
local function parse_git_state(out)
	local state = {}
	for _, line in
		ipairs(vim.split(out, "\n", { plain = true, trimempty = true }))
	do
		local key, value = line:match("^# branch%.(%S+)%s+(.+)$")
		if key then
			state[key] = value
		end
	end
	if state.ab then
		local ahead, behind = state.ab:match("^%+(%d+)%s+%-(%d+)$")
		state.ahead = tonumber(ahead)
		state.behind = tonumber(behind)
	end
	return state
end

--- Re-read a repo's state in the background, then redraw the statusline
--- @param root string
function M.refresh_git_state(root)
	local entry = Config.state_cache[root]
	if not entry then
		return
	end
	if entry.pending then
		entry.dirty = true -- something changed mid-flight; run again when it finishes
		return
	end
	entry.pending = true
	vim.system({
		"git",
		"-C",
		root,
		"status",
		"--porcelain=v2",
		"--branch",
		"--untracked-files=no",
	}, { text = true }, function(job)
		vim.schedule(function()
			entry.pending = false
			entry.state = job.code == 0 and parse_git_state(job.stdout) or nil
			vim.cmd("redrawstatus")
			if entry.dirty then
				entry.dirty = false
				M.refresh_git_state(root)
			end
		end)
	end)
end

function M.schedule_refresh(root, ms)
	local entry = Config.state_cache[root]
	if not entry then
		return
	end
	if not entry.debounced then
		entry.debounced = require("configs.funcs.editor").debounce(function()
			M.refresh_git_state(root)
		end, ms or 300)
	end
	entry.debounced()
end

function M.refresh_git_state_old(root)
	local entry = Config.state_cache[root]
	if not entry or entry.pending then
		return
	end
	entry.pending = true
	local cmd = {
		"git",
		"-C",
		root,
		"status",
		"--porcelain=v2",
		"--branch",
		"--untracked-files=no",
	}
	vim.system(cmd, { text = true }, function(job)
		vim.schedule(function()
			entry.pending = false
			entry.state = job.code == 0 and parse_git_state(job.stdout) or nil
			vim.cmd("redrawstatus")
		end)
	end)
end

-- Git replaces HEAD via a rename of HEAD.lock, so watch the directory, not the file
local function watch_head(root)
	local git_dir = git_dir_of(root)
	local watcher = git_dir and vim.uv.new_fs_event()
	if not watcher then
		return
	end
	watcher:start(git_dir or "", {}, function(err, filename)
		if err or filename ~= "HEAD" then
			return
		end
		vim.schedule(function()
			M.refresh_git_state(root)
		end)
	end)
	Config.state_cache[root].watcher = watcher
end

--- Cached state of the repo at `root` (branch, upstream, ahead/behind). Returns nil until
--- the first background read finishes, or when git fails.
--- @param root string|nil
--- @return table|nil
M.get_git_state = function(root)
	if not root then
		return nil
	end
	local entry = Config.state_cache[root]
	if entry then
		return entry.state
	end
	Config.state_cache[root] = {}
	watch_head(root)
	M.refresh_git_state(root)
	return nil
end

-- get the name of the remote repository
M.get_git_remotes = function(root)
	if not root then
		return nil
	end
	if Config.remote_cache[root] then
		return Config.remote_cache[root]
	end

	local out = M.git_cmd(root, "remote")
	if not out then
		return nil
	end

	local remotes = vim.split(out, "\n", { plain = true, trimempty = true })

	Config.remote_cache[root] = remotes
	return remotes
end

return M
