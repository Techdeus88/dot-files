-- ============================================================================
-- DASHBOARD
-- ============================================================================
-- Pluginless start screen. Run with `nvim --noplugin -u dashboard.lua`, or
-- `dofile()` it from any init.lua; `require` returns the module without setup.
local M = {}

local api = vim.api
local ns = api.nvim_create_namespace("dashboard")
local ns_sel = api.nvim_create_namespace("dashboard.selected")
local notes_dir = vim.fn.expand("~/notes/techdeus")
local max_recent = 5
-- Hotkeys for init files past the first (which is `C`); none clash with the other items
local config_keys = "abdfghilmouvwxy"

local header = {
    "████████╗███████╗ ██████╗██╗  ██╗██████╗ ███████╗██╗   ██╗███████╗",
    "╚══██╔══╝██╔════╝██╔════╝██║  ██║██╔══██╗██╔════╝██║   ██║██╔════╝",
    "   ██║   █████╗  ██║     ███████║██║  ██║█████╗  ██║   ██║███████╗",
    "   ██║   ██╔══╝  ██║     ██╔══██║██║  ██║██╔══╝  ██║   ██║╚════██║",
    "   ██║   ███████╗╚██████╗██║  ██║██████╔╝███████╗╚██████╔╝███████║",
    "   ╚═╝   ╚══════╝ ╚═════╝╚═╝  ╚═╝╚═════╝ ╚══════╝ ╚═════╝ ╚══════╝"
}

-- Used when `fortune` is missing or fails
local quotes = {
    {" A wise man is a supreme optimist. ", "Marlon Sullivan"},
    {"Simplicity is prerequisite for reliability.", "Edsger W. Dijkstra"},
    {"Make it work, make it right, make it fast.", "Kent Beck"},
    {"Premature optimization is the root of all evil.", "Donald Knuth"},
    {"The best code is no code at all.", "Jeff Atwood"},
    {"Talk is cheap. Show me the code.", "Linus Torvalds"}
}

local icons = {
    config = "\u{E615}",
    lcd = "\u{F07C}",
    global = "\u{F017}",
    actions = "\u{F0E7}",
    lua = "\u{E620}",
    file = "\u{F15C}",
    colors = "\u{E22B}",
    notes = "\u{F249}",
    scratch = "\u{F044}"
}

local links = {
    DashboardHeader = "Title",
    DashboardQuote = "Comment",
    DashboardSection = "Special",
    DashboardIcon = "Special",
    DashboardKey = "Number",
    DashboardPath = "Directory",
    DashboardFile = "Normal",
    DashboardDim = "NonText",
    DashboardSelected = "DiffDelete"
}

local function set_hl()
    for group, link in pairs(links) do
        api.nvim_set_hl(0, group, {link = link, default = true})
    end
end

-- buf, data (quote, recent files), items (rendered rows you can act on), sel (item index)
local state = {items = {}, sel = 1}

local function width(s) return vim.fn.strdisplaywidth(s) end

-- Keep the tail of long paths, it's the part that tells files apart
local function shorten(s, max)
    if width(s) <= max then return s end
    return "…" .. vim.fn.strcharpart(s, vim.fn.strchars(s) - max + 1)
end

