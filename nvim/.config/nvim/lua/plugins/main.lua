return {
    { -- theme-loader.nvim (Dynamic colorscheme loader)
        'rafi/theme-loader.nvim',
        priority = 1000,
        lazy = false,
        config = function()
            require('theme-loader').setup({
                autostart = true,
                initial_colorscheme = 'gore',
                fallback_colorscheme = 'hellbound',
                cache_file_path = vim.fn.stdpath('state') .. '/theme.txt',
                theme_directory = vim.fn.stdpath('config') .. '/themes',
                json_file_path = nil,
            })
        end,
    },
    -- Colorschemes: lazy, so only the one theme-loader applies loads. Its
    -- `:colorscheme` loads the plugin shipping colors/<name> (packman's ColorSchemePre)
    { 'YedTheEmo/gore.nvim', lazy = true }, -- gore.nvim (colorscheme)
    { -- techbase.nvim (colorscheme; also hellbound, the fallback)
        'mcauley-penney/techbase.nvim',
        lazy = true,
        config = function()
            require('techbase').setup({
                italic_comments = false,
                transparent = false,
                hl_overrides = {},
            })
        end,
    },
    { -- interlinked.nvim (colorscheme)
        'daaanny90/interlinked.nvim',
        lazy = true,
        config = function()
            require('interlinked').setup({
                transparent = false,
                italic_comments = true,
                bold_keywords = true,
                terminal_colors = true,
                flicker = 'extreme', -- "extreme" | "full" | "subtle" | false
            })
        end,
    },
    { 'xero/miasma.nvim', lazy = true }, -- (colorscheme)
    { -- Real-icons.nvim (All SVG and real icons)
        'Mirsmog/real-icons.nvim',
        lazy = false,
        build = ':RealIcons install',
        dependencies = { 'nvim-mini/mini.nvim', 'folke/snacks.nvim' },
        opts = function()
            require('real-icons').setup({
                integrations = {
                    mini_files = true,
                    snacks_picker = true,
                },
            })
        end,
    },
    { -- snacks.nvim (Base modules including startup dashboard)
        'folke/snacks.nvim',
        lazy = false,
        priority = 800,
        modules = {
            kind = 'aggregate',
            animate = { enabled = false },
            bigfile = { enabled = true },
            bufdelete = { enabled = false },
            compat = { enabled = false },
            debug = { enabled = false },
            gh = { enabled = false },
            git = { enabled = false },
            gitbrowse = { enabled = false },
            health = { enabled = false },
            keymap = { enabled = false },
            lazygit = { enabled = false },
            meta = { enabled = false },
            notify = { enabled = false },
            profiler = { enabled = false },
            rename = { enabled = false },
            win = { enabled = false },
            explorer = { enabled = false, replace_netrw = false },
            dim = { enabled = true },
            words = { enabled = false },
            image = { enabled = false },
            indent = { enabled = false },
            input = { enabled = false },
            layout = { enabled = false },
            notifier = {
                enabled = true,
                style = 'minimal',
                top_down = true,
                -- Keep a row above the statusline free for ui2 messages ('cmdheight' is 0)
                margin = { top = 3, right = 1, bottom = 0 },
                -- tobira reports each key you already remapped at DEBUG on every start;
                -- it has no option to stop, so hide those here (other debug output stays)
                filter = function(notif)
                    local debug = notif.level == 'debug' or notif.level == vim.log.levels.DEBUG
                    return not (debug and tostring(notif.msg):find('^tobira:'))
                end,
            },
            quickfile = { enabled = true },
            scope = { enabled = false },
            scratch = { enabled = true },
            scroll = { enabled = false },
            statuscolumn = { enabled = false },
            terminal = { enabled = true },
            toggle = { enabled = true },
            zen = {
                enabled = true,
                -- Name the zen window (the label lives in plugin/00_globals.lua)
                on_open = function(win) vim.wo[win.win].winbar = Config.zen_winbar end,
                width = 85,
                backdrop = { transparent = true, blend = 20 },
                toggles = {
                    dim = false,
                    git_signs = true,
                    diagnostics = true,
                    inlay_hints = true,
                },
            },
            picker = {
                enabled = true,
                sources = {
                    projects = {
                        patterns = { '.git', 'Makefile', 'package.json', 'go.mod' },
                    },
                    files = {
                        hidden = true,
                        ignored = true,
                        win = {
                            input = {
                                keys = {
                                    ['<S-h>'] = 'toggle_hidden',
                                    ['<S-i>'] = 'toggle_ignored',
                                    ['<S-f>'] = 'toggle_follow',
                                },
                            },
                        },
                        exclude = {
                            '**/.git/*',
                            '**/node_modules/*',
                            '**/.yarn/cache/*',
                            '**/.yarn/install*',
                            '**/.yarn/releases/*',
                            '**/.pnpm-store/*',
                            '**/.idea/*',
                            '**/.DS_Store',
                            'build/*',
                            'coverage/*',
                            'dist/*',
                            'hodor-types/*',
                            '**/target/*',
                            '**/public/*',
                            '**/digest*.txt',
                            '**/.node-gyp/**',
                        },
                    },
                    grep = {
                        hidden = true,
                        ignored = true,
                        win = {
                            input = {
                                keys = {
                                    ['<S-h>'] = 'toggle_hidden',
                                    ['<S-i>'] = 'toggle_ignored',
                                    ['<S-f>'] = 'toggle_follow',
                                },
                            },
                        },
                        exclude = {
                            '**/.git/*',
                            '**/node_modules/*',
                            '**/.yarn/cache/*',
                            '**/.yarn/install*',
                            '**/.yarn/releases/*',
                            '**/.pnpm-store/*',
                            '**/.venv/*',
                            '**/.idea/*',
                            '**/.DS_Store',
                            '**/yarn.lock',
                            'build*/*',
                            'coverage/*',
                            'dist/*',
                            'certificates/*',
                            'hodor-types/*',
                            '**/target/*',
                            '**/public/*',
                            '**/digest*.txt',
                            '**/.node-gyp/**',
                        },
                    },
                    grep_buffers = {},
                    explorer = {
                        hidden = true,
                        ignored = true,
                        supports_live = true,
                        auto_close = true,
                        diagnostics = true,
                        diagnostics_open = false,
                        focus = 'list',
                        follow_file = true,
                        git_status = true,
                        git_status_open = false,
                        git_untracked = true,
                        jump = { close = true },
                        tree = true,
                        watch = true,
                        exclude = {
                            '.git',
                            '.pnpm-store',
                            '.venv',
                            '.DS_Store',
                            '**/.node-gyp/**',
                        },
                    },
                },
            },
            dashboard = {
                enabled = true,
                width = 66,
                preset = {
                    header = [[
████████╗███████╗ ██████╗██╗  ██╗██████╗ ███████╗██╗   ██╗███████╗
╚══██╔══╝██╔════╝██╔════╝██║  ██║██╔══██╗██╔════╝██║   ██║██╔════╝
   ██║   █████╗  ██║     ███████║██║  ██║█████╗  ██║   ██║███████╗
   ██║   ██╔══╝  ██║     ██╔══██║██║  ██║██╔══╝  ██║   ██║╚════██║
   ██║   ███████╗╚██████╗██║  ██║██████╔╝███████╗╚██████╔╝███████║
   ╚═╝   ╚══════╝ ╚═════╝╚═╝  ╚═╝╚═════╝ ╚══════╝ ╚═════╝ ╚══════╝]],

                    keys = {
                        {
                            icon = '􀀀 ',
                            key = 'p',
                            desc = 'Packman',
                            action = ':Packman',
                        },
                        {
                            icon = ' ',
                            key = 'f',
                            desc = 'Find File',
                            action = ":lua Snacks.dashboard.pick('files')",
                        },
                        {
                            icon = ' ',
                            key = 'n',
                            desc = 'New File',
                            action = ':ene | startinsert',
                        },
                        {
                            icon = ' ',
                            key = 'g',
                            desc = 'Find Text',
                            action = ":lua Snacks.dashboard.pick('live_grep')",
                        },
                        {
                            icon = ' ',
                            key = 's',
                            desc = 'Mini Sessions',
                            action = ':lua MiniSessions.select()',
                        },
                        {
                            icon = ' ',
                            key = 'r',
                            desc = 'Recent Files',
                            action = ":lua Snacks.dashboard.pick('oldfiles')",
                        },
                        {
                            icon = ' ',
                            key = 'c',
                            desc = 'Config',
                            action = ":lua Snacks.dashboard.pick('files', {cwd = vim.fn.stdpath('config')})",
                        },
                        {
                            icon = ' ',
                            key = 'C',
                            desc = 'Colorschemes',
                            action = function() Snacks.picker.colorschemes() end,
                        },
                        {
                            icon = ' ',
                            key = 'q',
                            desc = 'Quit',
                            action = ':qa',
                        },
                    },
                },
                sections = {
                    { section = 'header' },
                    {
                        pane = 2,
                        section = 'terminal',
                        cmd = 'colorscript -e random',
                        ttl = 0,
                        height = 5,
                        padding = 1,
                    },
                    {
                        section = 'keys',
                        gap = 1,
                        padding = 1,
                    },
                    function()
                        local M = require('packman').stats()
                        local ms = (math.floor(M.startup_ms * 100 + 0.5) / 100)
                        local icon = '⚡ '
                        return {
                            text = {
                                { icon .. 'Packman loaded ', hl = 'footer' },
                                {
                                    M.loaded_at_startup .. '/' .. M.total,
                                    hl = 'special',
                                },
                                { ' plugins in ', hl = 'footer' },
                                { ms .. 'ms', hl = 'special' },
                            },
                            align = 'center',
                        }
                    end,
                    {
                        pane = 2,
                        icon = ' ',
                        title = 'Projects',
                        section = 'projects',
                        indent = 2,
                        padding = 1,
                        dirs = function()
                            -- 1. Safely expand path anchors so Neovim translates them accurately
                            local dotfiles_dir = vim.fn.expand('~/.dotfiles')
                            local repos_base = vim.fn.expand('~/repos')

                            -- 2. Build the fd command
                            -- min-depth 1 --max-depth 1 searches exactly inside ~/repos/* without going deeper
                            local cmd = string.format(
                                'fd --type d --min-depth 1 --max-depth 1 --absolute-path . %s',
                                repos_base
                            )

                            -- 3. Run the shell query to grab the directory paths
                            local project_dirs = vim.fn.systemlist(cmd)

                            -- 4. Inject your ~/.dotfiles path directly into the front of the results array
                            table.insert(project_dirs, 1, dotfiles_dir)

                            return project_dirs
                        end,
                    },
                    {
                        pane = 2,
                        icon = ' ',
                        title = 'Recent Files',
                        section = 'recent_files',
                        indent = 2,
                        padding = 1,
                    },
                    {
                        pane = 2,
                        icon = ' ',
                        title = 'Git Status',
                        section = 'terminal',
                        enabled = function() return require('snacks').git.get_root() ~= nil end,
                        cmd = 'git status --short --branch --renames',
                        height = 5,
                        padding = 1,
                        ttl = 5 * 60,
                        indent = 3,
                    },
                    { section = 'startup', enabled = false },
                },
            },
        },
    },
    { -- mini.nvim (Base modules)
        'nvim-mini/mini.nvim',
        lazy = false,
        priority = 700,
        modules = {
            kind = 'per_module',
            animate = false,
            icons = false,
            sessions = {
                opts = { directory = vim.fn.stdpath('data') .. '/session', file = '' },
            },
            misc = {
                priority = 900,
                lazy = false,
                config = function()
                    local MiniMisc = require('mini.misc')
                    MiniMisc.setup()

                    Config.now = function(f) MiniMisc.safely('now', f) end

                    Config.later = function(f) MiniMisc.safely('later', f) end

                    Config.now_if_args = vim.fn.argc(-1) > 0 and Config.now or Config.later

                    Config.on_event = function(ev, f) MiniMisc.safely('event:' .. ev, f) end

                    Config.on_filetype = function(ft, f) MiniMisc.safely('filetype:' .. ft, f) end

                    MiniMisc.setup_auto_root(
                        { '.git', 'go.mod', 'package.json' },
                        function(path) return vim.fs.dirname(path) end
                    )
                    -- Restore latest cursor position on file open
                    MiniMisc.setup_restore_cursor()
                    -- Synchronize terminal emulator background with Neovim's background to remove
                    -- possibly different color padding around Neovim instance
                    MiniMisc.setup_termbg_sync()
                end,
            },
            -- smart-splits owns `<C-hjkl>`/`<M-hjkl>`; options live in 'plugin/10_options.lua'
            basics = false,
            extra = true,
            statuscolumn = {
                event = 'BufReadPre',
                config = function()
                    vim.o.signcolumn = 'yes:2'
                    local MiniStatusColumn = require('mini.statuscolumn')

                    -- Right-align every number, including the cursor line (built-in `%l`
                    -- left-aligns it with 'relativenumber'). Returns "ln "; the leading space
                    -- lives in the spec because `%{%...%}` drops leading whitespace.
                    Config.ui.statuscolumn_lnum = function()
                        local wo = vim.wo
                        if not (wo.number or wo.relativenumber) then return '' end
                        local digits = #tostring(vim.api.nvim_buf_line_count(0))
                        local width = math.max(wo.numberwidth - 1, digits)
                        -- Wrapped and virtual lines keep the width but show no number
                        if vim.v.virtnum ~= 0 then return string.rep(' ', width + 1) end

                        local relnum = vim.v.relnum
                        local show_rel = wo.relativenumber and relnum ~= 0
                        local lnum = show_rel and relnum or (wo.number and vim.v.lnum or 0)
                        return string.format('%' .. width .. 'd ', lnum)
                    end

                    -- Layout " ln <icon> ": number, then the 2-cell sign column (icon plus
                    -- padding), so no extra separator is needed
                    local spec = {
                        {
                            format = 'ls',
                            lnum = ' %{%v:lua.Config.ui.statuscolumn_lnum()%}',
                            sep = '',
                        },
                    }

                    MiniStatusColumn.setup({
                        content = MiniStatusColumn.gen_content.main(spec),
                    })
                end,
            },
            indentscope = {
                event = 'BufReadPre',
                config = function()
                    require('mini.indentscope').setup()
                    local f = function(ev) vim.b[ev.buf].miniindentscope_disable = true end
                    local no_scope = {
                        'aerial',
                        'dbui',
                        'help',
                        'markdown',
                        'NeogitStatus',
                        'qf',
                        'snacks_dashboard',
                        'snacks_terminal',
                        'trouble',
                        'lua',
                    }
                    Config.new_autocmd('FileType', no_scope, f, 'Disable indentscope')
                    Config.new_autocmd('TermOpen', '*', f, 'Disable indentscope')
                end,
            },
            pick = true,
            files = {
                event = 'VeryLazy',
                config = function()
                    local MiniFiles = require('mini.files')
                    MiniFiles.setup({ windows = { preview = false } })

                    local add_marks = function()
                        MiniFiles.set_bookmark('c', vim.fn.stdpath('config'), { desc = 'Config' })
                        local vimpack_plugins = vim.fn.stdpath('data') .. '/site/pack/core/opt'
                        MiniFiles.set_bookmark('p', vimpack_plugins, { desc = 'Plugins' })
                        MiniFiles.set_bookmark('w', vim.fn.getcwd, { desc = 'Working directory' })
                    end

                    Config.new_autocmd('User', 'MiniFilesExplorerOpen', add_marks, 'Add bookmarks')
                end,
            },
            -- gitsigns owns git hunks and signs
            diff = {
                event = { 'BufReadPost', 'BufNewFile' },
                config = function()
                    local mini_diff = require('mini.diff')

                    mini_diff.setup({
                        view = {
                            style = 'number',
                        },
                    })
                    vim.keymap.set(
                        'n',
                        '<leader>uo',
                        function() mini_diff.toggle_overlay(0) end,
                        { desc = 'Toggle diff' }
                    )
                end,
            },
            -- blink.cmp owns cmdline completion; the native wildmenu would fight it
            cmdline = { opts = { autocomplete = { enable = false } } },
            pairs = {
                event = { 'InsertEnter', 'CmdlineEnter' },
                opts = { modes = { command = true } },
            },
            git = true,
            align = true,
            bracketed = true,
            bufremove = true,
            trailspace = true,
            comment = {
                event = 'BufReadPre',
                opts = {
                    mappings = {
                        comment = 'gc',
                        comment_line = '<C-c>',
                        comment_visual = 'gc',
                        textobject = 'gc',
                    },
                },
            },
            input = true,
            jump = true,
            jump2d = { opts = {}, event = 'VeryLazy' },
            -- Shifted so `<M-hjkl>` stays with smart-splits resizing
            move = {
                opts = {
                    mappings = {
                        left = '<M-H>',
                        right = '<M-L>',
                        down = '<M-J>',
                        up = '<M-K>',
                        line_left = '<M-H>',
                        line_right = '<M-L>',
                        line_down = '<M-J>',
                        line_up = '<M-K>',
                    },
                },
            },
            hipatterns = {
                event = 'BufReadPre',
                config = function()
                    local hipatterns = require('mini.hipatterns')
                    local hi_words = require('mini.extra').gen_highlighter.words
                    hipatterns.setup({
                        highlighters = {
                            -- Highlight a fixed set of common words. Will be highlighted in any place,
                            -- not like "only in comments".
                            fixme = hi_words({ 'FIXME', 'Fixme', 'fixme' }, 'MiniHipatternsFixme'),
                            hack = hi_words({ 'HACK', 'Hack', 'hack' }, 'MiniHipatternsHack'),
                            todo = hi_words({ 'TODO', 'Todo', 'todo' }, 'MiniHipatternsTodo'),
                            note = hi_words({ 'NOTE', 'Note', 'note' }, 'MiniHipatternsNote'),

                            -- Highlight hex color string (#aabbcc) with that color as a background
                            hex_color = hipatterns.gen_highlighter.hex_color(),
                        },
                    })
                end,
            },
            ai = {
                event = 'VeryLazy',
                config = function()
                    local MiniAi = require('mini.ai')
                    MiniAi.setup({
                        -- 'mini.ai' can be extended with custom textobjects
                        custom_textobjects = {
                            -- Make `aB` / `iB` act on around/inside whole *b*uffer
                            B = require('mini.extra').gen_ai_spec.buffer(),
                            -- For more complicated textobjects that require structural awareness,
                            -- use tree-sitter. This example makes `aF`/`iF` mean around/inside function
                            -- definition (not call). See `:h MiniAi.gen_spec.treesitter()` for details.
                            F = MiniAi.gen_spec.treesitter({
                                a = '@function.outer',
                                i = '@function.inner',
                            }),
                        },

                        -- 'mini.ai' by default mostly mimics built-in search behavior: first try
                        -- to find textobject covering cursor, then try to find to the right.
                        -- Although this works in most cases, some are confusing. It is more robust to
                        -- always try to search only covering textobject and explicitly ask to search
                        -- for next (`an`/`in`) or last (`al`/`il`).
                        -- Try this. If you don't like it - delete next line and this comment.
                        search_method = 'cover',
                    })
                end,
            },
            operators = {
                event = 'VeryLazy',
                opts = {},
                config = function()
                    require('mini.operators').setup()
                    -- Create mappings for swapping adjacent arguments. Notes:
                    -- - Relies on `a` argument textobject from 'mini.ai'.
                    -- - It is not 100% reliable, but mostly works.
                    -- - It overrides `:h (` and `:h )`.
                    -- Explanation: `gx`-`ia`-`gx`-`ila` <=> exchange current and last argument
                    -- Usage: when on `a` in `(aa, bb)` press `)` followed by `(`.
                    vim.keymap.set('n', '(', 'gxiagxila', { remap = true, desc = 'Swap arg left' })
                    vim.keymap.set('n', ')', 'gxiagxina', { remap = true, desc = 'Swap arg right' })
                end,
            },
            splitjoin = {
                event = 'VeryLazy',
                opts = {},
            },
            surround = {
                event = 'VeryLazy',
                opts = {},
                -- Example usage (this may feel intimidating at first, but after practice it
                -- becomes second nature during text editing):
                -- - `saiw)` - *s*urround *a*dd for *i*nside *w*ord parenthesis (`)`)
                -- - `sdf`   - *s*urround *d*elete *f*unction call (like `f(var)` -> `var`)
                -- - `srb[`  - *s*urround *r*eplace *b*racket (any of [], (), {} with padded `[`
                -- - `sf*`   - *s*urround *f*ind right part of `*` pair (like bold in markdown)
                -- - `shf`   - *s*urround *h*ighlight current *f*unction call
                -- - `srn{{` - *s*urround *r*eplace *n*ext curly bracket `{` with padded `{`
                -- - `sdl'`  - *s*urround *d*elete *l*ast quote pair (`'`)
                -- - `vaWsa<Space>` - *v*isually select *a*round *W*ORD and *s*urround *a*dd
                --                    spaces (`<Space>`)
            },
            keymap = {
                event = 'VeryLazy',
                config = function()
                    local MiniKeymap = require('mini.keymap')
                    MiniKeymap.setup()
                    -- On `<CR>` try to accept current completion item, fall back to accounting
                    -- for pairs from 'mini.pairs'
                    MiniKeymap.map_multistep('i', '<CR>', { 'blink_accept', 'minipairs_cr' })
                    -- On `<BS>` just try to account for pairs from 'mini.pairs'
                    MiniKeymap.map_multistep('i', '<BS>', { 'minipairs_bs' })

                    -- Exit Insert mode with `jj` without delaying a single `j`
                    MiniKeymap.map_combo('i', 'jj', '<BS><BS><C-\\><C-n>')
                end,
            },
            map = {
                event = 'BufReadPost',
                config = function()
                    local map = require('mini.map')
                    map.setup({
                        -- Use Braille dots to encode text
                        symbols = { encode = map.gen_encode_symbols.dot('4x2') },
                        -- Show built-in search matches, gitsigns hunks, and diagnostic entries
                        integrations = {
                            map.gen_integration.builtin_search(),
                            map.gen_integration.gitsigns(),
                            map.gen_integration.diagnostic(),
                        },
                    })

                    -- Keep built-in navigation characters, but force a map refresh and center
                    -- the cursor (open enough folds) when jumping to a match
                    for _, key in ipairs({ 'n', 'N' }) do
                        local rhs = key
                            .. 'zzzv'
                            .. '<Cmd>lua MiniMap.refresh({}, { lines = false, scrollbar = false })<CR>'
                        vim.keymap.set('n', key, rhs, { desc = 'Search ' .. key .. ' (centered)' })
                    end

                    local map_map = function(suffix, call, desc)
                        vim.keymap.set(
                            'n',
                            '<Leader>uM' .. suffix,
                            '<Cmd>lua MiniMap.' .. call .. '<CR>',
                            { desc = desc }
                        )
                    end
                    map_map('f', 'toggle_focus()', 'Map Focus (toggle)')
                    map_map('r', 'refresh()', 'Map Refresh')
                    map_map('s', 'toggle_side()', 'Map Side (toggle)')
                    map_map('t', 'toggle()', 'Map Toggle')
                end,
            },
            visits = {
                event = 'VeryLazy',
                config = function()
                    -- Track and reuse file system visits. Every file/directory visit is persistently
                    -- tracked on disk to later reuse: show in special frecency order, etc. It also
                    -- supports adding labels to visited paths to quickly navigate between them.
                    -- Example usage:
                    -- - `<Leader>fv` - find across all visits
                    -- - `<Leader>vv` / `<Leader>vV` - add/remove special "core" label to current file
                    -- - `<Leader>vc` / `<Leader>vC` - show files with "core" label; all or added within
                    --   current working directory
                    --
                    -- See also:
                    -- - `:h MiniVisits-overview` - overview of how module works
                    -- - `:h MiniVisits-examples` - examples of common setups
                    local MiniVisits = require('mini.visits')
                    MiniVisits.setup()

                    local map_vis = function(keys, call, desc)
                        vim.keymap.set(
                            'n',
                            '<Leader>' .. keys,
                            '<Cmd>lua MiniVisits.' .. call .. '<CR>',
                            { desc = 'MiniVisits: ' .. desc }
                        )
                    end

                    -- Manual labels
                    map_vis('va', 'add_label()', 'Add label')
                    map_vis('vA', 'remove_label()', 'Remove label')
                    map_vis('vl', 'select_label("", "")', 'Select label (all)')
                    map_vis('vL', 'select_label()', 'Select label (cwd)')

                    -- Sort selects
                    local map_select = function(keys, desc, select_global, recency_weight)
                        vim.keymap.set('n', '<Leader>' .. keys, function()
                            local cwd = select_global and '' or vim.fn.getcwd()
                            local sort =
                                MiniVisits.gen_sort.default({ recency_weight = recency_weight })
                            MiniVisits.select_path(cwd, { sort = sort })
                        end, { desc = desc })
                    end
                    map_select('vr', 'Select recent (all)', true, 1)
                    map_select('vR', 'Select recent (cwd)', false, 1)
                    map_select('vf', 'Select frequent (all)', true, 0)
                    map_select('vF', 'Select frequent (cwd)', false, 0)
                end,
            },
            cursorword = true,
            statusline = false,
            tabline = false,
            starter = false,
            notify = false,
            hues = false,
            colors = false,
            clue = false,
            base16 = false,
            completion = false,
            snippets = false,
            test = false,
            deps = false,
            doc = false,
            fuzzy = false,
        },
    },
}
