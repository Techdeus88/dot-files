local M = {}
local root_markers = { ".git", "Makefile", "package.json", "Cargo.toml" }

-- Path -> project root, or false for a file outside any project. The statusline asks
-- on every redraw, and a miss walks every parent directory.
---@type table<string, string|false>
local path_roots = {}

-- A root can only appear or vanish when something writes to disk
vim.api.nvim_create_autocmd(
	{ "FocusGained", "BufWritePost", "TermLeave", "ShellCmdPost", "DirChanged" },
	{
		group = vim.api.nvim_create_augroup(
			"UserConfigPathRoots",
			{ clear = true }
		),
		callback = function()
			path_roots = {}
		end,
	}
)

M.get_path_root = function(path)
	if path == "" then
		return
	end
	local root = path_roots[path]
	if root == nil then
		root = vim.fs.root(path, root_markers) or false
		path_roots[path] = root
	end
	return root or nil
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

--- Check if git is available
---@return boolean
function M.is_available()
	return vim.fn.executable("git") == 1
end

--- Check if current directory is a git repository
---@param path string|nil Path to check (default: current directory)
---@return boolean
function M.is_repo(path)
	-- Neovim 0.11+ optimized vim.validate() - true = optional parameter
	vim.validate({ path = { path, "string", true } })

	if not M.is_available() then
		return false
	end

	path = path or vim.fn.getcwd()
	local git_dir = path .. "/.git"

	return vim.fn.isdirectory(git_dir) == 1 or vim.fn.filereadable(git_dir) == 1
end

--- Get git root directory
---@param path string|nil Starting path (default: current directory)
---@return string|nil Git root path
function M.get_root(path)
	vim.validate({ path = { path, "string", true } })

	if not M.is_available() then
		return nil
	end

	-- PERFORMANCE: Native git command is faster than custom path walking
	local output, exit_code = M.exec(
		{ "rev-parse", "--show-toplevel" },
		{ cwd = path }
	)
	return exit_code == 0 and output or nil
end

--- Execute git command
---@param cmd table Git command arguments
---@param opts table|nil Options (cwd, timeout, etc.)
---@return string|nil output, integer exit_code
function M.exec(cmd, opts)
	vim.validate({
		cmd = { cmd, "table" },
		opts = { opts, "table", true },
	})

	if not M.is_available() then
		return nil, 1
	end

	opts = opts or {}
	local full_cmd = { "git" }
	vim.list_extend(full_cmd, cmd)

	-- PERFORMANCE: Native vim.system() is 30-50% faster than vim.fn.system()
	-- Neovim 0.10+ API with better error handling and async capability
	local result = vim.system(full_cmd, {
		cwd = opts.cwd,
		timeout = opts.timeout or 10000, -- 10s timeout
		text = true,
	}):wait()

	if result.code == 0 then
		return vim.trim(result.stdout or ""), result.code
	else
		return nil, result.code
	end
end

--- Get current branch name
---@param path string|nil Repository path
---@return string|nil Branch name
function M.get_branch(path)
	vim.validate({ path = { path, "string", true } })

	-- PERFORMANCE: Eliminate directory changes - use cwd parameter directly
	local branch, exit_code = M.exec(
		{ "branch", "--show-current" },
		{ cwd = path }
	)
	return exit_code == 0 and branch or nil
end

--- Get git status (short format)
---@param path string|nil Repository path
---@return table|nil Status information
function M.get_status(path)
	vim.validate({ path = { path, "string", true } })

	-- PERFORMANCE: Eliminate directory changes - use cwd parameter
	local output, exit_code = M.exec(
		{ "status", "--porcelain" },
		{ cwd = path }
	)

	if exit_code ~= 0 then
		return nil
	end

	local status = {
		added = 0,
		modified = 0,
		deleted = 0,
		renamed = 0,
		untracked = 0,
		total = 0,
		files = {},
	}

	if output and output ~= "" then
		for line in output:gmatch("[^\r\n]+") do
			local index_status = line:sub(1, 1)
			local worktree_status = line:sub(2, 2)
			local filename = line:sub(4)

			local file_status = {
				filename = filename,
				index = index_status,
				worktree = worktree_status,
			}

			table.insert(status.files, file_status)
			status.total = status.total + 1

			-- Count by type
			if index_status == "A" or worktree_status == "A" then
				status.added = status.added + 1
			elseif index_status == "M" or worktree_status == "M" then
				status.modified = status.modified + 1
			elseif index_status == "D" or worktree_status == "D" then
				status.deleted = status.deleted + 1
			elseif index_status == "R" or worktree_status == "R" then
				status.renamed = status.renamed + 1
			elseif index_status == "?" then
				status.untracked = status.untracked + 1
			end
		end
	end

	return status
