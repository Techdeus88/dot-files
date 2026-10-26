vim.keymap.set('v', '<leader>ms', function()
    -- 1. Yank the current visual selection into the unnamed register
    vim.cmd('normal! "yy')

    -- 2. Ask the user for the desired filetype
    vim.ui.input({ prompt = 'Enter filetype (e.g., lua, python): ' }, function(ft)
        if not ft or ft == '' then return end

        -- 3. Create a new split buffer
        vim.cmd('vnew') -- Use 'new' for a horizontal split, 'vnew' for vertical

        -- 4. Set the buffer options (scratch buffer style)
        local bufnr = vim.api.nvim_get_current_buf()
        vim.bo[bufnr].filetype = ft
        vim.bo[bufnr].buftype = 'nofile'
        vim.bo[bufnr].bufhidden = 'hide'
        vim.bo[bufnr].swapfile = false

        -- 5. Paste the yanked text
        vim.cmd('normal! "yp')
        -- Delete the initial blank line created by opening a new buffer
        -- vim.cmd('1delete _')
    end)
end, { desc = 'Send visual selection to new filetype buffer' })

local function get_visual_selection_with_lines()
    -- Ensure marks are updated by exiting visual mode temporarily
    vim.api.nvim_feedkeys(vim.api.nvim_replace_termcodes('<ESC>', true, false, true), 'x', true)

    -- Get start and end positions (1-indexed for lines)
    local start_pos = vim.api.nvim_buf_get_mark(0, '<')
    local end_pos = vim.api.nvim_buf_get_mark(0, '>')

    local start_line = start_pos[1]
    local end_line = end_pos[1]

    -- Grab the actual text from the buffer
    local lines = vim.api.nvim_buf_get_lines(0, start_line - 1, end_line, false)

    -- Print line numbers for verification (or use them to pipe into your target buffer)
    print(string.format('Pasted from Line %d to %d', start_line, end_line))

    return lines, start_line, end_line
end

-- Keymap to trigger it in visual mode using <leader>cc
vim.keymap.set(
    'v',
    '<leader>mc',
    get_visual_selection_with_lines,
    { desc = 'Copy text and get line numbers' }
)
