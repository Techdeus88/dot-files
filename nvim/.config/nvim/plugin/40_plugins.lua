-- ================================
-- PLUGINS
-- ================================

local add = vim.pack.add

local now, now_if_args, later = Config.now, Config.now_if_args, Config.later

-- ================================
-- Plugins
-- =================================
now(function() -- theme
    -- ================================
    -- Theme & transparency
    -- ================================
    vim.cmd('colorscheme catppuccin')
    vim.api.nvim_set_hl(0, 'Normal', { bg = 'none' })
    vim.api.nvim_set_hl(0, 'NormalNC', { bg = 'none' })
    vim.api.nvim_set_hl(0, 'EndOfBuffer', { bg = 'none' })
    vim.api.nvim_set_hl(0, 'NormalFloat', { bg = 'none' })
    vim.api.nvim_set_hl(0, 'FloatBorder', { bg = 'none' })
    vim.api.nvim_set_hl(0, 'SignColumn', { bg = 'none' })
    vim.api.nvim_set_hl(0, 'StatusLine', { bg = 'none' })
    vim.api.nvim_set_hl(0, 'StatusLineNC', { bg = 'none' })
    vim.api.nvim_set_hl(0, 'TabLine', { bg = 'none' })
    vim.api.nvim_set_hl(0, 'TabLineFill', { bg = 'none', fg = '#767676' })
    vim.api.nvim_set_hl(0, 'TabLineSel', { bg = 'none' })
    vim.api.nvim_set_hl(0, 'ColorColumn', { bg = 'none' })
end)

now(function() -- mini.basics
    local MiniBasics = require('mini.basics')
    MiniBasics.setup({
        -- Manage options in 'plugin/10_options.lua' for didactic purposes
        options = { basic = false },
        mappings = {
            -- Create `<C-hjkl>` mappings for window navigation
            windows = true,
            -- Create `<M-hjkl>` mappings for navigation in Insert and Command modes
            move_with_alt = true,
        },
    })
end)
now(function() -- mini.icons
    local ext3_blocklist = { scm = true, txt = true, yml = true }
    local ext4_blocklist = { json = true, yaml = true }

    local MiniIcons = require('mini.icons')
    MiniIcons.setup({
        use_file_extension = function(ext, _)
            return not (ext3_blocklist[ext:sub(-3)] or ext4_blocklist[ext:sub(-4)])
        end,
    })
    later(MiniIcons.mock_nvim_web_devicons)
    later(MiniIcons.tweak_lsp_kind)
end)
now(function() require('mini.sessions').setup() end)
now(function() -- mini.starter
    local MiniStarter = require('mini.starter')
    MiniStarter.setup({
        evaluate_single = true,
        items = {
            MiniStarter.sections.builtin_actions(),
            MiniStarter.sections.sessions(5, true),
            MiniStarter.sections.recent_files(10, false),
            MiniStarter.sections.recent_files(10, true),
        },
        content_hooks = {
            MiniStarter.gen_hook.adding_bullet(),
            MiniStarter.gen_hook.indexing('all', { 'Builtin actions' }),
            MiniStarter.gen_hook.aligning('center', 'center'),
            MiniStarter.gen_hook.padding(3, 2),
        },
    })
end)
now(function() -- mini.statuscolumn
    local MiniStatusColumn = require('mini.statuscolumn')

    -- Right-align every number, including the cursor line (built-in `%l`
    -- left-aligns it with 'relativenumber'). Returns "ln "; the leading space
    -- lives in the spec because `%{%...%}` drops leading whitespace.
    Config.statuscolumn_lnum = function()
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
            lnum = ' %{%v:lua.Config.statuscolumn_lnum()%}',
            sep = '',
        },
    }
    MiniStatusColumn.setup({ content = MiniStatusColumn.gen_content.main(spec) })
end)

