-- ============================================================================
-- GLOBALS
-- ============================================================================

local gr = vim.api.nvim_create_augroup('custom-config', {})
Config.new_autocmd = function(event, pattern, callback, desc)
    local opts = { group = gr, pattern = pattern, callback = callback, desc = desc }
    vim.api.nvim_create_autocmd(event, opts)
end

Config.on_packchanged = function(plugin_name, kinds, callback, desc)
    local f = function(ev)
        local name, kind = ev.data.spec.name, ev.data.kind
        if not (name == plugin_name and vim.tbl_contains(kinds, kind)) then return end
        if not ev.data.active then vim.cmd.packadd(plugin_name) end
        callback(ev.data)
    end
    Config.new_autocmd('PackChanged', '*', f, desc)
end

-- Startup helpers. mini.misc's config replaces these once it loads; until then
-- (a first start, before any plugin is installed) they do the same job without it
local function safely(when, f)
    local MiniMisc = package.loaded['mini.misc']
    if MiniMisc then return MiniMisc.safely(when, f) end
    local run = function()
        local ok, err = xpcall(f, debug.traceback)
        if not ok then vim.notify(err, vim.log.levels.ERROR) end
    end
    if when == 'now' then return run() end
    if when == 'later' then return vim.schedule(run) end
    local kind, what = when:match('^(%a+):(.+)$')
    if kind == 'event' then
        vim.api.nvim_create_autocmd(what, { once = true, callback = run })
    elseif kind == 'filetype' then
        vim.api.nvim_create_autocmd('FileType', { pattern = what, once = true, callback = run })
    end
end
Config.now = Config.now or function(f) safely('now', f) end
Config.later = Config.later or function(f) safely('later', f) end
Config.now_if_args = Config.now_if_args or (vim.fn.argc(-1) > 0 and Config.now or Config.later)
Config.on_event = Config.on_event or function(ev, f) safely('event:' .. ev, f) end
Config.on_filetype = Config.on_filetype or function(ft, f) safely('filetype:' .. ft, f) end

Config.remote_cache = {}
Config.state_cache = {}
Config.langs = {}
Config.ui = {}

Config.icons = {
    branch = ' ',
    bullet = '•',
    open_bullet = '○',
    ok = '✔',
    d_chev = '∨',
    ellipses = '…',
    document = '≡',
    lock = '',
    r_chev = '>',
    warning = ' ',
    error = ' ',
    info = '󰌶 ',
    lsp = '\u{F048B}',
    formatter = '\u{F0262}',
    linter = '\u{F0A2E}',
}

Config.kind_icons = {
    Array = ' 󰅪 ',
    BlockMappingPair = ' 󰅩 ',
    Boolean = '  ',
    BreakStatement = ' 󰙧 ',
    Call = ' 󰃷 ',
    CaseStatement = ' 󰨚 ',
    Class = '  ',
    Color = '  ',
    Constant = '  ',
    Constructor = ' 󰆧 ',
    ContinueStatement = '  ',
    Copilot = '  ',
    Declaration = ' 󰙠 ',
    Delete = ' 󰩺 ',
    DoStatement = ' 󰑖 ',
    Element = ' 󰅩 ',
    Enum = '  ',
    EnumMember = '  ',
    Event = '  ',
    Field = '  ',
    File = '  ',
    Folder = '  ',
    ForStatement = '󰑖 ',
    Function = ' 󰆧 ',
    GotoStatement = ' 󰁔 ',
    Identifier = ' 󰀫 ',
    IfStatement = ' 󰇉 ',
    Interface = '  ',
    Keyword = '  ',
    List = ' 󰅪 ',
    Log = ' 󰦪 ',
    Lsp = '  ',
    Macro = ' 󰁌 ',
    MarkdownH1 = ' 󰉫 ',
    MarkdownH2 = ' 󰉬 ',
    MarkdownH3 = ' 󰉭 ',
    MarkdownH4 = ' 󰉮 ',
    MarkdownH5 = ' 󰉯 ',
    MarkdownH6 = ' 󰉰 ',
    Method = ' 󰆧 ',
    Module = ' 󰅩 ',
    Namespace = ' 󰅩 ',
    Null = ' 󰢤 ',
    Number = ' 󰎠 ',
    Object = ' 󰅩 ',
    Operator = '  ',
    Package = ' 󰆧 ',
    Pair = ' 󰅪 ',
    Property = '  ',
    Reference = '  ',
    Regex = '  ',
    Repeat = ' 󰑖 ',
    Return = ' 󰌑 ',
    RuleSet = ' 󰅩 ',
    Scope = ' 󰅩 ',
    Section = ' 󰅩 ',
    Snippet = '  ',
    Specifier = ' 󰦪 ',
    Statement = ' 󰅩 ',
    String = '  ',
    Struct = '  ',
    SwitchStatement = ' 󰨙 ',
    Table = ' 󰅩 ',
    Terminal = '  ',
    Text = ' 󰀬 ',
    Type = '  ',
    TypeParameter = '  ',
    Unit = '  ',
    Value = '  ',
    Variable = '  ',
    WhileStatement = ' 󰑖 ',
}

