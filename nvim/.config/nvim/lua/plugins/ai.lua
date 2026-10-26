return {
    { -- claude-code.nvim (Claude AI)
        'greggh/claude-code.nvim',
        cmd = {
            'ClaudeCode',
            'ClaudeCodeContinue',
            'ClaudeCodeResume',
            'ClaudeCodeVerbose',
            'ClaudeWork',
            'ClaudePersonal',
            'ClaudeSwitch',
        },
        keys = { { '<C-,>', mode = 'n', desc = 'Toggle Claude Code' } },
        config = function()
            local claude_profiles = {
                work = 'CLAUDE_CONFIG_DIR=~/.claudework claude',
                personal = 'CLAUDE_CONFIG_DIR=~/.claude claude',
            }
            local claude_active_profile = 'work'

            local profiles = claude_profiles

            local function kill_existing_terminal()
                local cc = require('claude-code')
                for id, bufnr in pairs(cc.claude_code.instances) do
                    if bufnr and vim.api.nvim_buf_is_valid(bufnr) then
                        local win_ids = vim.fn.win_findbuf(bufnr)
                        for _, win_id in ipairs(win_ids) do
                            pcall(vim.api.nvim_win_close, win_id, true)
                        end
                        pcall(vim.api.nvim_buf_delete, bufnr, { force = true })
                    end
                    cc.claude_code.instances[id] = nil
                end
            end

            local function set_profile(name)
                if not profiles[name] then
                    vim.notify("Claude: unknown profile '" .. name .. "'", vim.log.levels.ERROR)
                    return
                end
                local cc = require('claude-code')
                if name ~= claude_active_profile then
                    kill_existing_terminal()
                    claude_active_profile = name
                end
                cc.config.command = profiles[name]
                cc.toggle()
            end

            vim.api.nvim_create_user_command(
                'ClaudeWork',
                function() set_profile('work') end,
                { desc = 'Open Claude Code with work profile' }
            )

            vim.api.nvim_create_user_command(
                'ClaudePersonal',
                function() set_profile('personal') end,
                { desc = 'Open Claude Code with personal profile' }
            )

            vim.api.nvim_create_user_command('ClaudeSwitch', function()
                vim.ui.select(vim.tbl_keys(profiles), {
                    prompt = 'Claude profile:',
                    format_item = function(name)
                        local marker = name == claude_active_profile and ' (active)' or ''
                        return name .. marker
                    end,
                }, function(choice)
                    if choice then set_profile(choice) end
                end)
            end, { desc = 'Pick a Claude Code profile' })

            require('claude-code').setup({
                window = {
                    split_ratio = 0.42,
                    position = 'vertical',
                    enter_insert = false,
                    hide_numbers = true,
                    hide_signcolumn = true,
                },
                refresh = {
                    enable = true,
                    updatetime = 100,
                    timer_interval = 1000,
                    show_notifications = true,
                },
                git = {
                    use_git_root = true,
                },
                shell = {
                    separator = '&&',
                    pushd_cmd = 'pushd',
                    popd_cmd = 'popd',
                },
                -- Command used to launch Claude Code
                command = profiles[claude_active_profile],
                command_variants = {
                    continue = '--continue',
                    resume = '--resume',
                    verbose = '--verbose',
                },
                -- Keymaps
                keymaps = {
                    toggle = {
                        normal = '<C-,>',
                        terminal = false,
                    },
                    window_navigation = true,
                    scrolling = true,
                },
            })
        end,
    },
    { -- codecompanion.nvim (multi agent tool)
        'olimorris/codecompanion.nvim',
        dependencies = {
            'nvim-lua/plenary.nvim',
            'nvim-treesitter/nvim-treesitter',
        },
        cmd = 'CodeCompanionChat',
        opts = {
            --Refer to: https://github.com/olimorris/codecompanion.nvim/blob/main/lua/codecompanion/config.lua
            interactions = {
                --NOTE: Change the adapter as required
                chat = { adapter = 'copilot' },
                inline = { adapter = 'copilot' },
            },
            opts = {
                log_level = 'DEBUG',
            },
        },
        config = function()
            -- vim.env['CODECOMPANION_TOKEN_PATH'] = vim.fn.expand('~/.config')
            require('codecompanion').setup({
                opts = {
                    log_level = 'DEBUG', -- or "TRACE"
                },
            })
        end,
    },
    { -- Copilot (Code only)
        'github/copilot.vim.git',
    },
    { -- Copilot (Chat only)
        'CopilotC-Nvim/CopilotChat.nvim',
        dependencies = {
            { 'github/copilot.vim.git' },
            { 'nvim-lua/plenary.nvim', branch = 'master' },
        },
        cmd = {
            'CopilotChat',
            'CopilotChatOpen',
            'CopilotChatClose',
            'CopilotChatToggle',
            'CopilotChatStop',
            'CopilotChatReset',
            'CopilotChatSave',
            'CopilotChatLoad',
            'CopilotChatPrompts',
            'CopilotChatModels',
            'CopilotChatAgents',
        },
        build = 'make tiktoken',
        config = function() require('CopilotChat').setup() end,
    },
    { -- avante.nvim (multi agent tool)
        'yetone/avante.nvim',
        -- if you want to build from source then do `make BUILD_FROM_SOURCE=true`
        -- ⚠️ must add this setting! ! !
        build = vim.fn.has('win32') ~= 0
                and 'powershell -ExecutionPolicy Bypass -File Build.ps1 -BuildFromSource false'
            or 'make',
        version = false, -- Never set this value to "*"! Never!
        cmd = { 'Avante', 'AvanteToggle', 'AvanteContinue', 'AvanteResume', 'AvanteVerbose' },
        dependencies = {
            { 'nvim-lua/plenary.nvim' },
            { 'MunifTanjim/nui.nvim' },
            { 'MeanderingProgrammer/render-markdown.nvim' },
            {
                -- support for image pasting
                'HakonHarnes/img-clip.nvim',
                opts = {
                    -- recommended settings
                    default = {
                        embed_image_as_base64 = true,
                        prompt_for_file_name = true,
                        drag_and_drop = {
                            insert_mode = true,
                        },
                        -- required for Windows users
                        use_absolute_path = false,
                    },
                },
            },
            { 'ColinKennedy/mega.logging' },
            { 'ColinKennedy/mega.cmdparse' },
        },
        ---@module 'avante'
        ---@type avante.Config
        opts = {
            -- add any opts here
            -- this file can contain specific instructions for your project
            instructions_file = 'avante.md',
            -- for example
            provider = 'claude',
            providers = {
                -- Configure individual provider behaviors if needed
                claude = {
                    endpoint = 'https://api.anthropic.com',
                    model = 'claude-opus-5-5',
                    model_names = {
                        'claude-opus-5-5',
                        'claude-sonnet-5-5',
                        'claude-haiku-5-5',
                        'claude-fable-5-1',
                    },
                    timeout = 30000,
                    context_window = 1000000,
                    extra_request_body = {
                        max_tokens = 64000,
                        output_config = { effort = 'high' },
                    },
                },
                openai = {
                    endpoint = 'https://api.openai.com/v1',
                    model = 'gpt-4o',
                    timeout = 30000,
                    context_window = 128000,
                    extra_request_body = {
                        max_completion_tokens = 16384,
                        reasoning_effort = 'medium', -- low|medium|high; only reasoning models use it
                    },
                },
                gemini = {
                    endpoint = 'https://generativelanguage.googleapis.com/v1beta/models',
                    model = 'gemini-3.6-flash',
                    timeout = 30000,
                    context_window = 1048576,
                    use_ReAct_prompt = true,
                },
                copilot = {
                    endpoint = 'https://api.githubcopilot.com',
                    model = 'gpt-4o-2024-11-20',
                    timeout = 30000,
                    context_window = 64000,
                    extra_request_body = {
                        max_tokens = 20480,
                    },
                },
                moonshot = {
                    endpoint = 'https://api.moonshot.ai/v1',
                    model = 'kimi-k2-0711-preview',
                    timeout = 30000, -- Timeout in milliseconds
                    extra_request_body = {
                        temperature = 0.75,
                        max_tokens = 32768,
                    },
                },
            },
            acp_providers = {
                ['claude-code'] = {
                    command = 'claude-agent-acp',
                    args = {},
                    env = {
                        NODE_NO_WARNINGS = '1',
                        ANTHROPIC_API_KEY = os.getenv('ANTHROPIC_API_KEY'),
                    },
                    auth_method = 'anthropic-api-key',
                },
            },
        },
    },
    { -- Opencode.nvim (multi agent tool)
        'sudo-tee/opencode.nvim',
        lazy = true,
        cmd = 'Opencode',
        config = function()
            -- Recommended/example keymaps
            -- vim.keymap.set(
            --     { 'n', 'x' },
            --     '<C-a>',
            --     function() require('opencode').ask('@this: ') end,
            --     { desc = 'Ask OpenCode…' }
            -- )
            -- vim.keymap.set(
            --     { 'n', 'x' },
            --     '<C-x>',
            --     function() require('opencode').select() end,
            --     { desc = 'Select OpenCode…' }
            -- )
            -- vim.keymap.set(
            --     { 'n', 'x' },
            --     'go',
            --     function() return require('opencode').operator('@this') end,
            --     { desc = 'Send range to OpenCode', expr = true }
            -- )
            -- vim.keymap.set(
            --     { 'n' },
            --     'goo',
            --     function() return require('opencode').operator('@this') .. '_' end,
            --     { desc = 'Send line to OpenCode', expr = true }
            -- )
            require('opencode').setup({
                program_status = { enabled = true },
            })
        end,
    },
}
