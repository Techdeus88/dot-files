-- ============================================================================
-- TERMINAL
-- ============================================================================

Config.ui.terminal_state = {
    buf = nil,
    win = nil,
}

local state = Config.ui.terminal_state

local function is_open() return state.win ~= nil and vim.api.nvim_win_is_valid(state.win) end

-- Function to explicitly close the terminal
function Config.ui.CloseFloatingTerminal()
    -- Cleared first: closing fires `WinLeave`, which calls back into here
    local win = state.win
    state.win = nil
    if win and vim.api.nvim_win_is_valid(win) then pcall(vim.api.nvim_win_close, win, false) end
end

--- A shell that exited leaves its buffer behind; only a live job counts
local function has_live_job(buf)
    local chan = vim.bo[buf].channel
    return chan > 0 and vim.fn.jobwait({ chan }, 0)[1] == -1
end

function Config.ui.FloatingTerminal()
    -- If terminal is already open, close it (toggle behavior)
    if is_open() then return Config.ui.CloseFloatingTerminal() end

    if state.buf and vim.api.nvim_buf_is_valid(state.buf) and not has_live_job(state.buf) then
        vim.api.nvim_buf_delete(state.buf, { force = true })
        state.buf = nil
    end

    local new_buf = not (state.buf and vim.api.nvim_buf_is_valid(state.buf))
    if new_buf then
        state.buf = vim.api.nvim_create_buf(false, true)
        vim.bo[state.buf].bufhidden = 'hide'
        -- Leaving the float (e.g. `<C-w>p`) hides it; `<Esc>` stays with the program inside
        vim.api.nvim_create_autocmd('WinLeave', {
            buffer = state.buf,
            callback = function() Config.ui.CloseFloatingTerminal() end,
        })
    end

    -- Calculate window dimensions
    local width = math.floor(vim.o.columns * 0.8)
    local height = math.floor(vim.o.lines * 0.8)

    state.win = vim.api.nvim_open_win(state.buf, true, {
        relative = 'editor',
        width = width,
        height = height,
        row = math.floor((vim.o.lines - height) / 2),
        col = math.floor((vim.o.columns - width) / 2),
        style = 'minimal',
        border = 'rounded',
    })
    vim.wo[state.win].winhighlight = 'Normal:FloatingTermNormal,FloatBorder:FloatingTermBorder'
    -- Set on each open: a colorscheme change clears them
    vim.api.nvim_set_hl(0, 'FloatingTermNormal', { bg = 'none' })
    vim.api.nvim_set_hl(0, 'FloatingTermBorder', { bg = 'none' })

    if new_buf then vim.fn.jobstart(vim.o.shell, { term = true }) end
    vim.cmd('startinsert')
end

-- Some terminals send `<C-_>` for `<C-/>`
for _, lhs in ipairs({ '<C-/>', '<C-_>' }) do
    vim.keymap.set(
        { 'n', 't' },
        lhs,
        Config.ui.FloatingTerminal,
        { silent = true, desc = 'Toggle floating terminal' }
    )
end
