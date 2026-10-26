return {
    { -- fff.nvim (File Finder)
        'dmtrKovalenko/fff.nvim',
        event = 'VeryLazy',
        build = function()
            -- downloads a prebuilt binary or falls back to cargo build
            require('fff.download').download_or_build_binary()
        end,
        -- Keymaps live in 'plugin/20_keymaps.lua' (`<leader><space>`, `<leader>f*`, `<leader>/`)
        opts = {
            prompt = '> ',
            layout = {
                height = 0.60,
                width = 0.85,
                prompt_position = 'top',
                preview_size = 0.45,
            },
            preview = {
                max_size = 15 * 1024 * 1024,
                chunk_size = 16384,
            },
            keymaps = {
                close = { '<Esc>', '<C-c>' },
                select = { '<CR>', '<C-o>' },
                move_up = { '<Up>', '<C-p>', '<C-k>' },
                move_down = { '<Down>', '<C-n>', '<C-j>' },
                preview_scroll_up = { '<C-u>', '<PageUp>' },
                preview_scroll_down = { '<C-d>', '<PageDown>' },
            },
        },
        config = function(_, opts)
            vim.g.fff = { lazy_sync = true }
            require('fff').setup(opts)
        end,
    },
    { -- obsidian.nvim (Note taking)
        'obsidian-nvim/obsidian.nvim',
        version = vim.version.range('*'),
        cmd = 'Obsidian',
        keys = {
            { '<leader>no', '<cmd>Obsidian open<cr>', desc = 'Obsidian Open' },
            { '<leader>nf', '<cmd>Obsidian quick_switch<cr>', desc = 'Obsidian Find Files' },
            { '<leader>nn', '<cmd>Obsidian new<CR>', desc = 'Obsidian New Note' },
            { '<leader>nw', '<cmd>Obsidian workspace<CR>', desc = 'Obsidian Workspace' },
        },
        dependencies = { { 'nvim-lua/plenary.nvim', branch = 'master' } },
        opts = {
            legacy_commands = false,
            workspaces = {
                {
                    name = 'techdeus',
                    path = '~/notes/techdeus',
                },
            },
            ui = {
                enable = false,
            },
        },
    },
    { -- vim-dadbod (DB, DBUI, DBCompletion)
        'kristijanhusak/vim-dadbod-ui',
        init = function()
            vim.g.dbs = {
                { name = 'app', url = 'sqlite3:' .. vim.fn.expand('~/lite/users.db') },
                { name = 'scratch', url = 'sqlite3:' .. vim.fn.expand('~/lite/scratch.sqlite3') },
            }
            vim.g.db_ui_use_nerd_fonts = 1
            -- db_ui removes these keys twice at startup (silently), so unless they are
            -- tables the second remove fails and leaves E716 "collapsed" in v:errmsg.
            -- A table only overrides the icons it names: these are its own defaults
            vim.g.db_ui_icons = { expanded = { db = '▾ 󰆼' }, collapsed = { db = '▸ 󰆼' } }
        end,
        cmd = 'DBUI',
        dependencies = {
            { 'tpope/vim-dadbod', lazy = true, ft = { 'sql', 'mysql', 'plsql' } },
            {
                'kristijanhusak/vim-dadbod-completion',
                ft = { 'sql', 'mysql', 'plsql' },
                lazy = true,
            },
        },
        config = false,
    },
}