now_if_args(function() -- mini.files
    local MiniFiles = require('mini.files')
    MiniFiles.setup({ windows = { preview = true } })

    local add_marks = function()
        MiniFiles.set_bookmark('c', vim.fn.stdpath('config'), { desc = 'Config' })
        local vimpack_plugins = vim.fn.stdpath('data') .. '/site/pack/core/opt'
        MiniFiles.set_bookmark('p', vimpack_plugins, { desc = 'Plugins' })
        MiniFiles.set_bookmark('w', vim.fn.getcwd, { desc = 'Working directory' })
    end
    Config.new_autocmd('User', 'MiniFilesExplorerOpen', add_marks, 'Add bookmarks')
end)
now_if_args(function() -- mini.misc
    -- Makes `:h MiniMisc.put()` and `:h MiniMisc.put_text()` public
    local MiniMisc = require('mini.misc')
    MiniMisc.setup()
    -- Change current working directory based on the current file path. It
    -- searches up the file tree until the first root marker ('.git' or 'Makefile')
    -- and sets their parent directory as a current directory.
    -- This is helpful when simultaneously dealing with files from several projects.
    MiniMisc.setup_auto_root(
        { '.git', 'go.mod', 'package.json' },
        function(path) return vim.fs.dirname(path) end
    )
    -- Restore latest cursor position on file open
    MiniMisc.setup_restore_cursor()
    -- Synchronize terminal emulator background with Neovim's background to remove
    -- possibly different color padding around Neovim instance
    MiniMisc.setup_termbg_sync()
end)
now_if_args(function() -- treesitter
    -- Define hook to update tree-sitter parsers after plugin is updated
    local ts_update = function() vim.cmd('TSUpdate') end
    Config.on_packchanged('nvim-treesitter', { 'update' }, ts_update, ':TSUpdate')

    add({
        'https://github.com/nvim-treesitter/nvim-treesitter',
        'https://github.com/nvim-treesitter/nvim-treesitter-textobjects',
    })

    -- Define languages which will have parsers installed and auto enabled
    -- After changing this, restart Neovim once to install necessary parsers. Wait
    -- for the installation to finish before opening a file for added language(s).
    local languages = {
        -- These are already pre-installed with Neovim. Used as an example.
        'lua',
        'vimdoc',
        'markdown',
        'bash',
        'c',
        'html',
        'json',
        'lua',
        'luap',
        'query',
        'regex',
        'vim',
        'vimdoc',
        'yaml',
        'rust',
        'go',
        'gomod',
        'gowork',
        'gosum',
    }
    local isnt_installed = function(lang)
        return #vim.api.nvim_get_runtime_file('parser/' .. lang .. '.*', false) == 0
    end
    local to_install = vim.tbl_filter(isnt_installed, languages)
    if #to_install > 0 then require('nvim-treesitter').install(to_install) end

    -- Enable tree-sitter after opening a file for a target language
    local filetypes = {}
    for _, lang in ipairs(languages) do
        for _, ft in ipairs(vim.treesitter.language.get_filetypes(lang)) do
            table.insert(filetypes, ft)
        end
    end
    local ts_start = function(ev) vim.treesitter.start(ev.buf) end
    Config.new_autocmd('FileType', filetypes, ts_start, 'Start tree-sitter')
end)
now_if_args(function() -- LSP related
    add({ 'https://github.com/j-hui/fidget.nvim' })
    add({ 'https://github.com/aznhe21/actions-preview.nvim' })

    require('fidget').setup({})

    -- Code actions are mapped on `<Leader>la` in 'plugin/50_lsp.lua'
    require('actions-preview').setup({
        diff = {
            algorithm = 'patience',
            ignore_whitespace = true,
        },
    })
end)
now_if_args(function() -- blink completion
    add({ 'https://github.com/saghen/blink.lib' })
    add({ 'https://github.com/saghen/blink.cmp' })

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
    })

    local cmp = require('blink.cmp')
    cmp.build():pwait()
    cmp.setup({
        snippets = { preset = 'mini_snippets' },
        signature = { enabled = true },
        appearance = {
            use_nvim_cmp_as_default = false,
            nerd_font_variant = 'normal',
        },
        sources = {
            default = { 'lsp', 'path', 'snippets', 'buffer' },
        },
        keymap = {
            ['<C-f>'] = {},
        },
        -- Command line completion is owned by 'mini.cmdline'
        cmdline = { enabled = false },
        completion = {
            menu = {
                border = nil,
                scrolloff = 1,
                scrollbar = false,
                draw = {
                    columns = {
                        { 'kind_icon' },
                        { 'label', 'label_description', gap = 1 },
                        { 'kind' },
                        { 'source_name' },
                    },
                },
            },
            documentation = {
                window = {
                    border = nil,
                    scrollbar = false,
                    winhighlight = 'Normal:BlinkCmpDoc,FloatBorder:BlinkCmpDocBorder,EndOfBuffer:BlinkCmpDoc',
                },
                auto_show = true,
                auto_show_delay_ms = 500,
            },
        },
    })
end)