Config.nonprog_modes = {
    ['markdown'] = true,
    ['org'] = true,
    ['orgagenda'] = true,
    ['text'] = true,
}

local icons_spaced = {}
for key, value in pairs(Config.kind_icons) do
    icons_spaced[key] = value .. ' '
end

Config.kind_icons_spaced = icons_spaced

Config.get_path_root = function(path)
    if path == '' then return end

    local root = vim.b.path_root
    if root then return root end

    local root_items = {
        '.git',
    }

    root = vim.fs.root(path, root_items)
    if root == nil then return nil end
    if root then vim.b.path_root = root end
    return root
end

Config.git_cmd = function(root, ...)
    local job = vim.system({ 'git', '-C', root, ... }, { text = true }):wait()

    if job.code ~= 0 then return nil, job.stderr end
    return vim.trim(job.stdout)
end

--- `.git` is a directory in normal repos and a "gitdir: <path>" file in worktrees/submodules
--- @param root string
--- @return string|nil
local function git_dir_of(root)
    local dot_git = root .. '/.git'
    if vim.fn.isdirectory(dot_git) == 1 then return dot_git end
    local f = io.open(dot_git, 'r')
    if not f then return nil end
    local dir = (f:read('*l') or ''):match('^gitdir: (.+)$')
    f:close()
    if not dir then return nil end
    if not dir:match('^/') then dir = root .. '/' .. dir end
    return vim.fs.normalize(dir)
end

--- @param out string `git status --porcelain=v2 --branch` output
--- @return table
local function parse_git_state(out)
    local state = {}
    for _, line in ipairs(vim.split(out, '\n', { plain = true, trimempty = true })) do
        local key, value = line:match('^# branch%.(%S+)%s+(.+)$')
        if key then state[key] = value end
    end
    if state.ab then
        local ahead, behind = state.ab:match('^%+(%d+)%s+%-(%d+)$')
        state.ahead = tonumber(ahead)
        state.behind = tonumber(behind)
    end
    return state
end

--- Re-read a repo's state in the background, then redraw the statusline
--- @param root string
local function refresh_git_state(root)
    local entry = Config.state_cache[root]
    if not entry or entry.pending then return end
    entry.pending = true
    local cmd =
        { 'git', '-C', root, 'status', '--porcelain=v2', '--branch', '--untracked-files=no' }
    vim.system(cmd, { text = true }, function(job)
        vim.schedule(function()
            entry.pending = false
            entry.state = job.code == 0 and parse_git_state(job.stdout) or nil
            vim.cmd('redrawstatus')
        end)
    end)
end

-- Git replaces HEAD via a rename of HEAD.lock, so watch the directory, not the file
local function watch_head(root)
    local git_dir = git_dir_of(root)
    local watcher = git_dir and vim.uv.new_fs_event()
    if not watcher then return end
    watcher:start(git_dir, {}, function(err, filename)
        if err or filename ~= 'HEAD' then return end
        vim.schedule(function() refresh_git_state(root) end)
    end)
    Config.state_cache[root].watcher = watcher
end

--- Cached state of the repo at `root` (branch, upstream, ahead/behind). Returns nil until
--- the first background read finishes, or when git fails.
--- @param root string|nil
--- @return table|nil
Config.get_git_state = function(root)
    if not root then return nil end
    local entry = Config.state_cache[root]
    if entry then return entry.state end
    Config.state_cache[root] = {}
    watch_head(root)
    refresh_git_state(root)
    return nil
end

-- Commits, pushes and pulls don't touch HEAD's file, so also refresh on these
Config.new_autocmd({ 'FocusGained', 'BufWritePost' }, '*', function()
    for root in pairs(Config.state_cache) do
        refresh_git_state(root)
    end
end, 'Refresh git state')
Config.new_autocmd('User', 'NeogitStatusRefreshed', function()
    for root in pairs(Config.state_cache) do
        refresh_git_state(root)
    end
end, 'Refresh git state after Neogit')

-- get the name of the remote repository
Config.get_git_remotes = function(root)
    if not root then return nil end
    if Config.remote_cache[root] then return Config.remote_cache[root] end

    local out = Config.git_cmd(root, 'remote')
    if not out then return nil end

    local remotes = vim.split(out, '\n', {
        plain = true,
        trimempty = true,
    })

    Config.remote_cache[root] = remotes
    return remotes
end

Config.group_number = function(num, sep)
    if num < 1000 then return tostring(num) end

    local grouped = tostring(num):reverse():gsub('(%d%d%d)', '%1' .. sep:reverse()):reverse()
    return (grouped:gsub('^' .. vim.pesc(sep), ''))
end

Config.hl_str = function(hl, str) return '%#' .. hl .. '#' .. str .. '%*' end

-- The label across the top of a snacks.zen window; %t is its file
Config.zen_winbar = '%=' .. Config.hl_str('Comment', '\u{F0CD1} Zen · %t') .. '%=' -- nf-md-spa

Config.tb_click = function(buf) vim.api.nvim_set_current_buf(buf) end

--End-of-file--
