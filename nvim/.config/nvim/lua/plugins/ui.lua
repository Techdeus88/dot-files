return {
    { -- tiny-cmdline.nvim (Change cmdline)
        'rachartier/tiny-cmdline.nvim',
        event = 'VeryLazy',
        config = function()
            vim.o.cmdheight = 0
            require('tiny-cmdline').setup({
                width = { value = '30%' },
                -- Blank cells instead of a line; keeps the padding and the title
                border = 'solid',
                native_types = {},
                title = { enabled = true },
                on_reposition = require('tiny-cmdline').adapters.blink,
            })
        end,
    },
    { -- which-key (Manage keymaps)
        'folke/which-key.nvim',
        event = 'VeryLazy',
        keys = {
            {
                '<leader>?',
                function() require('which-key').show({ global = false }) end,
                desc = 'Buffer Keymaps (which-key)',
            },
            {
                '<c-w><space>',
                function() require('which-key').show({ keys = '<c-w>', loop = true }) end,
                desc = 'Window Hydra Mode (which-key)',
            },
        },
        opts = {
            preset = 'helix',
            defaults = {},
            spec = {
                {
                    mode = { 'n', 'x' },
                    { '<leader>p', group = '+packman' },
                    { '<leader>t', group = '+tabs' },
                    { '<leader>d', group = '+database' },
                    { '<leader>f', group = '+file/find' },
                    { '<leader>g', group = '+git' },
                    { '<leader>l', group = '+lsp' },
                    { '<leader>n', group = '+notes' },
                    { '<leader>s', group = '+search' },
                    { '<leader>u', group = '+toggle' },
                    { '<leader>v', group = '+views' },
                    { '<leader>x', group = '+diagnostics/quickfix' },
                    { '[', group = 'prev' },
                    { ']', group = 'next' },
                    { 'g', group = 'goto' },
                    { 's', group = 'surround' },
                    { 'z', group = 'fold' },
                    {
                        '<leader>b',
                        group = '+buffer',
                        expand = function() return require('which-key.extras').expand.buf() end,
                    },
                    {
                        '<leader>w',
                        group = '+windows',
                        proxy = '<c-w>',
                        expand = function() return require('which-key.extras').expand.win() end,
                    },
                    -- better descriptions
                    { 'gx', desc = 'Open with system app' },
                },
            },
        },
    },
    { -- incline.nvim floating statusline, winbar or simple bar
        'b0o/incline.nvim',
        event = { 'BufReadPre', 'BufNewFile' },
        config = function()
            local Incline = require('incline')
            Incline.setup({
                render = function(props)
                    local function lsp_status()
                        local has = #vim.lsp.get_clients({ bufnr = props.buf }) > 0
                        return has and Config.icons.lsp or ''
                    end

                    local function formatter_status()
                        local has = Config.formatting
                            and #Config.formatting.list_formatters(props.buf) > 0
                        return has and Config.icons.formatter or ''
                    end

                    local function linter_status()
                        local has = Config.linting and #Config.linting.list_linters(props.buf) > 0
                        return has and Config.icons.linter or ''
                    end

                    local function session_status()
                        local session_path = vim.v.this_session
                        local session_name = ''
                        if session_path ~= '' then
                            -- Extracts only the filename without the path or extension (e.g., "my-project")
                            session_name = session_name .. vim.fn.fnamemodify(session_path, ':t:r')
                        end
                        local session_icon = '󰌶 '

                        if session_name == '' then return '' end
                        return session_icon .. session_name
                    end

                    local session_name = session_status()
                    local lsps = lsp_status()
                    local formatters = formatter_status()
                    local linters = linter_status()

                    return {
                        { session_name, gui = 'bold,italic' },
                        { ' ' },
                        { lsps, gui = 'italic' },
                        { ' ' },
                        { formatters, gui = 'italic' },
                        { ' ' },
                        { linters, gui = 'italic' },
                        { ' ' },
                        group = props.focused and 'ColorColumn' or 'SignColumn',
                    }
                end,
                ignore = {
                    -- only real files: no special buftype, a name, and not a scheme:// buffer
                    buftypes = function(bufnr, buftype)
                        local name = vim.api.nvim_buf_get_name(bufnr)
                        return buftype ~= '' or name == '' or name:match('^%w[%w+.-]*://') ~= nil
                    end,
                    filetypes = { 'help', 'qf', 'outline' },
                    floating_wins = true,
                    unlisted_buffers = true,
                    -- edgy panels are never the editor, even when they hold a file
                    wintypes = function(winid, wintype)
                        if wintype ~= '' then return true end
                        local edgy = package.loaded['edgy.editor']
                        return edgy ~= nil and edgy.get_win(winid) ~= nil
                    end,
                },
                window = {
                    margin = {
                        horizontal = 1,
                        vertical = 2,
                    },
                    options = {
                        signcolumn = 'no',
                        wrap = false,
                    },
                    overlap = {
                        borders = true,
                        statusline = false,
                        tabline = false,
                        winbar = false,
                    },
                    padding = 1,
                    padding_char = ' ',
                    placement = {
                        horizontal = 'right',
                        vertical = 'top',
                    },
                    width = 'fit',
                },
            })
        end,
    },
    { -- Smart Splits: manage windows
        'smart-splits-nvim/smart-splits.nvim',
        version = vim.version.range('3'),
        event = 'VeryLazy',
        -- optional: install a backend
        dependencies = {
            'smart-splits-nvim/backend-ghostty',
        },
        config = function()
            require('smart-splits-backend-ghostty').setup({})
            require('smart-splits').setup({
                mux = {
                    backend = 'smart-splits-backend-ghostty',
                },
                move = {
                    at_edge = 'stop',
                },
            })
        end,
    },
    { -- edgy.nvim (Window/Layout management)
        'folke/edgy.nvim',
        event = 'VeryLazy',
        keys = {
            {
                '<leader>ue',
                function() require('edgy').toggle() end,
                desc = 'Edgy Toggle',
            },
            { '<leader>uE', function() require('edgy').select() end, desc = 'Edgy Select Window' },
        },
        init = function()
            -- edgy only titles its own panels; label the main editor windows ourselves
            vim.api.nvim_create_autocmd({ 'BufWinEnter', 'WinNew', 'WinClosed' }, {
                group = vim.api.nvim_create_augroup('edgy-main-winbar', {}),
                callback = vim.schedule_wrap(function()
                    local ok, editor = pcall(require, 'edgy.editor')
                    if not ok then return end
                    -- same pieces as edgy's panel winbar: open icon, then ' ' .. title
                    -- local label = '%#EdgyWinBar#%=%#EdgyIconActive#'
                    --     .. require('edgy.config').icons.open
                    --     .. '%#EdgyTitle# Techdeus%#EdgyWinBar#%='
                    local label = '%#EdgyWinBar#%#EdgyIconActive#'
                        .. require('edgy.config').icons.open
                        .. '%#EdgyTitle# Techdeus%#EdgyWinBar#'
                    for win in pairs(editor.list_wins().main) do
                        local wo = vim.wo[win]
                        if vim.bo[vim.api.nvim_win_get_buf(win)].buftype == '' then
                            wo.winbar = label
                        elseif wo.winbar == label then
                            wo.winbar = ''
                        end
                    end
                end),
            })
        end,
        opts = function()
            local function trouble(mode, pos)
                return function(_, win)
                    local t = vim.w[win].trouble
                    return t
                        and t.mode == mode
                        and t.position == pos
                        and t.type == 'split'
                        and t.relative == 'editor'
                        and not vim.w[win].trouble_preview
                end
            end
            return {
                -- sizes below 1 are a fraction of the editor
                options = {
                    bottom = { size = 10 },
                    right = { size = 0.35 },
                },
                animate = { enabled = false },
                right = {
                    {
                        title = 'Claude',
                        ft = 'claude-code',
                        open = 'ClaudeCode',
                    },
                    {
                        title = 'Copilot',
                        ft = 'copilot-chat',
                        open = 'CopilotChat',
                    },
                    {
                        title = 'Database',
                        ft = 'dbui',
                        open = 'DBUI',
                    },
                    {
                        title = 'Grug Far',
                        ft = 'grug-far',
                        open = function() require('grug-far').open() end,
                    },
                    {
                        title = 'Symbols',
                        ft = 'trouble',
                        filter = trouble('symbols', 'right'),
                        open = 'Trouble symbols toggle win.position=right',
                    },
                    {
                        title = 'Outline',
                        ft = 'aerial',
                        open = 'AerialToggle',
                    },
                },
                bottom = {
                    {
                        title = 'Diagnostics',
                        ft = 'trouble',
                        filter = trouble('diagnostics', 'bottom'),
                        open = 'Trouble diagnostics toggle win.position=bottom',
                    },
                    {
                        title = 'References',
                        ft = 'trouble',
                        filter = trouble('lsp', 'bottom'),
                        open = 'Trouble lsp toggle win.position=bottom',
                    },
                    { title = 'QuickFix', ft = 'qf', open = 'copen' },
                    { title = 'DB Results', ft = 'dbout' },
                    {
                        title = 'Help',
                        ft = 'help',
                        filter = function(buf) return vim.bo[buf].buftype == 'help' end,
                        open = 'help',
                    },
                    {
                        title = 'Terminal',
                        ft = 'snacks_terminal',
                        filter = function(_, win)
                            local s = vim.w[win].snacks_win
                            return s and s.position == 'bottom' and s.relative == 'editor'
                        end,
                        open = function() require('snacks').terminal.toggle() end,
                    },
                },
                keys = {
                    ['<c-Right>'] = function(win) win:resize('width', 2) end,
                    ['<c-Left>'] = function(win) win:resize('width', -2) end,
                    ['<c-Up>'] = function(win) win:resize('height', 2) end,
                    ['<c-Down>'] = function(win) win:resize('height', -2) end,
                },
            }
        end,
    },
    { -- edgy-group.nvim (Window Management with Groupings)
        'lucobellic/edgy-group.nvim',
        dependencies = { 'folke/edgy.nvim' },
        event = 'VeryLazy',
        init = function()
            local follow = { dbout = 'd', qf = 's', ['grug-far'] = 's', ['claude-code'] = 'a' }
            vim.api.nvim_create_autocmd('FileType', {
                group = vim.api.nvim_create_augroup('edgy-group-follow', {}),
                pattern = vim.tbl_keys(follow),
                callback = function(ev)
                    vim.schedule(
                        function()
                            require('edgy-group').open_groups_by_key(
                                follow[ev.match],
                                { toggle = false }
                            )
                        end
                    )
                end,
            })
        end,
        keys = (function()
            local function mode(key, desc)
                return {
                    '<leader>w' .. key,
                    function() require('edgy-group').open_groups_by_key(key) end,
                    desc = 'Mode: ' .. desc,
                }
            end
            return {
                mode('a', 'AI'), -- Claude right
                mode('c', 'Copilot'), -- Copilot right
                mode('d', 'Data lab'), -- DBUI right + results bottom
                mode('o', 'Code nav'), -- symbols right + references bottom
                mode('x', 'Triage'), -- diagnostics bottom
                mode('s', 'Search'), -- grug-far right + quickfix bottom
                mode('t', 'Terminal'),
                { '<A-]>', '<cmd>EdgyGroupNext right<cr>', desc = 'Next right group' },
                { '<A-[>', '<cmd>EdgyGroupPrev right<cr>', desc = 'Prev right group' },
                { '<A-}>', '<cmd>EdgyGroupNext bottom<cr>', desc = 'Next bottom group' },
                { '<A-{>', '<cmd>EdgyGroupPrev bottom<cr>', desc = 'Prev bottom group' },
                { '<leader>wg', '<cmd>EdgyGroupSelect<cr>', desc = 'Pick group' },
                {
                    '<leader>wz',
                    function() require('edgy').close() end,
                    desc = 'Close all edgebars',
                },
            }
        end)(),
        opts = {
            groups = {
                right = {
                    { icon = '󰚩', titles = { 'Claude' }, pick_key = 'a' },
                    { icon = '', titles = { 'Copilot' }, pick_key = 'c' },
                    { icon = '', titles = { 'Database' }, pick_key = 'd' },
                    { icon = '', titles = { 'Grug Far' }, pick_key = 's' },
                    { icon = '', titles = { 'Symbols' }, pick_key = 'o' },
                },
                bottom = {
                    -- a title must belong to one group per edge: opening a group closes every other group's titles
                    { icon = '', titles = { 'Diagnostics' }, pick_key = 'x' },
                    { icon = '', titles = { 'QuickFix' }, pick_key = 's' },
                    { icon = '', titles = { 'References' }, pick_key = 'o' },
                    { icon = '', titles = { 'DB Results' }, pick_key = 'd' },
                    { icon = '', titles = { 'Terminal' }, pick_key = 't' },
                    { icon = '󰋖', titles = { 'Help' }, pick_key = 'h' },
                },
            },
            statusline = { clickable = true, colored = true, separators = { ' ', ' ' } },
        },
    },
    { -- screenkey.nvim (Key presses seen)
        'NStefan002/screenkey.nvim',
        version = 'main',
        cmd = 'Screenkey',
        opts = {
            win_opts = { row = 8, border = 'rounded' },
            keys = {
                ['<ESC>'] = '⎋',
                ['<BS>'] = '󰌥',
                ['<DEL>'] = '⌦',
                ['CTRL'] = '⌃',
                ['ALT'] = '⌥',
                ['SUPER'] = '⌘',
            },
        },
    },
}
