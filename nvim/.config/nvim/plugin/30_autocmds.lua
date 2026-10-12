-- ================================
-- AUTOCOMMANDS
-- ================================

local augroup = vim.api.nvim_create_augroup('UserConfig', {})

-- Handled by Mini.basic
-- -- Yank highlight
-- -- Disable line numbers in terminal

-- Set filetype-specific settings
vim.api.nvim_create_autocmd('FileType', {
    group = augroup,
    pattern = { 'javascript', 'typescript', 'json', 'html', 'css' },
    callback = function()
        vim.opt_local.tabstop = 2
        vim.opt_local.shiftwidth = 2
    end,
})

vim.api.nvim_create_autocmd('FileType', {
    pattern = 'dir', -- The new filetype for the native directory viewer
    callback = function()
        vim.keymap.set('n', '<Esc>', ':bd<CR>', { buffer = true, silent = true })
    end,
})

-- netrw's built-in `%` opens new files in the netrw window instead of
-- respecting `netrw_browse_split`. Override it to open in the previous window.
vim.api.nvim_create_autocmd('FileType', {
    pattern = 'netrw',
    callback = function()
        vim.keymap.set('n', '%', function()
            local fname = vim.fn.input('Enter filename: ')
            if fname == '' then return end

            local dir = vim.b.netrw_curdir or vim.fn.getcwd()
            local path = dir .. '/' .. fname

            if vim.fn.filereadable(path) == 1 or vim.fn.isdirectory(path) == 1 then
                vim.notify('Already exists: ' .. fname, vim.log.levels.WARN)
                return
            end

            if fname:match('/$') then
                vim.fn.mkdir(path, 'p')
                vim.cmd('edit')
            else
                local f = io.open(path, 'w')
                if not f then
                    vim.notify('Failed to create: ' .. fname, vim.log.levels.ERROR)
                    return
                end
                f:close()

                local escaped = vim.fn.fnameescape(path)
                if vim.fn.winnr('#') == 0 then
                    vim.cmd('edit ' .. escaped)
                else
                    vim.cmd('wincmd p')
                    vim.cmd('edit ' .. escaped)
                end
            end
        end, {
            buffer = true,
            silent = true,
            noremap = true,
            desc = 'Create file in previous window',
        })
    end,
})

-- Auto-close terminal when process exits
vim.api.nvim_create_autocmd('TermClose', {
    group = augroup,
    callback = function(ev)
        if vim.v.event.status == 0 and vim.api.nvim_buf_is_valid(ev.buf) then
            vim.api.nvim_buf_delete(ev.buf, {})
        end
    end,
})

-- Auto-resize splits when window is resized
vim.api.nvim_create_autocmd('VimResized', {
    group = augroup,
    callback = function()
        local current = vim.api.nvim_get_current_tabpage()
        vim.cmd('tabdo wincmd =')
        vim.api.nvim_set_current_tabpage(current)
    end,
})

-- Create directories when saving files
vim.api.nvim_create_autocmd('BufWritePre', {
    group = augroup,
    callback = function()
        local dir = vim.fn.expand('<afile>:p:h')
        if vim.fn.isdirectory(dir) == 0 then vim.fn.mkdir(dir, 'p') end
    end,
})

-- Redraw the statusline: lsp changes, diagnostic changes, and new buffers
vim.api.nvim_create_autocmd(
    { 'LspAttach', 'LspDetach', 'DiagnosticChanged', 'BufEnter', 'DirChanged' },
    {
        group = augroup,
        callback = function() vim.cmd('redrawstatus') end,
    }
)
