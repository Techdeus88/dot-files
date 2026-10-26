return {
    {
        'rachartier/tiny-inline-diagnostic.nvim',
        event = { 'BufReadPre', 'BufNewFile' },
        opts = {
            preset = 'modern',

            -- Make diagnostic background transparent
            transparent_bg = false,

            -- Make cursorline background transparent for diagnostics
            transparent_cursorline = true,
        },
    },
    { -- folke/trouble.nvim
        'folke/trouble.nvim',
        cmd = { 'Trouble' },
        opts = {
            modes = {
                lsp = {
                    win = { position = 'right' },
                },
            },
        },
        keys = {
            { '<leader>ux', '<cmd>Trouble diagnostics toggle<cr>', desc = 'Diagnostics (Trouble)' },
            {
                '<leader>uX',
                '<cmd>Trouble diagnostics toggle filter.buf=0<cr>',
                desc = 'Buffer Diagnostics (Trouble)',
            },
            { '<leader>xs', '<cmd>Trouble symbols toggle<cr>', desc = 'Symbols (Trouble)' },
            {
                '<leader>xS',
                '<cmd>Trouble lsp toggle<cr>',
                desc = 'LSP references/definitions/... (Trouble)',
            },
            { '<leader>uL', '<cmd>Trouble loclist toggle<cr>', desc = 'Location List (Trouble)' },
            { '<leader>uQ', '<cmd>Trouble qflist toggle<cr>', desc = 'Quickfix List (Trouble)' },
        },
    },
    { -- blink.cmp (+ mini.snippets, friendly-snippets)
        'saghen/blink.cmp',
        version = vim.version.range('1.x'),
        dependencies = {
            'saghen/blink.lib',
            'rafamadriz/friendly-snippets',
            'moyiz/blink-emoji.nvim',
        },
        event = 'InsertEnter',
        -- build = function(_, done)
        --     require('blink.cmp')
        --         :build()
        --         :map(function() done(true) end)
        --         :catch(function(err) done(false, tostring(err)) end)
        -- end,
        config = function()
            local function get_lsp_completion_context(completion)
                local ok, source_name = pcall(
                    function() return vim.lsp.get_client_by_id(completion.client_id).name end
                )
                if not ok then return nil end

                if source_name == 'vtsls' then
                    return completion.detail
                elseif source_name == 'basedpyright' and completion.labelDetails ~= nil then
                    return completion.labelDetails.description
                elseif source_name == 'texlab' then
                    return completion.detail
                elseif source_name == 'clangd' then
                    local doc = completion.documentation
                    if doc == nil then return nil end

                    local import_str = doc.value:gsub('[\n]+', '')

                    local str = import_str:match('<(.-)>')
                    if str then return '<' .. str .. '>' end

                    str = import_str:match('["\'](.-)["\']')
                    if str then return '"' .. str .. '"' end

                    return nil
                end
            end
            -- Define language patterns to work better with 'friendly-snippets'
            local latex_patterns = { 'latex/**/*.json', '**/latex.json' }
            local lang_patterns = {
                tex = latex_patterns,
                plaintex = latex_patterns,
                -- Recognize special injected language of markdown tree-sitter parser
                markdown_inline = { 'markdown.json' },
            }

            local snippets = require('mini.snippets')
            local config_path = vim.fn.stdpath('config')

            snippets.setup({

                snippets = {
                    -- Always load 'snippets/global.json' from config directory
                    snippets.gen_loader.from_file(config_path .. '/snippets/global.json'),
                    -- Load from 'snippets/' directory of plugins, like 'friendly-snippets'
                    snippets.gen_loader.from_lang({ lang_patterns = lang_patterns }),
                },
                mappings = {
                    stop = '<C-c>',
                },
                expand = {
                    insert = function(snippet)
                        return require('mini.snippets').default_insert(snippet, {
                            empty_tabstop = '',
                            empty_tabstop_final = '†',
                        })
                    end,
                },
            })

            local cmp = require('blink.cmp')
            cmp.setup({
                signature = { enabled = true },
                sources = {
                    default = { 'lsp', 'path', 'snippets', 'buffer', 'emoji' },
                    per_filetype = {
                        opencode_ask = { 'lsp', 'buffer' },
                        sql = { 'dadbod', 'snippets', 'buffer' },
                        mysql = { 'dadbod', 'snippets', 'buffer' },
                        plsql = { 'dadbod', 'snippets', 'buffer' },
                    },
                    providers = {
                        dadbod = {
                            name = 'Dadbod',
                            module = 'vim_dadbod_completion.blink',
                        },
                        buffer = {
                            name = 'buffer',
                            max_items = 4,
                        },
                        emoji = {
                            name = 'Emoji',
                            module = 'blink-emoji',
                        },
                        lsp = {
                            name = 'LSP',
                            fallbacks = {},
                        },
                        path = {
                            name = 'path',
                            opts = {
                                get_cwd = function(_) return vim.fn.getcwd() end,
                            },
                        },
                        snippets = {
                            name = 'snippets',
                        },
                    },
                },
                keymap = {
                    ['<C-space>'] = { 'show', 'show_documentation', 'hide_documentation' },
                    ['<Tab>'] = {
                        function(blink)
                            if blink.snippet_active() then
                                return blink.accept()
                            else
                                return blink.select_and_accept()
                            end
                        end,
                        'snippet_forward',
                        'fallback',
                    },
                    ['<S-Tab>'] = { 'snippet_backward', 'fallback' },
                    ['<C-p>'] = { 'select_prev', 'fallback' },
                    ['<C-n>'] = { 'select_next', 'fallback' },
                    ['<C-b>'] = { 'scroll_documentation_up', 'fallback' },
                    ['<C-f>'] = { 'scroll_documentation_down', 'fallback' },
                    ['<Up>'] = { 'fallback' },
                    ['<Down>'] = { 'fallback' },
                },
                cmdline = {
                    keymap = {
                        ['<Tab>'] = { 'show_and_insert_or_accept_single', 'select_next' },
                        ['<C-p>'] = { 'select_prev', 'fallback' },
                        ['<C-n>'] = { 'select_next', 'fallback' },
                        ['<Up>'] = { 'fallback' },
                        ['<Down>'] = { 'fallback' },
                    },
                    completion = {
                        menu = { auto_show = true },
                    },
                },
                snippets = { preset = 'mini_snippets' },
                completion = {
                    keyword = {
                        range = 'full',
                    },
                    list = {
                        selection = { preselect = true, auto_insert = false },
                    },
                    documentation = {
                        window = {
                            border = 'rounded',
                            min_width = 20,
                            max_width = 100,
                        },
                        auto_show = true,
                        auto_show_delay_ms = 500,
                    },
                    menu = {
                        min_width = 34,
                        max_height = 10,
                        draw = {
                            treesitter = { 'lsp' },
                            align_to = 'cursor',
                            padding = 1,
                            gap = 3,
                            columns = {
                                { 'kind_icon', gap = 1, 'label' },
                                { 'label_description' },
                            },
                            components = {
                                kind_icon = {
                                    ellipsis = false,
                                    text = function(ctx) return ctx.kind_icon end,
                                    highlight = function(ctx) return 'BlinkCmpKind' .. ctx.kind end,
                                },
                                label = {
                                    width = {
                                        fill = true,
                                        max = 60,
                                    },
                                    text = function(ctx) return ctx.label .. ctx.label_detail end,
                                    highlight = function(ctx)
                                        local highlights = {
                                            {
                                                0,
                                                #ctx.label,
                                                group = ctx.deprecated
                                                        and 'BlinkCmpLabelDeprecated'
                                                    or 'BlinkCmpLabel',
                                            },
                                        }
                                        if ctx.label_detail then
                                            table.insert(highlights, {
                                                #ctx.label,
                                                #ctx.label + #ctx.label_detail,
                                                group = 'BlinkCmpLabelDetail',
                                            })
                                        end

                                        for _, idx in ipairs(ctx.label_matched_indices) do
                                            table.insert(
                                                highlights,
                                                { idx, idx + 1, group = 'BlinkCmpLabelMatch' }
                                            )
                                        end

                                        return highlights
                                    end,
                                },
                                label_description = {
                                    text = function(ctx)
                                        return get_lsp_completion_context(ctx.item)
                                    end,
                                    highlight = 'BlinkCmpLabelDescription',
                                },
                            },
                        },
                    },
                },
                appearance = {
                    nerd_font_variant = 'normal',
                    kind_icons = Config.kind_icons_spaced,
                    use_nvim_cmp_as_default = false,
                },
            })
        end,
    },
    { -- gitsigns.nvim (Git changes in the Gutter)
        'lewis6991/gitsigns.nvim',
        event = 'BufReadPre',
        config = function()
            require('gitsigns').setup({
                attach_to_untracked = false,
                preview_config = {
                    border = 'solid',
                    row = 1,
                    col = 1,
                },
                signcolumn = true,
                signs = {
                    change = { text = '┋' },
                },
                signs_staged = {
                    change = { text = '┋' },
                },
                update_debounce = 500,
            })
        end,
    },
    { -- aerial.nvim (symbols for a buffer via lsp)
        'stevearc/aerial.nvim',
        event = { 'BufReadPre', 'BufNewFile' },
        config = function()
            require('aerial').setup({
                close_automatic_events = {
                    'unfocus',
                    'switch_buffer',
                    'unsupported',
                },
                show_guides = false,
                guides = {
                    nested_top = ' │ ',
                    mid_item = ' ├─',
                    last_item = ' └─',
                    whitespace = '    ',
                },
                layout = {
                    placement = 'window',
                    close_on_select = false,
                    max_width = 45,
                    min_width = 25,
                },
                ignore = {
                    buftypes = {},
                },
                icons = Config.kind_icons,
                -- open_automatic = function()
                --     local aerial = require('aerial')
                --     return vim.api.nvim_win_get_width(0) > 80 and not aerial.was_closed()
                -- end,
            })
            vim.keymap.set(
                'n',
                '<leader>ua',
                '<cmd>AerialToggle<cr>',
                { silent = true, desc = 'Toggle Aerial' }
            )
        end,
    },
}
