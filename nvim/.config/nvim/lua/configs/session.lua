-- One session file per directory, keyed on the directory nvim is in. The
-- layout is written with `:mksession!` on the way out and read back with
-- `:source` on the way in, so a project reopens with the windows, tabs,
-- buffers, folds and cursor positions it was closed with.
local M = {}

local api = vim.api
local dir = vim.fn.stdpath("state") .. "/sessions"

if not vim.uv.fs_stat(dir) then
	vim.fn.mkdir(dir, "p")
end

-- buffers: every buffer the project had open, not just the ones on screen.
-- curdir: the directory the session belongs to. folds: which lines were left
-- closed up. tabpages, winsize, winpos: the layout itself.
-- vim.opt.sessionoptions = "buffers,curdir,folds,tabpages,winsize,winpos"
vim.opt.sessionoptions =
	"buffers,curdir,folds,help,tabpages,winsize,winpos,terminal,localoptions"
---A path as a file name: slashes encoded last, so the file still sorts and
---reads like the directory it is for. The path is resolved first, because macOS
---reports /tmp/foo as /private/tmp/foo once nvim has it open, and a session
---written under one spelling has to be found under the other.
---@param path string
---@return string
local function key(path)
	return vim.fs.normalize(vim.uv.fs_realpath(path) or path)
end

---@param path string
---@return string
function M.file_for(path)
	return dir .. "/" .. vim.uri.encode(key(path)):gsub("/", "%%2F") .. ".vim"
end

-- The directory the session belongs to: the one nvim started in, then the one
-- a load switched to. Not the live cwd: mini.misc's auto_root moves that to
-- the nearest package.json or .git on every BufEnter, so a monorepo opened at
-- its top (frontend/ and backend/ each with a package.json) would save under
-- whichever subdirectory was entered last, and never under the top.
local root = vim.fs.normalize(vim.fn.getcwd())

---The directory the session belongs to.
---@return string
function M.cwd()
	return root
end

---The directory a session file is for: file_for, read backwards.
---@param file string
---@return string
local function dir_for(file)
	local name = vim.fs.basename(file):gsub("%.vim$", "")
	return vim.uri.decode((name:gsub("%%2F", "/")))
end

-- Names given with `:Session name`, keyed on the session's directory, in one
-- file beside the sessions. Not in the session files: the picker would have to
-- read every one of them for its name, and a name can be given before the
-- directory has a session to put it in.
local names_file = dir .. "/names.json"

---@return table<string, string> directory → name
local function read_names()
	local f = io.open(names_file, "r")
	if not f then
		return {}
	end
	local text = f:read("*a")
	f:close()
	local ok, names = pcall(vim.json.decode, text)
	return ok and type(names) == "table" and names or {}
end

---@param names table<string, string>
local function write_names(names)
	local tmp = names_file .. ".tmp"
	local f = assert(io.open(tmp, "w"))
	f:write(vim.json.encode(names))
	f:close()
	assert(vim.uv.fs_rename(tmp, names_file))
end

---The name given to a directory's session, or nil when it has none.
---@param target string
---@return string|nil
function M.name(target)
	return read_names()[key(target)]
end

---Name a directory's session; nil or "" takes the name off. Names are unique,
---since `:Session <name>` restores by name.
---@param target string
---@param name string|nil
---@return boolean ok
---@return string|nil reason
function M.rename(target, name)
	local names = read_names()
	local path = key(target)
	name = vim.trim(name or "")
	if name == "" then
		names[path] = nil
	else
		for other, taken in pairs(names) do
			if taken == name and other ~= path then
				return false,
					("%q already names %s"):format(
						name,
						vim.fn.fnamemodify(other, ":~")
					)
			end
		end
		names[path] = name
	end
	write_names(names)
	return true
end

---The directory whose session has this name, or nil.
---@param name string
---@return string|nil
local function dir_named(name)
	for path, taken in pairs(read_names()) do
		if taken == name then
			return path
		end
	end
end

---@class session.Current
---@field dir string the directory the session belongs to
---@field file string the session file
---@field name string the name given with `:Session name`, else the directory's last component

---The session this nvim last loaded or saved, or nil when there is none: nothing
---restored or written yet, a session file from outside this directory of
---sessions, or one deleted since. Read from v:this_session, which mksession
---sets to the `.tmp` name `write` renames from, so that suffix comes off.
---@return session.Current|nil
function M.current()
	local file = (vim.v.this_session:gsub("%.tmp$", ""))
	if
		file == ""
		or vim.fs.normalize(vim.fs.dirname(file)) ~= vim.fs.normalize(dir)
		or vim.fn.filereadable(file) == 0
	then
		return nil
	end
	local target = dir_for(file)
	return {
		dir = target,
		file = file,
		name = M.name(target) or vim.fn.fnamemodify(target, ":t"),
	}
