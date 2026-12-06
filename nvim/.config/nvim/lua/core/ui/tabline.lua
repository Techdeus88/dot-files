-- ============================================================================
-- TABLINE
-- ============================================================================

local num_icons = {
    '󰎤 ',
    '󰎧 ',
    '󰎪 ',
    '󰎭 ',
    '󰎱 ',
    '󰎳 ',
    '󰎶 ',
    '󰎹 ',
    '󰎼 ',
    '󰽽 ',
}

-- Buffers that are actual files: listed, a normal buftype (quickfix, help,
-- terminal and plugin panes like Trouble set one) and a name
local function file_buffers()
    return vim.tbl_filter(
        function(buf)
            return vim.bo[buf].buflisted
                and vim.bo[buf].buftype == ''
                and vim.api.nvim_buf_get_name(buf) ~= ''
        end,
        vim.api.nvim_list_bufs()
    )
end

-- Always-visible base component: folder icon and the CWD's directory name only.
-- Its background is the tabline's, a couple of shades lighter, so it reads as
-- bleeding into the buffer items next to it.
local function set_base_hl()
    local function bg_of(name) return vim.api.nvim_get_hl(0, { name = name, link = false }).bg end
    local bg = bg_of('TabLineFill') or bg_of('Normal')
    local fg = vim.api.nvim_get_hl(0, { name = 'Normal', link = false }).fg
    if not bg then return vim.api.nvim_set_hl(0, 'TabLineBase', { link = 'TabLineFill' }) end
    -- Blend each channel 8% towards white
    local lighter = 0
    for shift = 16, 0, -8 do
        local c = math.floor(bit.band(bit.rshift(bg, shift), 0xff) * 0.92 + 255 * 0.08 + 0.5)
        lighter = lighter + bit.lshift(c, shift)
    end
    vim.api.nvim_set_hl(0, 'TabLineBase', { bg = lighter, fg = fg })
end

set_base_hl()

vim.api.nvim_create_autocmd('ColorScheme', {
    group = vim.api.nvim_create_augroup('UserConfigTablineBase', { clear = true }),
    callback = set_base_hl,
})

local function base()
    local cwd = vim.fn.getcwd()
    local dir = cwd == '/' and '~/' or vim.fn.fnamemodify(cwd, ':t')
    -- '%' is special in a tabline string
    return ('%%#TabLineBase#  󰉋 %s  '):format((dir:gsub('%%', '%%%%')))
end

function Config.tb_render()
    local current = vim.api.nvim_get_current_buf()
    local out = {}
    for i, buf in ipairs(file_buffers()) do
        local name = vim.fn.fnamemodify(vim.api.nvim_buf_get_name(buf), ':t')
        local hl = buf == current and '%#TabLineSel#' or '%#TabLine#'
        local icon = num_icons[i] or (tostring(i) .. ' ')
        local modified = vim.bo[buf].modified and '● ' or ''
        -- %<buf>@...@ ... %X makes the item clickable; the click handler gets the buffer number
        out[#out + 1] = ('%%%d@v:lua.Config.tb_click@%s %s%s %s%%X'):format(
            buf,
            hl,
            icon,
            name,
            modified
        )
    end
    -- With more than one tab page, show which one you're on at the right
    local tabs = vim.fn.tabpagenr('$') > 1
            and ('%%=%%#TabLineSel# tab %d/%d '):format(vim.fn.tabpagenr(), vim.fn.tabpagenr('$'))
        or ''
    return base() .. table.concat(out) .. '%#TabLineFill#' .. tabs
end

function Config.tb_click(buf, _, button, _)
    if not vim.api.nvim_buf_is_valid(buf) then return end
    if button == 'l' then
        vim.api.nvim_set_current_buf(buf)
    elseif button == 'm' then
        local ok, bufremove = pcall(require, 'mini.bufremove')
        if ok then
            bufremove.delete(buf)
        else
            vim.api.nvim_buf_delete(buf, {})
        end
    end
end

-- Close the tab if this is its only window (and not the last tab), otherwise
-- delete the buffer with 'mini.bufremove' to keep the window layout
local function smart_close_buffer()
    local is_normal = function(win) return vim.api.nvim_win_get_config(win).relative == '' end
    local wins = vim.tbl_filter(is_normal, vim.api.nvim_tabpage_list_wins(0))
    if #wins == 1 and vim.fn.tabpagenr('$') > 1 then
        vim.cmd('tabclose')
    else
        require('mini.bufremove').delete()
    end
end
vim.keymap.set('n', '<leader>bd', smart_close_buffer, { desc = 'Smart close buffer/tab' })

-- Cycle through the tabline's items, wrapping; from a non-file window (quickfix,
-- help) <Tab> goes to the first file and <S-Tab> to the last
local function cycle(step)
    local bufs = file_buffers()
    if #bufs == 0 then return end
    local at = vim.fn.index(bufs, vim.api.nvim_get_current_buf())
    local next_i = at < 0 and (step > 0 and 1 or #bufs) or ((at + step) % #bufs + 1)
    vim.api.nvim_set_current_buf(bufs[next_i])
end
-- Plain `<Tab>` is also `<C-i>` (jump forward) in terminals without CSI-u key encoding;
-- Ghostty sends CSI-u, so there both keys work
vim.keymap.set('n', '<Tab>', function() cycle(1) end, { desc = 'Next file (tabline)' })
vim.keymap.set('n', '<S-Tab>', function() cycle(-1) end, { desc = 'Previous file (tabline)' })
vim.keymap.set('n', '<leader><Tab>', function() cycle(1) end, { desc = 'Next file (tabline)' })
vim.keymap.set(
    'n',
    '<leader><S-Tab>',
    function() cycle(-1) end,
    { desc = 'Previous file (tabline)' }
)

vim.o.showtabline = 2
vim.o.tabline = '%!v:lua.Config.tb_render()'

-- Filetypes that get no tabline. Read on every check, so other files can add to it.
Config.ui = Config.ui or {}
Config.ui.tabline_ignore_ft = Config.ui.tabline_ignore_ft or { 'dashboard', 'snacks_dashboard' }

-- What showtabline was before an ignored buffer hid it; nil while nothing is hidden,
-- so a manual toggle in configs/init.lua is left alone
local tl_saved
local function tl_update()
    -- Floats (pickers, notifications) open over the window; keep its state under them
    if vim.api.nvim_win_get_config(0).relative ~= '' then return end
    local ignored = vim.tbl_contains(Config.ui.tabline_ignore_ft, vim.bo.filetype)
    if ignored and vim.o.showtabline ~= 0 then
        tl_saved, vim.o.showtabline = vim.o.showtabline, 0
    elseif not ignored and tl_saved then
        vim.o.showtabline, tl_saved = tl_saved, nil
    end
end

vim.api.nvim_create_autocmd({ 'BufEnter', 'WinEnter', 'FileType' }, {
    group = vim.api.nvim_create_augroup('UserConfigTabline', { clear = true }),
    callback = tl_update,
})
-- Loaded in `later` without file args, after the dashboard is already up
tl_update()
