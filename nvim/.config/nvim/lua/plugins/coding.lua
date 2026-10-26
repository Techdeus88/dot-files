return {
    { -- nvim-treesitter (Language Parsers)
        'nvim-treesitter/nvim-treesitter',
        dependencies = {
            'nvim-treesitter/nvim-treesitter-context',
            'nvim-treesitter/nvim-treesitter-textobjects',
        },
        build = ':TSUpdate',
        event = { 'BufReadPre', 'BufNewFile' },
        config = function()
            -- ================================
            -- Tree-sitter
            -- ================================
            -- Define languages which will have parsers installed and auto enabled
            -- After changing this, restart Neovim once to install necessary parsers. Wait
            -- for the installation to finish before opening a file for added language(s).
            local ts_languages = {
                'bash',
                'c',
                'comment',
                'cpp',
                'css',
                'diff',
                'dockerfile',
                'gitcommit',
                'git_config',
                'git_rebase',
                'go',
                'gomod',
                'gowork',
                'gosum',
                'html',
                'http',
                'javascript',
                'json',
                'latex',
                'lua',
                'luadoc',
                'luap',
                'make',
                'markdown',
                'markdown_inline',
                'printf',
                'python',
                'query',
                'regex',
                'rust',
                'ssh_config',
                'svelte',
                'typescript',
                'vim',
                'vimdoc',
                'yaml',
            }
            local ts_filetypes = {}
            for _, lang in ipairs(ts_languages) do
                for _, ft in ipairs(vim.treesitter.language.get_filetypes(lang)) do
                    table.insert(ts_filetypes, ft)
                end
            end

            local isnt_installed = function(lang)
                return #vim.api.nvim_get_runtime_file('parser/' .. lang .. '.*', false) == 0
            end
            local to_install = vim.tbl_filter(isnt_installed, ts_languages)
            if #to_install > 0 then require('nvim-treesitter').install(to_install) end

            -- Enable tree-sitter after opening a file for a target language
            local ts_start = function(ev) pcall(vim.treesitter.start, ev.buf) end
            Config.new_autocmd('FileType', ts_filetypes, ts_start, 'Start tree-sitter')

            -- The `FileType` that triggered loading has already fired, so start
            -- tree-sitter in buffers that are already open
            for _, buf in ipairs(vim.api.nvim_list_bufs()) do
                local ft = vim.bo[buf].filetype
                if vim.api.nvim_buf_is_loaded(buf) and vim.tbl_contains(ts_filetypes, ft) then
                    ts_start({ buf = buf })
                end
            end

            -- Fixed, small window: height changes between scopes read as flicker
            require('treesitter-context').setup({
                max_lines = 3,
                multiline_threshold = 1,
                trim_scope = 'outer',
                min_window_height = 20,
                mode = 'topline', -- scopes follow the window's top line, not each cursor move
            })
            vim.g._ts_force_sync_parsing = true
            vim.keymap.set(
                'n',
                '[T',
                function() require('treesitter-context').go_to_context(vim.v.count1) end,
                { silent = true, desc = 'Jump to upper context' }
            )
        end,
    },
    { -- narrowing: emacs like code narrowing
        'tkancf/narrowing-nvim',
        event = { 'BufReadPre', 'BufNewFile' },
        config = function()
            local narrowing = require('narrowing')
            narrowing.setup({
                window = { type = 'float', position = 'center', width = 0.70, height = 0.80 },
                sync_on_write = true,
                protect_original = true,
            })
        end,
    },
    { -- edit-code-block: narrow code down for focus & attention
        'dawsers/edit-code-block.nvim',
        event = { 'BufReadPre', 'BufNewFile' },
        config = function()
            require('ecb').setup({
                wincmd = 'vsplit',
            })
            vim.keymap.set(
                { 'n', 'v' },
                '<leader>me',
                '<cmd>EditCodeBlockSelection<cr>',
                { desc = 'Edit Code Block' }
            )
        end,
    },
    { -- grug-far.nvim (Search and Replace)
        'MagicDuck/grug-far.nvim',
        opts = { headerMaxWidth = 80 },
        cmd = { 'GrugFar', 'GrugFarWithin' },
        keys = {
            {
                '<leader>mg',
                function()
                    local grug = require('grug-far')
                    local ext = vim.bo.buftype == '' and vim.fn.expand('%:e')
                    grug.open({
                        transient = true,
                        prefills = {
                            filesFilter = ext and ext ~= '' and '*.' .. ext or nil,
                        },
                    })
                end,
                mode = { 'n', 'x' },
                desc = 'Search and Replace',
            },
        },
    },
    { -- codediff.nvim (Code Diffs)
        'esmuellert/codediff.nvim',
        cmd = 'CodeDiff',
        keys = {
            { '<leader>uc', '<cmd>CodeDiff<cr>', desc = 'CodeDiff' },
        },
        opts = {
            diff = {
                compute_moves = true,
                cycle_hunks_across_files = true,
                gutter_signs = true,
                highlight_added_deleted_files = true,
            },
            explorer = {
                view_mode = 'tree',
                auto_open_on_cursor = true,
                line_stats = { enabled = true },
            },
        },
    },
}