end

---Whether any loaded buffer is a real file. Only `buftype == ""` counts: the
---dashboard and other scratch buffers have names too, and a session saved
---from them alone restores an empty layout over the dashboard.
local function has_buffers()
	for _, buf in ipairs(api.nvim_list_bufs()) do
		if
			api.nvim_buf_is_loaded(buf)
			and vim.bo[buf].buftype == ""
			and api.nvim_buf_get_name(buf) ~= ""
		then
			return true
		end
	end
	return false
end

---Drop buffers named after a file that was never written: a scratch name from
---a format check, not a document. mksession saves them, so a load that keeps
---them opens an empty tab for the name on every later nvim in the directory.
local function drop_phantoms()
	for _, buf in ipairs(api.nvim_list_bufs()) do
		local name = api.nvim_buf_is_valid(buf) and api.nvim_buf_get_name(buf)
			or ""
		if
			name ~= ""
			and vim.bo[buf].buftype == ""
			and not vim.bo[buf].modified
			and vim.uv.fs_stat(name) == nil
		then
			api.nvim_buf_delete(buf, {})
		end
	end
end

---@class session.Tab
---@field name string the tab's `t:tabname`, "" when it has none
---@field files? string[] the files its tabline lists, nil without the tabline

---What mksession leaves out of each tab page, in tab order: its name, a
---tab-local variable, and the files the tabline lists for it, which the tabline
---keeps in its own table. Paths, not numbers: buffer and tab page numbers
---differ in the nvim that loads the session.
---@return session.Tab[]
local function tabs_state()
	local list = Config.ui and Config.ui.tab_files
	local tabs = {}
	for i, tab in ipairs(api.nvim_list_tabpages()) do
		local files
		if list then
			files = {}
			for _, buf in ipairs(list(tab)) do
				files[#files + 1] = api.nvim_buf_get_name(buf)
			end
		end
		tabs[i] = { name = vim.t[tab].tabname or "", files = files }
	end
	return tabs
end

---Put the tab state in the session file, just before its SessionLoadPost: by
---then every tab page is laid out, and the tabline, which reads the lists on
---SessionLoadPost, has them to read.
---@param file string
local function add_tabs(file)
	local f = assert(io.open(file, "rb"))
	local text = f:read("*a")
	f:close()
	local line = ("lua require('configs.session').restore_tabs(vim.json.decode(%q))"):format(
		vim.json.encode(tabs_state())
	)
	local at = text:find("\ndoautoall SessionLoadPost\n", 1, true)
	text = at and (text:sub(1, at) .. line .. "\n" .. text:sub(at + 1))
		or (text .. line .. "\n")
	f = assert(io.open(file, "wb"))
	f:write(text)
	f:close()
end

---Give each restored tab page its saved name, and leave its file list in
---`t:tabline_bufs` for the tabline to take (core/ui/tabline.lua). Run by the
---line add_tabs writes into the session file.
---@param tabs session.Tab[]
function M.restore_tabs(tabs)
	local by_name = {}
	for _, buf in ipairs(api.nvim_list_bufs()) do
		local name = api.nvim_buf_get_name(buf)
		if name ~= "" then
			by_name[name] = buf
		end
	end
	local pages = api.nvim_list_tabpages()
	for i, saved in ipairs(tabs) do
		local tab = pages[i]
		if not tab then
			break
		end
		-- The first tab page outlives the load's :tabonly, and keeps whatever
		-- name it had before, so an unnamed saved tab clears it.
		if saved.name ~= "" then
			vim.t[tab].tabname = saved.name
		elseif vim.t[tab].tabname ~= nil then
			vim.t[tab].tabname = nil
		end
		if saved.files then
			local bufs = {}
			for _, file in ipairs(saved.files) do
				bufs[#bufs + 1] = by_name[file]
			end
			vim.t[tab].tabline_bufs = bufs
		end
	end
end

---Close every file buffer without unsaved changes. Terminals, help and other
---special buffers stay, and so do files with changes, which would be lost.
---@return integer kept how many files were left open for their changes
local function close_files()
	local kept = 0
	for _, buf in ipairs(api.nvim_list_bufs()) do
		if
			api.nvim_buf_is_valid(buf)
			and vim.bo[buf].buftype == ""
			and api.nvim_buf_get_name(buf) ~= ""
		then
			if vim.bo[buf].modified then
				kept = kept + 1
			else
				pcall(api.nvim_buf_delete, buf, {})
			end
		end
	end
	return kept
end

---Write the layout to a session file, beside it and renamed over it, so a save
---that dies part way leaves the previous session whole instead of truncated.
---@param path string
---@return string|nil reason
local function write(path)
	local tmp = path .. ".tmp"
	local ok, err = pcall(vim.cmd, "mksession! " .. vim.fn.fnameescape(tmp))
	if ok then
		-- Without it the session still restores, just with unnamed tabs.
		pcall(add_tabs, tmp)
	end
	if ok and vim.uv.fs_rename(tmp, path) then
		return nil
	end
	vim.uv.fs_unlink(tmp)
	return ok and ("could not rename " .. path) or tostring(err)
end

---Save this layout against the directory nvim is in. An empty nvim saves
---nothing: it would overwrite a good session with one that opens no buffers,
---which is what quitting straight after opening a directory would do.
function M.save()
	if not has_buffers() then
		return
	end
	local reason = write(M.file_for(M.cwd()))
	if reason then
		vim.notify(
			"Session not saved: " .. reason,
			vim.log.levels.WARN,
			{ title = "session" }
		)
		return
	end
	vim.notify("Session saved ", vim.log.levels.INFO, { title = "session" })
end

---Throw a directory's session away, and its name with it.
---@param target string
---@return boolean removed one
function M.delete(target)
	local removed = vim.fn.delete(M.file_for(target)) == 0
	if M.name(target) then
		M.rename(target, nil)
	end
	return removed
end

---Put a directory's layout back on screen.
---@param target string
---@return boolean loaded
---@return string|nil reason
function M.load(target)
	local file = M.file_for(vim.fs.normalize(target))
	if vim.fn.filereadable(file) == 0 then
		return false, "No session for " .. target
	end

	-- Another project's session: the one being left is saved first, because
	-- the autosave only ever writes the directory nvim is in, and its files are
	-- closed so they don't show up in the new one's tabs and get saved into it.
	if M.file_for(M.cwd()) ~= file then
		M.save()
		local kept = close_files()
		if kept > 0 then
			vim.notify(
				("kept %d unsaved buffer%s from the previous session"):format(
					kept,
					kept == 1 and "" or "s"
				),
				vim.log.levels.WARN,
				{ title = "session" }
			)
		end
	end

	-- mksession writes `badd +0` for the buffer that was current when it ran,
	-- and that raises E37 whenever the buffer has unsaved changes. The flag is
	-- taken off for the length of the source and put back after, so the unsaved
	-- text is neither lost nor left unmarked.
	local unsaved = {}
	for _, buf in ipairs(api.nvim_list_bufs()) do
		if api.nvim_buf_get_name(buf) ~= "" and vim.bo[buf].modified then
			unsaved[buf] = true
			vim.bo[buf].modified = false
		end
	end

	-- :source applies the winwidth mksession wrote, and 'winwidth' may never
	-- drop below 'winminwidth' (E592), so both minimums go first and the
	-- maximums come back before them.
	-- 'wildignore' goes too: a session saved from `nvim <file>` lists that file
	-- with :argadd, which expands it as a pattern, and a pattern such as
	-- `**/tmp/**` then matches nothing and stops the load half way (E479).
	local keep = {
		winminwidth = vim.o.winminwidth,
		winminheight = vim.o.winminheight,
		winwidth = vim.o.winwidth,
		winheight = vim.o.winheight,
		hidden = vim.o.hidden,
		wildignore = vim.o.wildignore,
	}
	vim.o.hidden = true
	vim.o.wildignore = ""
	vim.o.winminwidth, vim.o.winminheight = 1, 1
	vim.o.winwidth, vim.o.winheight = 1, 1
	-- magic.file = false: the encoded path holds a `%`, which Ex would
	-- otherwise expand to the current file name (E499).
	local ok, err = pcall(function()
		vim.cmd({ cmd = "source", args = { file }, magic = { file = false } })
	end)
	vim.o.winwidth, vim.o.winheight = keep.winwidth, keep.winheight
	vim.o.winminwidth, vim.o.winminheight = keep.winminwidth, keep.winminheight
	vim.o.hidden = keep.hidden
	vim.o.wildignore = keep.wildignore
	for buf in pairs(unsaved) do
		-- The source may have wiped a buffer it laid a window over.
		if api.nvim_buf_is_valid(buf) then
			vim.bo[buf].modified = true
		end
	end
	if not ok then
		return false, tostring(err)
	end
	-- From here on, saves go to the session just loaded.
	root = vim.fs.normalize(target)
	drop_phantoms()
	return true
end

---Load a directory's session, or say there is none.
---@param target string
local function restore(target)
	local ok, why = M.load(target)
	-- Quiet when the directory simply has no session; loud when one failed to
	-- load, since a :source that stops part way leaves a blank buffer behind.
	if not ok and not tostring(why):find("^No session") then
		vim.notify(
			"Session restore failed: " .. tostring(why),
			vim.log.levels.WARN,
			{ title = "session" }
		)
	end
	return ok
end
M.restore = restore

---Throw a directory's session away, and say what happened.
---@param target string
local function remove(target)
	local name = vim.fn.fnamemodify(target, ":~")
	if M.delete(target) then
		vim.notify(
			"deleted " .. name,
			vim.log.levels.INFO,
			{ title = "session" }
		)
	else
		vim.notify(
			"none for " .. name,
			vim.log.levels.INFO,
			{ title = "session" }
		)
	end
end
M.remove = remove

---Name a directory's session, and say what happened.
---@param target string
---@param name string
local function name_session(target, name)
	local ok, why = M.rename(target, name)
	local where = vim.fn.fnamemodify(target, ":~")
	if not ok then
		vim.notify(why, vim.log.levels.WARN, { title = "session" })
	elseif vim.trim(name) == "" then
		vim.notify(
			"unnamed " .. where,
			vim.log.levels.INFO,
			{ title = "session" }
		)
	else
		vim.notify(
			("named %s %q"):format(where, vim.trim(name)),
			vim.log.levels.INFO,
			{ title = "session" }
		)
	end
end

---Ask for a session's name, starting from the one it has. Empty takes the
---name off; <Esc> leaves it as it was.
---@param target string
---@param done? fun()
local function ask_name(target, done)
	vim.ui.input({
		prompt = "Session name: ",
		default = M.name(target) or "",
	}, function(input)
		if input then
			name_session(target, input)
		end
		if done then
			done()
		end
	end)
end
M.ask_name = ask_name

---Every saved session, newest first, as picker items. `file` is the directory
---itself, so the picker previews what is in it; `text`, what the filter
---matches, holds the name too.
---@return snacks.picker.finder.Item[]
local function sessions()
	local names = read_names()
	local items = {}
	for name in vim.fs.dir(dir) do
		if name:sub(-4) == ".vim" then
			local path = dir_for(name)
			local stat = vim.uv.fs_stat(dir .. "/" .. name)
			items[#items + 1] = {
				text = (names[path] or "") .. " " .. path,
				name = names[path],
				file = path,
				dir = true,
				mtime = stat and stat.mtime.sec or 0,
			}
		end
	end
	table.sort(items, function(a, b)
		return a.mtime > b.mtime
	end)
	return items
end

---Pick a session with Snacks.picker: <CR> restores it, <C-e> (r in the list)
---names it, <C-d> (dd in the list) deletes the selected ones, or the one under
---the cursor, and lists again.
function M.pick()
	local cwd = key(M.cwd())
	require("snacks").picker.pick({
		source = "sessions",
		title = "Sessions",
		-- Key hints in the footer, in this order (the global on_show in plugins/00_index.lua)
		footer_keys = { "<C-d>", "<C-e>", "<CR>", "" },
		finder = sessions,
		format = function(item)
			local ret = { { item.file == cwd and "● " or "  ", "Special" } }
			if item.name then
				ret[#ret + 1] = { item.name .. "  ", "Title" }
			end
			ret[#ret + 1] = {
				vim.fn.fnamemodify(item.file, ":~"),
				item.name and "Comment" or "Directory",
			}
			ret[#ret + 1] =
				{ "  " .. os.date("%Y-%m-%d %H:%M", item.mtime), "Comment" }
			return ret
		end,
		preview = "directory",
		confirm = function(picker, item)
			picker:close()
			if item then
				restore(item.file)
			end
		end,
		actions = {
			session_delete = function(picker)
				for _, item in ipairs(picker:selected({ fallback = true })) do
					remove(item.file)
				end
				picker.list:set_selected()
				picker:find()
			end,
			session_rename = function(picker, item)
				if item then
					ask_name(item.file, function()
						picker:find()
					end)
				end
			end,
		},
		win = {
			input = {
				keys = {
					["<C-d>"] = {
						"session_delete",
						mode = { "n", "i" },
						desc = "Delete",
					},
					["<C-e>"] = {
						"session_rename",
						mode = { "n", "i" },
						desc = "Rename",
					},
				},
			},
			list = {
				keys = { ["dd"] = "session_delete", ["r"] = "session_rename" },
			},
		},
	})
end

---Switch to a project: restore its session when it has one, otherwise save
---the one being left, close its files, move into the project and start from a
---file picker. Either way, saves go to the project from here on.
---@param target string
function M.open(target)
	target = vim.fs.normalize(target)
	if vim.fn.filereadable(M.file_for(target)) == 1 then
		if restore(target) then
			return
		end
	end
	if key(target) ~= key(M.cwd()) then
		M.save()
		close_files()
	end
	vim.fn.chdir(target)
	root = target
	require("snacks").picker.files({ cwd = target })
end

---Snacks' projects picker, opening the pick with M.open instead of its own
---load_session, which only knows session plugins and not this module. A ● marks
---projects that already have a session.
---@param opts? table snacks.picker.projects options
function M.projects(opts)
	return require("snacks").picker.projects(vim.tbl_deep_extend("force", {
		confirm = function(picker, item)
			picker:close()
			if item then
				M.open(item.file)
			end
		end,
		transform = function(item)
			item.has_session = vim.fn.filereadable(M.file_for(item.file)) == 1
		end,
		format = function(item, picker)
			local ret = { { item.has_session and "● " or "  ", "Special" } }
			return vim.list_extend(
				ret,
				require("snacks").picker.format.file(item, picker)
			)
		end,
	}, opts or {}))
end

--------------------------------------------------------------------------
-- commands and keymaps
--------------------------------------------------------------------------

api.nvim_create_user_command("Session", function(args)
	local sub = args.fargs[1]
	if sub == "save" then
		M.save()
	elseif sub == "list" then
		M.pick()
	elseif sub == "projects" then
		M.projects()
	elseif sub == "name" then
		local name = args.args:gsub("^%s*name%s*", "")
		if name == "" then
			ask_name(M.cwd())
		else
			name_session(M.cwd(), name)
		end
	elseif not sub then
		restore(M.cwd())
	else
		-- A directory first, so a folder that shares a session's name still
		-- opens its own; otherwise the session with that name.
		local target = vim.fn.expand(args.args)
		if vim.fn.isdirectory(target) == 0 then
			target = dir_named(args.args) or target
		end
		restore(target)
	end
end, {
	nargs = "*",
	complete = function(lead, line)
		-- Only the first argument completes: `name` takes free text after it.
		if line:match("^%s*%S+%s+%S+%s") then
			return {}
		end
		local out = vim.tbl_filter(function(sub)
			return vim.startswith(sub, lead)
		end, { "save", "list", "name" })
		for _, name in pairs(read_names()) do
			if vim.startswith(name, lead) then
				out[#out + 1] = name
			end
		end
		return vim.list_extend(out, vim.fn.getcompletion(lead, "dir"))
	end,
	desc = "Restore a session by directory or name (save, list, name)",
})
--------------------------------------------------------------------------
-- autocmds
--------------------------------------------------------------------------

local group = api.nvim_create_augroup("session", { clear = true })

-- nested: the source ends in :edit, and an autocommand that is not nested
-- swallows the BufRead and FileType events that edit fires. Without it the
-- restored buffers keep no filetype, so no ftplugin and no treesitter, until
-- a hand-run :e fires them again.
api.nvim_create_autocmd("VimEnter", {
	group = group,
	nested = true,
	callback = function()
		-- Files named on the command line are the layout the user asked for.
		if vim.fn.argc() ~= 0 then
			return
		end
		local file = M.file_for(M.cwd())
		if vim.fn.filereadable(file) == 0 or restore(M.cwd()) then
			return
		end
		-- A session that failed part way: unless it left a real file on
		-- screen, show the dashboard rather than a blank buffer.
		local buf = api.nvim_get_current_buf()
		local name = api.nvim_buf_get_name(buf)
		if
			vim.bo[buf].buftype ~= ""
			or name == ""
			or vim.uv.fs_stat(name) == nil
		then
			pcall(function()
				require("core.ui.dashboard").open()
			end)
		end
	end,
})

api.nvim_create_autocmd("VimLeavePre", {
	group = group,
	callback = M.save,
})

-- The layout is written while nvim is up as well as on the way out, so a crash
-- or a `kill -9` costs the last change and not the whole layout.
-- assert, because a nil timer is a programming error and the next line says so
local save_timer = assert(vim.uv.new_timer())
save_timer:start(30000, 30000, vim.schedule_wrap(M.save))

return M
