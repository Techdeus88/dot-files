-- ============================================================================
-- STATUSLINE
-- ============================================================================

local api, fn, bo = vim.api, vim.fn, vim.bo
local get_opt = api.nvim_get_option_value

local PAD = ' '
local SEP = '%='
local SBAR = { '▔', '🮂', '🬂', '🮃', '▀', '▄', '▃', '🬭', '▂', '▁' }
local git_popup_win

local ORDER = {
    'pad',
    'git',
    'project',
    'path',
    'mod',
    'ro',
    'sep',
    'diag',
    'fileinfo',
    'pad',
    'scrollbar',
    'pad',
}

local icons = Config.icons
local ICON = {
    branch = { 'DiagnosticOk', icons.branch },
    fileinfo = { 'Keyword', icons.document },
    nomodifiable = { 'DiagnosticWarn', icons.bullet },
    modified = { 'DiagnosticError', icons.bullet },
    readonly = { 'DiagnosticWarn', icons.lock },
    error = { 'DiagnosticError', icons.error },
    warn = { 'DiagnosticWarn', icons.warning },
}

for k, v in pairs(ICON) do
    ICON[k] = Config.hl_str(v[1], v[2])
end

-- Word counts for prose buffers, recounted 500ms after the last edit: `wordcount()`
-- walks the whole buffer, too slow to run on every redraw
---@type { words: table<integer, integer>, timers: table<integer, uv.uv_timer_t> }
local wc_state = { words = {}, timers = {} }

local statusline_group = api.nvim_create_augroup('UserConfigStatusline', { clear = true })

api.nvim_create_autocmd({ 'TextChanged', 'TextChangedI', 'BufEnter' }, {
    group = statusline_group,
    callback = function(event)
        local buf = event.buf
        if not Config.nonprog_modes[bo[buf].filetype] then return end
        local timer = wc_state.timers[buf]
        if timer then
            timer:stop()
            timer:close()
        end
        wc_state.timers[buf] = vim.defer_fn(function()
            wc_state.timers[buf] = nil
            if not api.nvim_buf_is_valid(buf) then return end
            wc_state.words[buf] = api.nvim_buf_call(buf, function() return fn.wordcount().words end)
            vim.cmd('redrawstatus')
        end, 500)
    end,
})

api.nvim_create_autocmd({ 'BufWipeout', 'BufDelete' }, {
    group = statusline_group,
    callback = function(args)
        wc_state.words[args.buf] = nil
        local timer = wc_state.timers[args.buf]
        if timer then
            timer:stop()
            timer:close()
            wc_state.timers[args.buf] = nil
        end
    end,
})

vim.o.laststatus = 3

function Config.ui.show_git_popup()
    if git_popup_win and api.nvim_win_is_valid(git_popup_win) then
        api.nvim_win_close(git_popup_win, true)
        git_popup_win = nil
        return
    end

    local mouse = fn.getmousepos()
    local winid = mouse.winid

    if not api.nvim_win_is_valid(winid) then winid = api.nvim_get_current_win() end

    local root = api.nvim_win_call(winid, function()
        local fname = api.nvim_buf_get_name(0)
        return Config.get_path_root(fname)
    end)

    if not root then return end

    local state = Config.get_git_state(root)
    local remotes = Config.get_git_remotes(root)

    if not state then return end

    local tracking = state.upstream or '[NONE]'
    local remote_names

    if not remotes then
        remote_names = '[GIT ERROR]'
    elseif #remotes == 0 then
        remote_names = '[NONE]'
    else
        remote_names = table.concat(remotes, ', ')
    end

    local lines = {
        'TRACKING ' .. tracking,
        'REMOTES  ' .. remote_names,
    }

    local width = math.max(fn.strdisplaywidth(lines[1]), fn.strdisplaywidth(lines[2]))

    local buf = api.nvim_create_buf(false, true)
    api.nvim_buf_set_lines(buf, 0, -1, false, lines)
    bo[buf].modifiable = false
    bo[buf].bufhidden = 'wipe'

    git_popup_win = api.nvim_open_win(buf, false, {
        relative = 'mouse',
        anchor = 'SW',
        row = 0,
        col = 0,
        width = width,
        height = #lines,
        style = 'minimal',
        border = 'solid',
        focusable = false,
    })
end

function _G.StatuslineGitClick(_, _, button, _)
    if button ~= 'l' then return end
    Config.ui.show_git_popup()
    vim.cmd.redrawstatus()
end

-- utilities -----------------------------------------
local function concat(parts)
    local out, i = {}, 1
    for _, k in ipairs(ORDER) do
        local v = parts[k]
        if v and v ~= '' then
            out[i] = v
            i = i + 1
        end
    end
    return table.concat(out, ' ')
end

local function esc_str(str) return (str:gsub('([%(%)%%%+%-%*%?%[%]%^%$])', '%%%1')) end

local function file_icon(fname)
    local ok, real_icons = pcall(require, 'real-icons')
    -- Not installed yet (first start): no icon, rather than a nil in the concat
    if not ok then return '' end
    local icon_segment = real_icons.segment('file', fname, {
        filetype = bo.filetype,
        is_dir = false,
    })

    return Config.hl_str(icon_segment.hl, icon_segment.text) .. ' '
end