end

--- Get recent commits
---@param count integer|nil Number of commits (default: 10)
---@param path string|nil Repository path
---@return table|nil List of commits
function M.get_commits(count, path)
	vim.validate({
		count = { count, "number", true },
		path = { path, "string", true },
	})

	count = count or 10

	-- PERFORMANCE: Eliminate directory changes - use cwd parameter
	local output, exit_code = M.exec({
		"log",
		"--oneline",
		"--max-count=" .. count,
		"--pretty=format:%h|%an|%ar|%s",
	}, { cwd = path })

	if exit_code ~= 0 or not output then
		return nil
	end

	local commits = {}
	for line in output:gmatch("[^\r\n]+") do
		local hash, author, date, message =
			line:match("([^|]+)|([^|]+)|([^|]+)|(.+)")
		if hash then
			table.insert(commits, {
				hash = hash,
				author = author,
				date = date,
				message = message,
			})
		end
	end

	return commits
end

--- Get git configuration value
---@param key string Configuration key
---@param path string|nil Repository path
---@return string|nil Configuration value
function M.get_config(key, path)
	vim.validate({
		key = { key, "string" },
		path = { path, "string", true },
	})

	-- PERFORMANCE: Eliminate directory changes - use cwd parameter
	local output, exit_code = M.exec({ "config", "--get", key }, { cwd = path })
	return exit_code == 0 and output or nil
end

--- Get current user info
---@param path string|nil Repository path
---@return table|nil User information
function M.get_user_info(path)
	vim.validate({ path = { path, "string", true } })

	local name = M.get_config("user.name", path)
	local email = M.get_config("user.email", path)

	if name or email then
		return {
			name = name,
			email = email,
		}
	end

	return nil
end

--- Get repository information summary
---@param path string|nil Repository path
---@return table|nil Repository info
function M.get_repo_info(path)
	vim.validate({ path = { path, "string", true } })

	if not M.is_repo(path) then
		return nil
	end

	local root = M.get_root(path)
	local branch = M.get_branch(path)
	local status = M.get_status(path)
	local user = M.get_user_info(path)
	local commits = M.get_commits(5, path)

	return {
		root = root,
		branch = branch,
		status = status,
		user = user,
		recent_commits = commits,
		is_clean = status and status.total == 0,
	}
end

--- Pretty print git repository information
---@param path string|nil Repository path
function M.print_git_info(path)
	vim.validate({ path = { path, "string", true } })

	-- PERFORMANCE: Load icons once per function call
	local icons = require("configs.icons")

	if not M.is_available() then
		print(icons.main.error .. " Git is not available")
		return
	end

	if not M.is_repo(path) then
		print(icons.main.error .. " Not a git repository")
		return
	end

	local info = M.get_repo_info(path)
	if not info then
		print(icons.main.error .. " Could not get repository information")
		return
	end

	print(icons.main.sync .. " Git Repository Information:")
	print("  Root: " .. (info.root or "Unknown"))
	print("  Branch: " .. (info.branch or "Unknown"))

	if info.user then
		print(
			"  User: "
				.. (info.user.name or "Unknown")
				.. " <"
				.. (info.user.email or "Unknown")
				.. ">"
		)
	end

	if info.status then
		print("  Status: " .. (info.is_clean and "Clean" or "Modified"))
		if not info.is_clean then
			print("    Added: " .. info.status.added)
			print("    Modified: " .. info.status.modified)
			print("    Deleted: " .. info.status.deleted)
			print("    Untracked: " .. info.status.untracked)
		end
	end

	if info.recent_commits and #info.recent_commits > 0 then
		print("  Recent Commits:")
		for i, commit in ipairs(info.recent_commits) do
			if i <= 3 then -- Show only first 3
				print(
					string.format(
						"    %s - %s (%s)",
						commit.hash,
						commit.message,
						commit.author
					)
				)
			end
		end
	end
end

return M
