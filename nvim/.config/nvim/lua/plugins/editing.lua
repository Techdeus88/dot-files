return {
    { -- Render markdown (all .md, .txt files)
        'MeanderingProgrammer/render-markdown.nvim',
        ft = { 'markdown', 'obsidian', 'opencode_output', 'Avante' },
        opts = {
            render_modes = true,
            restart_highlighter = false,
            sign = {
                enabled = false,
            },
            pipe_table = {
                border_enabled = false,
            },
            anti_conceal = {
                enabled = true,
            },
            heading = {
                sign = false,
                icons = {
                    '█ ',
                    '██ ',
                    '███ ',
                    '████ ',
                    '█████ ',
                    '██████ ',
                    '███████ ',
                },
                width = 'block',
                right_pad = 1,
                border_prefix = false,
                border = false,
            },
            bullet = {
                enabled = true,
                icons = { '•' },
                highlight = 'DiagnosticInfo',
            },
            code = {
                border = 'thin',
            },
            checkbox = {
                enabled = true,
                bullet = true,
                unchecked = { icon = '󱍫 ', highlight = 'DiagnosticInfo' },
                checked = { icon = '󱍧 ', highlight = 'DiagnosticOk' },
                custom = {
                    in_progress = {
                        raw = '[~]',
                        rendered = '󱍬 ',
                        highlight = 'DiagnosticInfo',
                    },
                    wont_do = { raw = '[>]', rendered = '󱍮 ', highlight = 'DiagnosticError' },
                    waiting = { raw = '[!]', rendered = '󱍥 ', highlight = 'DiagnosticWarn' },
                },
            },
        },
    },
    { -- Render markdown in the browser
        'iamcco/markdown-preview.nvim',
        cond = not vim.g.vscode,
        ft = 'markdown',
        build = function() vim.fn['mkdp#util#install']() end,
        config = function() vim.notify('Markdown Preview loaded on FileType markdown') end,
    },
    { -- yanky.nvim (Paste and Copy)
        'gbprod/yanky.nvim',
        event = 'VeryLazy',
        config = function()
            require('yanky').setup({
                highlight = { timer = 150 },
                ring = {
                    history_length = 1000,
                    storage = 'shada',
                    sync_with_numbered_registers = true,
                    cancel_event = 'update',
                    ignore_registers = { '_' },
                    filter = nil,
                },
                system_clipboard = {
                    sync_with_ring = true,
                },
            })

            vim.keymap.set(
                { 'n', 'x' },
                'y',
                function() return '<Plug>(YankyYank)' end,
                { expr = true }
            )
            vim.keymap.set(
                { 'n', 'x' },
                'p',
                function() return '<Plug>(YankyPutAfter)' end,
                { expr = true }
            )
            vim.keymap.set(
                { 'n', 'x' },
                'P',
                function() return '<Plug>(YankyPutBefore)' end,
                { expr = true }
            )
            vim.keymap.set(
                'n',
                '<C-p>',
                function() return '<Plug>(YankyCycleForward)' end,
                { expr = true }
            )
            vim.keymap.set(
                'n',
                '<C-n>',
                function() return '<Plug>(YankyCycleBackward)' end,
                { expr = true }
            )
            vim.keymap.set(
                { 'n', 'x' },
                '<leader>y',
                function() require('snacks.picker').yanky() end,
                { desc = 'Toggle Yank History' }
            )
        end,
    },
    { -- Atone: A plugin to manage undo history
        'XXiaoA/atone.nvim',
        cmd = { 'Atone' },
        ---@module "atone"
        ---@type AtoneConfig
        keys = {
            { '<leader>uu', '<cmd>Atone toggle<cr>', desc = 'Toggle Undotree (Atone)' },
        },
        opts = {
            layout = { direction = 'right', width = 0.35 },
        },
    },
    { -- Tobira: A plugin to help with better neovim habits
        'kamegoro/tobira.nvim',
        event = 'VeryLazy',
        config = function() require('tobira').setup() end,
    },
}