local function wrap(text, max)
    local out, line = {}, ""
    for word in text:gmatch("%S+") do
        if line ~= "" and width(line .. " " .. word) > max then
            out[#out + 1] = line
            line = word
        else
            line = line == "" and word or (line .. " " .. word)
        end
    end
    if line ~= "" then out[#out + 1] = line end
    return out
end

local function edit(path)
    return function() vim.cmd.edit(vim.fn.fnameescape(path)) end
end

-- ----------------------------------------------------------------------------
-- Data
-- ----------------------------------------------------------------------------

-- `fortune` hard-wraps its text and puts the attribution on a last line
-- starting with `--`; lines are joined into paragraphs and rewrapped on render
local function parse_fortune(out)
    local lines = vim.split(vim.trim(out), "\n", {plain = true})
    local author = #lines > 1 and vim.trim(lines[#lines]):match("^%-%-%s*(.+)$")
    if author then table.remove(lines) end
    local paragraphs, current = {}, {}
    for _, line in ipairs(lines) do
        line = vim.trim(line)
        if line ~= "" then
            current[#current + 1] = line
        elseif #current > 0 then
            paragraphs[#paragraphs + 1] = table.concat(current, " ")
            current = {}
        end
    end
    if #current > 0 then
        paragraphs[#paragraphs + 1] = table.concat(current, " ")
    end
    return {lines = paragraphs, author = author or nil}
end

local fortune_cache = vim.fn.stdpath("cache") .. "/dashboard_fortune"

-- `fortune` takes ~17ms, so show the one fetched last time and fetch the next in the background
local function fetch_next_fortune()
    pcall(vim.system, {"fortune", "-s"}, {text = true}, function(job)
        if job.code ~= 0 or vim.trim(job.stdout or "") == "" then return end
        local f = io.open(fortune_cache, "w")
        if f then
            f:write(job.stdout)
            f:close()
        end
    end)
end

local function get_quote()
    vim.schedule(fetch_next_fortune)
    local f = io.open(fortune_cache, "r")
    local cached = f and f:read("*a") or ""
    if f then f:close() end
    if vim.trim(cached) ~= "" then return parse_fortune(cached) end
    local q = quotes[vim.uv.hrtime() % #quotes + 1]
    return {lines = {q[1]}, author = q[2]}
end

-- Path of `file` relative to `cwd`, or nil when it isn't under it. Both sides
-- are also tried resolved, since either may have come in through a symlink.
local function relative(file, cwd)
    local real_file = vim.uv.fs_realpath(file) or file
    local real_cwd = vim.uv.fs_realpath(cwd) or cwd
    for _, dir in ipairs({cwd, real_cwd}) do
        local prefix = dir == "/" and "/" or (dir .. "/")
        for _, f in ipairs({file, real_file}) do
            if vim.startswith(f, prefix) then
                return f:sub(#prefix + 1)
            end
        end
    end
end

-- Top `max_recent` oldfiles under the cwd, then the top ones from anywhere else
local function get_recent(cwd)
    local lcd, global = {}, {}
    for _, file in ipairs(vim.v.oldfiles) do
        if #lcd >= max_recent and #global >= max_recent then break end
        if not file:match("^%w[%w+.-]*://") and vim.fn.filereadable(file) == 1 then
            local rel = relative(file, cwd)
            if rel and #lcd < max_recent then
                lcd[#lcd + 1] = {path = file, label = rel}
            elseif not rel and #global < max_recent then
                global[#global + 1] = {
                    path = file,
                    label = vim.fn.fnamemodify(file, ":~")
                }
            end
        end
    end
    return lcd, global
end

-- Every init.lua/init.vim under the config dir, root first, then by path
local function list_inits()
    local root = vim.fn.stdpath("config")
    local inits = {}
    local function scan(dir)
        for name, kind in vim.fs.dir(root .. "/" .. dir) do
            local path = dir .. name
            if kind == "directory" then
                scan(path .. "/")
            elseif name == "init.lua" or name == "init.vim" then
                inits[#inits + 1] = path
            end
        end
    end
    for _, name in ipairs({"init.lua", "init.vim"}) do
        if vim.uv.fs_stat(root .. "/" .. name) then inits[#inits + 1] = name end
    end
    scan("lua/")
    table.sort(inits, function(a, b)
        local da, db = select(2, a:gsub("/", "")), select(2, b:gsub("/", ""))
        return da ~= db and da < db or (da == db and a < b)
    end)
    return inits
end

local function load_data()
    local cwd = vim.fn.getcwd()
    local lcd, global = get_recent(cwd)
    state.data = {
        quote = state.data and state.data.quote or get_quote(),
        cwd = cwd,
        inits = list_inits(),
        lcd = lcd,
        global = global
    }
end

-- ----------------------------------------------------------------------------
-- Actions
-- ----------------------------------------------------------------------------

local function pick_colorscheme()
    local current = vim.g.colors_name
    vim.ui.select(vim.fn.getcompletion("", "color"), {
        prompt = "Colorscheme",
        format_item = function(name)
            return name == current and (name .. "  (current)") or name
        end
    }, function(choice) if choice then vim.cmd.colorscheme(choice) end end)
end

-- First `# heading`, else the first frontmatter alias (notes are named by id)
local function note_title(path)
    local f = io.open(path, "r")
    if not f then return nil end
    local alias, in_front, in_aliases
    for i = 1, 40 do
        local line = f:read("*l")
        if not line then break end
        if i == 1 and line == "---" then
            in_front = true
        elseif in_front then
            if line == "---" then
                in_front = false
            elseif line:match("^aliases:") then
                in_aliases = true
            elseif in_aliases and not alias then
                local a = line:match("^%s*%-%s*(.-)%s*$")
                if a then
                    alias = a:gsub("^[\"'](.*)[\"']$", "%1")
                else
                    in_aliases = false
                end
            end
        else
            local heading = line:match("^#%s+(.+)$")
            if heading then
                f:close()
                return vim.trim(heading)
            end
        end
    end
    f:close()
    return alias ~= "" and alias or nil
end

local function list_notes()
    local notes = {}
    -- Skip dot dirs like the vault's .obsidian
    local skip = function(name)
        return not name:match("^%.") and not name:match("/%.")
    end
    for name, kind in vim.fs.dir(notes_dir, {depth = 10, skip = skip}) do
        if kind == "file" and name:match("%.md$") and skip(name) then
            local path = notes_dir .. "/" .. name
            local stat = vim.uv.fs_stat(path)
            notes[#notes + 1] = {
                path = path,
                name = name,
                mtime = stat and stat.mtime.sec or 0
            }
        end
    end
    table.sort(notes, function(a, b) return a.mtime > b.mtime end)
    return notes
end

local function pick_note()
    if vim.fn.isdirectory(notes_dir) == 0 then
        vim.notify("No notes dir: " .. notes_dir, vim.log.levels.WARN)
        return
    end
    vim.ui.select(list_notes(), {
        prompt = "Notes",
        format_item = function(note)
            local title = note_title(note.path)
            local stem = vim.fn.fnamemodify(note.name, ":r")
            return (title and title ~= stem) and
                       (title .. "  (" .. note.name .. ")") or note.name
        end
    }, function(choice) if choice then edit(choice.path)() end end)
end

local function open_projects()
    return require("snacks").picker.projects({dev = {"~/repos"}})
end

local function open_scratch()
    local buf = api.nvim_create_buf(false, true)
    vim.bo[buf].bufhidden = "wipe"
    local w = math.floor(vim.o.columns * 0.6)
    local h = math.floor(vim.o.lines * 0.6)
    api.nvim_open_win(buf, true, {
        relative = "editor",
        width = w,
        height = h,
        -- the border takes a cell on each side
        row = math.floor((vim.o.lines - h - 2) / 2),
        col = math.floor((vim.o.columns - w - 2) / 2),
        style = "minimal",
        border = "rounded",
        title = " Scratch Pad ",
        title_pos = "center"
    })
    local opts = {buffer = buf, nowait = true, desc = "Close scratch"}
    vim.keymap.set("n", "q", "<cmd>close<cr>", opts)
end
--- Collect every key/value pair as "key -> value" lines, nested tables indented
--- @param tbl table
--- @param indent? integer spaces per nesting level (default 2)
--- @return string[]
local function stringify(tbl, indent)
    local out, seen = {}, {}
    indent = indent or 2

    -- pairs() has no fixed order, so sort each table's keys instead of the output
    local function sorted_keys(t)
        local keys = {}
        for k in pairs(t) do keys[#keys + 1] = k end
        table.sort(keys, function(a, b) return tostring(a) < tostring(b) end)
        return keys
    end

    local function walk(t, depth)
        seen[t] = true
        local pad = string.rep(" ", depth * indent)
        for _, k in ipairs(sorted_keys(t)) do
            local v = t[k]
            if type(v) == "table" and not seen[v] then
                out[#out + 1] = string.format("%s%s ->", pad, tostring(k))
                walk(v, depth + 1)
            else
                local value = type(v) == "table" and "<cycle>" or tostring(v)
                out[#out + 1] = string.format("%s%s -> %s", pad, tostring(k),
                                              value)
            end
        end
        seen[t] = nil
    end

    walk(tbl, 0)
    return out
end

local function print_state()
    local buf = api.nvim_create_buf(false, true)
    local l_state = stringify(vim.deepcopy(state))

    api.nvim_buf_set_lines(buf, 0, #l_state + 1, false, l_state)

    vim.bo[buf].bufhidden = "wipe"
    vim.bo[buf].modifiable = false
    vim.bo[buf].readonly = true

    local w = math.floor(vim.o.columns * 0.6)
    local h = math.floor(vim.o.lines * 0.6)

    api.nvim_open_win(buf, true, {
        relative = "editor",
        width = w,
        height = h,
        row = math.floor((vim.o.lines - h - 2) / 2),
        col = math.floor((vim.o.columns - w - 2) / 2),
        style = "minimal",
        border = "rounded",
        title = " Dashboard State ",
        title_pos = "center"
    })
    local opts = {buffer = buf, nowait = true, desc = "Close state"}
    vim.keymap.set("n", "q", "<cmd>close<cr>", opts)
end

-- ----------------------------------------------------------------------------
-- Layout
-- ----------------------------------------------------------------------------

-- A row is { text, hls = { { group, start, end } }, block?, items? }. Rows that
-- share a block are padded as one so they stay left-aligned with each other;
-- rows without one are centered on their own.
local function row(text, hls, block, items)
    return {text = text, hls = hls or {}, block = block, items = items or {}}
end

local function section(icon, title, path)
    local text = icon .. " " .. title
    local hls = {{"DashboardSection", 0, #text}}
    if path then
        hls[#hls + 1] = {"DashboardPath", #text + 2, #text + 2 + #path}
        text = text .. "  " .. path
    end
    return row(text, hls, "body")
end

-- `action` is a function or a string, see act() below
local function item(key, icon, label, label_hl, action)
    local prefix = "  [" .. key .. "]  " .. icon .. " "
    local text = prefix .. label
    return row(text, {
        {"DashboardKey", 2, 5}, {"DashboardIcon", 7, #prefix - 1},
        {label_hl, #prefix, #text}
    }, "body", {
        {key = key, action = action, kcol = 2, col = #prefix, ecol = #text}
    })
end

local function dim(text)
    return row("  " .. text, {{"DashboardDim", 2, #text + 2}}, "body")
end

-- Put `right` beside `left`, row by row, exactly `gap` cells after the widest left row.
-- Byte offsets in the right rows are shifted past the left column.
local function merge_columns(left, right, gap)
    local lw = 0
    for _, r in ipairs(left) do lw = math.max(lw, width(r.text)) end
    local out = {}
    for i = 1, math.max(#left, #right) do
        local l, r = left[i] or row("", {}, "body"), right[i]
        local text, hls, items = l.text, vim.list_extend({}, l.hls), {}
        for _, it in ipairs(l.items) do
            items[#items + 1] = vim.tbl_extend("force", it, {column = 0})
        end
        if r then
            local off = #text + (lw - width(text)) + gap
            text = text .. string.rep(" ", off - #l.text) .. r.text
            for _, hl in ipairs(r.hls) do
                hls[#hls + 1] = {hl[1], hl[2] + off, hl[3] + off}
            end
            for _, it in ipairs(r.items) do
                items[#items + 1] = vim.tbl_extend("force", it, {
                    column = 1,
                    kcol = it.kcol + off,
                    col = it.col + off,
                    ecol = it.ecol + off
                })
            end
        end
        out[#out + 1] = row(text, hls, "body", items)
    end
    return out
end

-- Gap between the columns (one tab's worth), and the widest the two-column block grows
local column_gap = 2
local max_body = 120

-- Config + LCD on the left, Recent + Actions on the right
local function body_columns(label_max)
    local d = state.data
    local left, right = {}, {}
    local target
    local add = function(r) target[#target + 1] = r end
    local blank = function() add(row("", {}, "body")) end

    target = left
    local config = vim.fn.stdpath("config")
    add(section(icons.config, "Config",
                shorten(vim.fn.fnamemodify(config, ":~"), label_max)))
    for i, rel in ipairs(d.inits) do
        local key = i == 1 and "i" or config_keys:sub(i - 1, i - 1)
        if key == "" then break end
        add(item(key, icons.lua, shorten(rel, label_max), "DashboardFile",
                 edit(config .. "/" .. rel)))
    end
    if #d.inits == 0 then
        add(dim("no init file in " .. vim.fn.fnamemodify(config, ":~")))
    end
    blank()

    add(section(icons.lcd, "LCD",
                shorten(vim.fn.fnamemodify(d.cwd, ":~"), label_max)))
    for i, f in ipairs(d.lcd) do
        local label = shorten(f.label, label_max)
        add(item(tostring(i), icons.file, label, "DashboardFile", edit(f.path)))
    end
    if #d.lcd == 0 then add(dim("no recent files here")) end

    target = right
    add(section(icons.global, "Recent", "Global"))
    for i, f in ipairs(d.global) do
        local key = tostring((max_recent + i) % 10)
        add(item(key, icons.file, shorten(f.label, label_max), "DashboardFile",
                 edit(f.path)))
    end
    if #d.global == 0 then add(dim("no recent files")) end
    blank()

    add(section(icons.actions, "Actions", "[7]"))
    add(item("c", icons.scratch, "Cinch", "DashboardFile",
             function() vim.cmd("Cinch") end))
    add(item("s", icons.notes, "Sessions", "DashboardFile",
             "<cmd>AutoSession search<cr>"))
    add(item("t", icons.colors, "Colorschemes", "DashboardFile",
             pick_colorscheme))
    add(item("n", icons.notes, "Notes", "DashboardFile", pick_note))
    add(item("p", icons.scratch, "Projects", "DashboardFile", open_projects))
    add(item("r", icons.scratch, "Scratch Pad", "DashboardFile", open_scratch))
    add(item("z", icons.config, "Dashboard State", "DashboardFile", print_state))
    return left, right
end

local function build(win_width, with_header)
    local d = state.data
    local cinch = require("cinch")
    local stats = cinch.stats()
    local label_max = math.max(20, math.min(60, win_width - 16))
    local rows = {}
    local add = function(r) rows[#rows + 1] = r end
    local blank = function() add(row("")) end

    if with_header then
        for _, line in ipairs(header) do
            add(row(line, {{"DashboardHeader", 0, #line}}, "header"))
        end
        blank()
    end

    local quote_max = math.max(20, math.min(60, win_width - 4))
    for _, line in ipairs(d.quote.lines) do
        for _, l in ipairs(width(line) > quote_max and wrap(line, quote_max) or
                               {line}) do
            add(row(l, {{"DashboardQuote", 0, #l}}))
        end
    end
    if d.quote.author then
        local a = "- " .. d.quote.author
        add(row(a, {{"DashboardQuote", 0, #a}}))
    end
    blank()

    -- Two columns when they fit, otherwise stacked
    local total = math.min(win_width - 4, max_body)
    local col_max = math.max(20, math.min(50, math.floor(
                                              (total - column_gap) / 2) - 10))
    local left, right = body_columns(col_max)
    local merged = merge_columns(left, right, column_gap)
    local merged_w = 0
    for _, r in ipairs(merged) do
        merged_w = math.max(merged_w, width(r.text))
    end
    if merged_w + 2 <= win_width then
        for _, r in ipairs(merged) do add(r) end
    else
        left, right = body_columns(label_max)
        for _, r in ipairs(left) do add(r) end
        blank()
        for _, r in ipairs(right) do add(r) end
    end
    blank()

    -- Set on UIEnter (core/init.lua), which fires after the first render; setup() re-renders
    -- then. The row is always there, at a fixed width, so nothing shifts when the value arrives.
    local ms = vim.g.startup_ms
    local u_ms = vim.g.ui_loaded_time
    local startup = ("Started in %4sms · UI in %4sms"):format(ms and
                                                                   ("%.2f"):format(
                                                                       ms) or
                                                                   "--.--",
                                                               u_ms and
                                                                   ("%.2f"):format(
                                                                       u_ms) or
                                                                   "--.--")
    local plugins = stats and stats.plugins.total or 0
    local by_when = stats.by_when or {}
    local now, later, trigger = by_when.now or 0, by_when.later or 0,
                                by_when.trigger or 0
    local line = string.format("%s plugins N-%d L-%d T-%d", plugins, now, later,
                               trigger)
    add(row(line, {{"DashboardQuote", 0, #line}}))
    add(row(startup, {{"DashboardQuote", 0, #startup}}))
    local footer = "j/k move · <CR> open · e new · q quit"
    add(row(footer, {{"DashboardQuote", 0, #footer}}))
    return rows
end

-- ----------------------------------------------------------------------------
-- Render and cursor
-- ----------------------------------------------------------------------------

local function select(i)
    local it = state.items[i]
    local win = vim.fn.bufwinid(state.buf)
    if not it or win == -1 then return end
    state.sel = i
    local cur = api.nvim_win_get_cursor(win)
    if cur[1] ~= it.line or cur[2] ~= it.col then
        api.nvim_win_set_cursor(win, {it.line, it.col})
    end
    api.nvim_buf_clear_namespace(state.buf, ns_sel, 0, -1)
    api.nvim_buf_set_extmark(state.buf, ns_sel, it.line - 1, it.kcol, {
        end_col = it.ecol,
        hl_group = "DashboardSelected",
        -- Above the label groups (default 4096), or ones linked to Normal paint over the bg
        priority = 5000
    })
end

-- Cycle through items, wrapping at both ends
local function move(step)
    local n = #state.items
    if n > 0 then select((state.sel - 1 + step) % n + 1) end
end

-- Any other motion (mouse, gg, G, ...) lands on the nearest item
local function snap()
    local line, col = unpack(api.nvim_win_get_cursor(0))
    local best, dist
    for i, it in ipairs(state.items) do
        local d = math.abs(it.line - line) * 1000 +
                      math.min(math.abs(it.col - col), 999)
        if not dist or d < dist then best, dist = i, d end
    end
    if best then select(best) end
end

local function render()
    local buf = state.buf
    local win = buf and vim.fn.bufwinid(buf) or -1
    if win == -1 then return end
    local w, h = api.nvim_win_get_width(win), api.nvim_win_get_height(win)

    -- Drop the header when the whole screen wouldn't fit
    local rows = build(w, true)
    if #rows > h or w < width(header[1]) + 2 then rows = build(w, false) end

    local block_w = {}
    for _, r in ipairs(rows) do
        if r.block then
            block_w[r.block] = math.max(block_w[r.block] or 0, width(r.text))
        end
    end

    local top = math.max(0, math.floor((h - #rows) / 2))
    local lines, marks, items = {}, {}, {}
    for _ = 1, top do lines[#lines + 1] = "" end
    for _, r in ipairs(rows) do
        local pad = math.max(0, math.floor(
                                 (w - (block_w[r.block] or width(r.text))) / 2))
        lines[#lines + 1] = r.text == "" and "" or
                                (string.rep(" ", pad) .. r.text)
        for _, hl in ipairs(r.hls) do
            marks[#marks + 1] = {#lines - 1, hl[2] + pad, hl[3] + pad, hl[1]}
        end
        for _, it in ipairs(r.items) do
            items[#items + 1] = {
                key = it.key,
                action = it.action,
                column = it.column or 0,
                line = #lines,
                kcol = it.kcol + pad,
                col = it.col + pad,
                ecol = it.ecol + pad
            }
        end
    end
    -- j/k walk down the left column, then the right one
    table.sort(items, function(a, b)
        if a.column ~= b.column then return a.column < b.column end
        return a.line < b.line
    end)

    vim.bo[buf].modifiable = true
    api.nvim_buf_set_lines(buf, 0, -1, false, lines)
    vim.bo[buf].modifiable = false
    api.nvim_buf_clear_namespace(buf, ns, 0, -1)
    for _, m in ipairs(marks) do
        api.nvim_buf_set_extmark(buf, ns, m[1], m[2],
                                 {end_col = m[3], hl_group = m[4]})
    end
    state.items = items
    -- After a shrink the old topline can leave the view scrolled past the content
    api.nvim_win_call(win, function()
        local topline = math.max(1, math.min(vim.fn.winsaveview().topline,
                                             #lines - h + 1))
        vim.fn.winrestview({topline = topline, leftcol = 0})
    end)
    select(math.min(state.sel, #items))
end

-- An action is a function, or a string: '<cmd>Cmd<cr>' and ':Cmd' run as Ex commands, and
-- anything else is typed as keys, with your mappings ('<leader>ff')
local function act(action)
    if type(action) == "function" then return action() end
    local cmd = action:match("^<[Cc][Mm][Dd]>(.-)<[Cc][Rr]>$") or
                    action:match("^:(.+)$")
    if cmd then
        local ok, err = pcall(vim.cmd --[[@as function]] , cmd)
        if not ok then vim.notify(err, vim.log.levels.ERROR) end
        return
    end
    api.nvim_feedkeys(vim.keycode(action), "m", false)
end

local function run(key)
    for _, it in ipairs(state.items) do
        if it.key == key then return act(it.action) end
    end
end

local function run_current()
    local it = state.items[state.sel]
    if it then act(it.action) end
end

-- ----------------------------------------------------------------------------
-- Buffer
-- ----------------------------------------------------------------------------

local function set_win_opts(win)
    -- [0] is `:setlocal`, so a file opened in this window gets your usual options back
    local wo = vim.wo[win][0]
    wo.number = false
    wo.relativenumber = false
    wo.signcolumn = "no"
    wo.foldcolumn = "0"
    wo.statuscolumn = ""
    wo.colorcolumn = ""
    wo.cursorline = false
    wo.cursorcolumn = false
    wo.list = false
    wo.spell = false
    wo.wrap = false
    wo.sidescrolloff = 0
    wo.fillchars = "eob: "
end

local function set_keymaps(buf)
    local map = function(lhs, rhs, desc)
        vim.keymap.set("n", lhs, rhs, {
            buffer = buf,
            nowait = true,
            silent = true,
            desc = desc
        })
    end
    for key in ("cC1234567890tnszpPS" .. config_keys):gmatch(".") do
        map(key, function() run(key) end, "Dashboard item " .. key)
    end
    map("j", function() move(1) end, "Next item")
    map("k", function() move(-1) end, "Previous item")
    map("<Down>", function() move(1) end, "Next item")
    map("<Up>", function() move(-1) end, "Previous item")
    map("<CR>", run_current, "Open item")
    for _, key in ipairs({
        "<ScrollWheelLeft>", "<ScrollWheelRight>", "<S-ScrollWheelUp>",
        "<S-ScrollWheelDown>", "zl", "zh", "zL", "zH"
    }) do map(key, "<Nop>", "No horizontal scroll") end
    map("e", "<cmd>enew<cr>", "New buffer")
    map("q", "<cmd>quit<cr>", "Quit")
end

local function set_autocmds(buf)
    local group = api.nvim_create_augroup("dashboard.buf", {clear = true})
    local au = function(event, opts)
        opts.group = group
        api.nvim_create_autocmd(event, opts)
    end
    au({"VimResized", "WinResized"}, {callback = render})
    au("DirChanged", {
        callback = function()
            load_data()
            render()
        end
    })
    au("CursorMoved", {buffer = buf, callback = snap})
    au("BufWipeout", {
        buffer = buf,
        callback = function()
            api.nvim_del_augroup_by_id(group)
            state = {items = {}, sel = 1}
        end
    })
end

function M.open()
    if state.buf and api.nvim_buf_is_valid(state.buf) then
        api.nvim_win_set_buf(0, state.buf)
    else
        local buf = api.nvim_create_buf(false, true)
        vim.bo[buf].bufhidden = "wipe"
        vim.bo[buf].filetype = "dashboard"
        api.nvim_buf_set_name(buf, "Dashboard")
        state.buf = buf
        api.nvim_win_set_buf(0, buf)
        set_keymaps(buf)
        set_autocmds(buf)
    end
    set_win_opts(api.nvim_get_current_win())
    load_data()
    state.sel = 1
    render()
end

-- Only take over the empty buffer a plain `nvim` starts with
local function should_open()
    if vim.fn.argc(-1) > 0 then return false end
    local buf = api.nvim_get_current_buf()
    if api.nvim_buf_get_name(buf) ~= "" or vim.bo[buf].modified then
        return false
    end
    local lines = api.nvim_buf_get_lines(buf, 0, -1, false)
    return #lines == 1 and lines[1] == ""
end

function M.setup()
    set_hl()
    local group = api.nvim_create_augroup("dashboard", {clear = true})
    api.nvim_create_autocmd("ColorScheme", {group = group, callback = set_hl})
    api.nvim_create_autocmd("VimEnter", {
        group = group,
        once = true,
        callback = function()
            if not should_open() then return end
            local empty = api.nvim_get_current_buf()
            M.open()
            if api.nvim_buf_is_valid(empty) then
                api.nvim_buf_delete(empty, {})
            end
        end
    })
    -- Scheduled so every UIEnter handler, including the one setting vim.g.startup_ms, has run
    api.nvim_create_autocmd("UIEnter", {
        group = group,
        once = true,
        callback = function() vim.schedule(render) end
    })
    api.nvim_create_user_command("Dashboard", M.open,
                                 {desc = "Open the dashboard"})
end

vim.keymap.set("n", "<leader>zz", "<cmd>Dashboard<cr>",
               {desc = "Open Dashboard"})

-- `...` is the module name under `require`, nil under `-u`/`dofile`/`:source`
if ... == nil then M.setup() end

return M
