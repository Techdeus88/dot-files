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
    return Config.hl_str('TabLineFill', '    ') .. table.concat(out) .. '%#TabLineFill#' .. tabs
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
-- Not plain `<Tab>`: it is `<C-i>` (jump forward) in terminals without CSI-u key encoding
vim.keymap.set('n', '<leader><Tab>', function() cycle(1) end, { desc = 'Next file (tabline)' })
vim.keymap.set(
    'n',
    '<leader><S-Tab>',
    function() cycle(-1) end,
    { desc = 'Previous file (tabline)' }
)

vim.o.showtabline = 2
vim.o.tabline = '%!v:lua.Config.tb_render()'
