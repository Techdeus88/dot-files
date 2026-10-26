local leet_arg = 'leetcode.nvim'
return {
    { -- neogit (A git interface)
        'NeogitOrg/neogit',
        cmd = 'Neogit',
        keys = {
            { '<leader>ug', '<cmd>Neogit<cr>', desc = 'Toogle Neogit UI' },
        },
        config = function()
            require('neogit').setup({
                disable_context_highlighting = true,
                disable_insert_on_commit = 'auto',

                filewatcher = {
                    interval = 1000,
                    enabled = true,
                },

                graph_style = 'unicode',
                process_spinner = false,
                kind = 'replace',

                floating = {
                    relative = 'editor',
                    width = 0.6,
                    height = 0.4,
                    style = 'minimal',
                    border = 'rounded',
                },

                disable_line_numbers = true,
                disable_relative_line_numbers = true,
                console_timeout = 2000,
                auto_show_console = true,
                auto_close_console = true,
                notification_icon = '󰊢 ',

                status = {
                    show_head_commit_hash = true,
                    recent_commit_count = 10,
                    HEAD_padding = 10,
                    HEAD_folded = false,
                    mode_padding = 3,
                    mode_text = {
                        M = 'modified',
                        N = 'new file',
                        A = 'added',
                        D = 'deleted',
                        C = 'copied',
                        U = 'updated',
                        R = 'renamed',
                        T = 'changed',
                        DD = 'unmerged',
                        AU = 'unmerged',
                        UD = 'unmerged',
                        UA = 'unmerged',
                        DU = 'unmerged',
                        AA = 'unmerged',
                        UU = 'unmerged',
                        ['?'] = '',
                    },
                },

                commit_editor = {
                    kind = 'floating',
                    show_staged_diff = true,
                    staged_diff_split_kind = 'split',
                    spell_check = false,
                },

                commit_select_view = { kind = 'tab' },
                commit_view = { kind = 'vsplit', verify_commit = vim.fn.executable('gpg') == 1 },
                log_view = { kind = 'tab' },
                rebase_editor = { kind = 'auto' },
                reflog_view = { kind = 'tab' },
                merge_editor = { kind = 'auto' },
                preview_buffer = { kind = 'floating_console' },
                popup = { kind = 'split', show_title = false },
                stash = { kind = 'tab' },
                refs_view = { kind = 'tab' },

                signs = {
                    hunk = { '', '' },
                    item = { '', '' },
                    section = { '', '' },
                },

                integrations = {
                    telescope = false,
                    fzf_lua = false,
                    mini_pick = false,
                    snacks = true,
                },

                sections = {
                    sequencer = { folded = false, hidden = false },
                    untracked = { folded = false, hidden = false },
                    unstaged = { folded = false, hidden = false },
                    staged = { folded = false, hidden = false },
                    stashes = { folded = true, hidden = false },
                    recent = { folded = true, hidden = false },
                    rebase = { folded = true, hidden = false },
                },

                mappings = {
                    commit_editor = {
                        ['q'] = 'Close',
                        ['C'] = 'Submit',
                        ['X'] = 'Abort',
                    },
                    status = {
                        ['q'] = 'Close',
                        ['s'] = 'Stage',
                        ['u'] = 'Unstage',
                    },
                    popup = {
                        ['c'] = 'CommitPopup',
                        ['P'] = 'PushPopup',
                        ['p'] = 'PullPopup',
                    },
                },
            })
        end,
    },
    {
        'Imngzx/ascetic.nvim',
        event = { 'BufReadPost', 'BufNewFile' },
        config = function()
            local Ascetic = require('ascetic')

            Ascetic.setup({
                enabled = true,
                notify = function(msg)
                    require('snacks').notifier.notify(msg, 'warn', {
                        title = 'Ascetic',
                        id = 'ascetic_spam',
                    })
                end,
                smart_j_k = true,
                threshold = 10,
                timeout = 2000,
                message = function(key)
                    local insults = {
                        j = 'Down down down... use `C-d` bro!',
                        k = 'Up up up... use `C-u` instead!',
                    }
                    return insults[key] or ('Stop pressing `%s`!'):format(key)
                end,
            })
            vim.keymap.set(
                'n',
                '<leader>ta',
                require('ascetic').toggle,
                { desc = 'Toggle Ascetic' }
            )
        end,
    },
}