later(function() require('mini.extra').setup() end)
later(function() -- mini.clue
    local MiniClue = require('mini.clue')
    MiniClue.setup({
        clues = {
            Config.leader_group_clues,
            MiniClue.gen_clues.builtin_completion(),
            MiniClue.gen_clues.g(),
            MiniClue.gen_clues.marks(),
            MiniClue.gen_clues.registers(),
            MiniClue.gen_clues.square_brackets(),
            -- This creates a submode for window resize mappings. Try the following:
            -- - Press `<C-w>s` to make a window split.
            -- - Press `<C-w>+` to increase height. Clue window still shows clues as if
            --   `<C-w>` is pressed again. Keep pressing just `+` to increase height.
            --   Try pressing `-` to decrease height.
            -- - Stop submode either by `<Esc>` or by any key that is not in submode.
            MiniClue.gen_clues.windows({ submode_resize = true }),
            MiniClue.gen_clues.z(),
        },
        triggers = {
            { mode = { 'n', 'x' }, keys = '<Leader>' }, -- Leader triggers
            { mode = 'n', keys = '\\' }, -- mini.basics
            { mode = { 'n', 'x' }, keys = '[' }, -- mini.bracketed
            { mode = { 'n', 'x' }, keys = ']' },
            { mode = 'i', keys = '<C-x>' }, -- Built-in completion
            { mode = { 'n', 'x' }, keys = 'g' }, -- `g` key
            { mode = { 'n', 'x' }, keys = "'" }, -- Marks
            { mode = { 'n', 'x' }, keys = '`' },
            { mode = { 'n', 'x' }, keys = '"' }, -- Registers
            { mode = { 'i', 'c' }, keys = '<C-r>' },
            { mode = 'n', keys = '<C-w>' }, -- Window commands
            { mode = { 'n', 'x' }, keys = 's' }, -- `s` key (mini.surround, etc.)
            { mode = { 'n', 'x' }, keys = 'z' }, -- `z` key
        },
        window = {
            delay = 0,
            config = {
                width = 'auto',
                -- Use double-line border
                border = 'double',
            },
        },
    })
end)
later(function() -- mini.ai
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
end)
later(function() require('mini.align').setup() end)
later(function() require('mini.bracketed').setup() end)
later(function() require('mini.bufremove').setup() end)
later(function() require('mini.cmdline').setup() end)
later(function() require('mini.comment').setup() end)
later(
    function()
        require('mini.diff').setup({
            view = { style = 'number' },
        })
    end
)
later(function() require('mini.git').setup() end)
later(function() -- Mini.hipatterns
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
end)
later(function() require('mini.indentscope').setup() end)
later(function() require('mini.input').setup() end)
later(function() require('mini.jump').setup() end)
later(function() require('mini.jump2d').setup() end)
later(function() -- mini.keymap
    local MiniKeymap = require('mini.keymap')
    MiniKeymap.setup()
    -- Navigate 'blink.cmp' menu with `<Tab>` / `<S-Tab>`. Blink's own `<Tab>`
    -- jumps snippets first and falls back to these.
    MiniKeymap.map_multistep('i', '<Tab>', { 'blink_next' })
    MiniKeymap.map_multistep('i', '<S-Tab>', { 'blink_prev' })
    -- On `<CR>` try to accept current completion item, fall back to accounting
    -- for pairs from 'mini.pairs'
    MiniKeymap.map_multistep('i', '<CR>', { 'blink_accept', 'minipairs_cr' })
    -- On `<BS>` just try to account for pairs from 'mini.pairs'
    MiniKeymap.map_multistep('i', '<BS>', { 'minipairs_bs' })

    -- Exit Insert mode with `jj` without delaying a single `j`. Uses `<C-\><C-n>`
    -- because Insert mode `<Esc>` is disabled in 'plugin/20_keymaps.lua'.
    MiniKeymap.map_combo('i', 'jj', '<BS><BS><C-\\><C-n>')
end)
later(function() -- mini.map
    local map = require('mini.map')
    map.setup({
        -- Use Braille dots to encode text
        symbols = { encode = map.gen_encode_symbols.dot('4x2') },
        -- Show built-in search matches, 'mini.diff' hunks, and diagnostic entries
        integrations = {
            map.gen_integration.builtin_search(),
            map.gen_integration.diff(),
            map.gen_integration.diagnostic(),
        },
    })

    -- Keep built-in navigation characters, but force a map refresh and center
    -- the cursor (open enough folds) when jumping to a match
    for _, key in ipairs({ 'n', 'N', '*', '#' }) do
        local rhs = key
            .. 'zzzv'
            .. '<Cmd>lua MiniMap.refresh({}, { lines = false, scrollbar = false })<CR>'
        vim.keymap.set('n', key, rhs, { desc = 'Search ' .. key .. ' (centered)' })
    end

    local map_map = function(suffix, call, desc)
        vim.keymap.set(
            'n',
            '<Leader>m' .. suffix,
            '<Cmd>lua MiniMap.' .. call .. '<CR>',
            { desc = desc }
        )
    end
    map_map('f', 'toggle_focus()', 'Focus (toggle)')
    map_map('r', 'refresh()', 'Refresh')
    map_map('s', 'toggle_side()', 'Side (toggle)')
    map_map('t', 'toggle()', 'Toggle')
end)
later(function() require('mini.move').setup() end)
later(function() -- mini.operators
    require('mini.operators').setup()

    -- Create mappings for swapping adjacent arguments. Notes:
    -- - Relies on `a` argument textobject from 'mini.ai'.
    -- - It is not 100% reliable, but mostly works.
    -- - It overrides `:h (` and `:h )`.
    -- Explanation: `gx`-`ia`-`gx`-`ila` <=> exchange current and last argument
    -- Usage: when on `a` in `(aa, bb)` press `)` followed by `(`.
    vim.keymap.set('n', '(', 'gxiagxila', { remap = true, desc = 'Swap arg left' })
    vim.keymap.set('n', ')', 'gxiagxina', { remap = true, desc = 'Swap arg right' })
end)
later(function() -- mini.pairs
    -- Create pairs not only in Insert, but also in Command line mode
    require('mini.pairs').setup({ modes = { command = true } })
end)
later(function() require('mini.pick').setup() end)
later(function() -- mini.join
    -- Split and join arguments (regions inside brackets between allowed separators).
    -- It uses Lua patterns to find arguments, which means it works in comments and
    -- strings but can be not as accurate as tree-sitter based solutions.
    -- Each action can be configured with hooks (like add/remove trailing comma).
    -- Example usage:
    -- - `gS` - toggle between joined (all in one line) and split (each on a separate
    --   line and indented) arguments. It is dot-repeatable (see `:h .`).
    --
    -- See also:
    -- - `:h MiniSplitjoin.gen_hook` - list of available hooks
    require('mini.splitjoin').setup()
end)
later(function() -- mini.surround
    -- Surround actions: add/delete/replace/find/highlight. Working with surroundings
    -- is surprisingly common: surround word with quotes, replace `)` with `]`, etc.
    -- This module comes with many built-in surroundings, each identified by a single
    -- character. It searches only for surrounding that covers cursor and comes with
    -- a special "next" / "last" versions of actions to search forward or backward
    -- (just like 'mini.ai'). All text editing actions are dot-repeatable (see `:h .`).
    --
    -- Example usage (this may feel intimidating at first, but after practice it
    -- becomes second nature during text editing):
    -- - `saiw)` - *s*urround *a*dd for *i*nside *w*ord parenthesis (`)`)
    -- - `sdf`   - *s*urround *d*elete *f*unction call (like `f(var)` -> `var`)
    -- - `srb[`  - *s*urround *r*eplace *b*racket (any of [], (), {}) with padded `[`
    -- - `sf*`   - *s*urround *f*ind right part of `*` pair (like bold in markdown)
    -- - `shf`   - *s*urround *h*ighlight current *f*unction call
    -- - `srn{{` - *s*urround *r*eplace *n*ext curly bracket `{` with padded `{`
    -- - `sdl'`  - *s*urround *d*elete *l*ast quote pair (`'`)
    -- - `vaWsa<Space>` - *v*isually select *a*round *W*ORD and *s*urround *a*dd
    --                    spaces (`<Space>`)
    --
    -- See also:
    -- - `:h MiniSurround-builtin-surroundings` - list of all supported surroundings
    -- - `:h MiniSurround-surrounding-specification` - examples of custom surroundings
    -- - `:h MiniSurround-vim-surround-config` - alternative set of action mappings

    require('mini.surround').setup()
end)
later(function() require('mini.trailspace').setup() end)
later(function() -- mini.visits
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
            { desc = desc }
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
end)

later(function() -- snippets
    add({ 'https://github.com/rafamadriz/friendly-snippets' })
end)
later(function() -- zen mode
    add({ 'https://github.com/folke/zen-mode.nvim' })

    local zen_mode = require('zen-mode')
    zen_mode.setup()

    vim.keymap.set('n', '<leader>zz', function()
        zen_mode.toggle({
            window = {
                width = 0.85, -- width will be 85% of the editor width
            },
        })
    end, { desc = 'Toggle zen mode' })
end)