local function folder_icon(root)
    local ok, real_icons = pcall(require, 'real-icons')
    if not ok then return '' end
    local icon_segment = real_icons.segment('directory', root, {
        is_dir = true,
    })

    return Config.hl_str(icon_segment.hl, icon_segment.text) .. ' '
end

-- path and git info -----------------------------------------
local function git_popup_icon()
    local open = git_popup_win and api.nvim_win_is_valid(git_popup_win)

    return open and '󰘕' or '󰘖'
end

local function git_divergence(state)
    return Config.hl_str('String', '↑')
        .. (state.ahead or 0)
        .. ' '
        .. Config.hl_str('Number', '↓')
        .. (state.behind or 0)
end

local function git_widget(root)
    -- No state yet while the first `git status` runs in the background
    local state = Config.get_git_state(root)
    if not state then return '' end

    local status
    if state.oid == '(initial)' then
        status = (state.head or '') .. ' [UNBORN]'
    elseif state.head == '(detached)' then
        status = string.format('%s [DETACHED HEAD]', (state.oid or ''):sub(1, 7))
    else
        status = (state.head or '') .. ' ' .. git_divergence(state)
    end

    return table.concat({
        '%@v:lua.StatuslineGitClick@',
        ICON.branch,
        status,
        '  ',
        Config.hl_str('Comment', git_popup_icon()),
        '%T',
        '  ',
    })
end

local function project_widget(root, fname)
    local icon
    local project_path

    if not root then
        icon = folder_icon(fname)
        project_path = vim.fs.dirname(fname)
    else
        icon = folder_icon(root)
        project_path = vim.fs.basename(root)
    end

    return table.concat({
        ' ',
        icon,
        project_path,
        ' ›',
    })
end

local function path_widget(root, fname)
    local file_name = fn.fnamemodify(fname, ':t')

    if fname == '' then file_name = '[No Name]' end

    local pretty_fname = file_icon(fname) .. file_name
    if bo.buftype == 'help' then return pretty_fname end

    if root then
        local dir_path = fn.fnamemodify(fname, ':h') .. '/'
        dir_path = dir_path:gsub('^' .. esc_str(root) .. '/', '')
        return dir_path .. ' ' .. pretty_fname
    end

    return pretty_fname
end

local function fileinfo_widget(buf)
    local lines = Config.group_number(api.nvim_buf_line_count(buf), ',')
    local str = ICON.fileinfo .. ' '

    if not Config.nonprog_modes[bo[buf].filetype] then
        return str .. string.format('%3s lines', lines)
    end

    -- A selection is small and changes with every cursor move, so count it live
    if fn.mode():match('^[vV\22]') then
        local wc = fn.wordcount()
        local vlines = math.abs(fn.line('.') - fn.line('v')) + 1
        return str
            .. string.format(
                '%3s lines %3s words  %3s chars',
                Config.group_number(vlines, ','),
                Config.group_number(wc.visual_words or 0, ','),
                Config.group_number(wc.visual_chars or 0, ',')
            )
    end

    local words = wc_state.words[buf] or 0
    return str .. string.format('%3s lines  %3s words', lines, Config.group_number(words, ','))
end

-- diagnostics ---------------------------------------------
local function diagnostics_widget()
    if not Config.langs.diagnostics_available() then return '' end
    local diag_count = vim.diagnostic.count()
    local err, warn =
        string.format('%-3d', diag_count[1] or 0), string.format('%-3d', diag_count[2] or 0)

    return string.format(
        '%s %s  %s %s  ',
        ICON.error,
        Config.hl_str('StatusLine', err),
        ICON.warn,
        Config.hl_str('StatusLine', warn)
    )
end

-- scrollbar ---------------------------------------------
local function scrollbar_widget(win)
    local cur = api.nvim_win_get_cursor(win)[1]
    local total = api.nvim_buf_line_count(api.nvim_win_get_buf(win))
    local idx = math.floor((cur - 1) / total * #SBAR) + 1
    return Config.hl_str('Substitute', SBAR[idx]:rep(2))
end

function Config.sl_render()
    -- With a float focused (picker, notification, zen), keep describing the window you came from
    local win = vim.g.statusline_winid
    if
        api.nvim_win_get_config(win).relative ~= ''
        and Config.sl_win
        and api.nvim_win_is_valid(Config.sl_win)
    then
        win = Config.sl_win
    end
    local buf = api.nvim_win_get_buf(win)
    local curbuf_path = api.nvim_buf_get_name(buf)
    local root = (bo[buf].buftype == '' and Config.get_path_root(curbuf_path)) or nil
    if bo[buf].buftype ~= '' and bo[buf].buftype ~= 'help' then curbuf_path = bo[buf].filetype end

    local parts = {
        pad = PAD,
        path = path_widget(root, curbuf_path),
        project = project_widget(root, curbuf_path),
        git = root and git_widget(root) or '',
        mod = get_opt('modifiable', { buf = buf })
                and (get_opt('modified', { buf = buf }) and ICON.modified or ' ')
            or ICON.nomodifiable,
        ro = get_opt('readonly', { buf = buf }) and ICON.readonly or '',
        sep = SEP,
        diag = diagnostics_widget(),
        fileinfo = fileinfo_widget(buf),
        scrollbar = scrollbar_widget(win),
    }

    return concat(parts)
end

vim.o.statusline = '%!v:lua.Config.sl_render()'
