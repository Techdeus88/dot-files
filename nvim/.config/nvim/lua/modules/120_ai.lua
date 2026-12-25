local keys = require('configs.keys')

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
    keys = keys.spec('claude-code.nvim'), -- configs/keymaps/plugins.lua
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

      vim.api.nvim_create_user_command('ClaudeWork', function()
        set_profile('work')
      end, { desc = 'Open Claude Code with work profile' })

      vim.api.nvim_create_user_command('ClaudePersonal', function()
        set_profile('personal')
      end, { desc = 'Open Claude Code with personal profile' })

      vim.api.nvim_create_user_command('ClaudeSwitch', function()
        vim.ui.select(vim.tbl_keys(profiles), {
          prompt = 'Claude profile:',
          format_item = function(name)
            local marker = name == claude_active_profile and ' (active)' or ''
            return name .. marker
          end,
        }, function(choice)
          if choice then
            set_profile(choice)
          end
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
        git = { use_git_root = true },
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
          toggle = { normal = '<C-,>', terminal = false },
          window_navigation = true,
          scrolling = true,
        },
      })
    end,
  },

  { -- blink.cmp: A completion engine...
    'saghen/blink.cmp',
    deps = { 'fang2hou/blink-copilot' },
    event = { 'InsertEnter' },
    -- group = "completion",
    opts = function(_, opts)
      -- Ensure the nested tables exist safely
      opts.sources = opts.sources or {}
      opts.sources.default = opts.sources.default or {}

      -- Mutate by adding a new completion source to the list
      table.insert(opts.sources.default, 'copilot')

      -- Define the provider options inline
      opts.sources.providers = vim.tbl_deep_extend('force', opts.sources.providers or {}, {
        copilot = {
          name = 'copilot',
          module = 'blink-copilot',
          score_offset = 100,
          async = true,
        },
      })
      return opts
    end,
  },

  { -- Copilot (Code only)
    'github/copilot.vim',
    init = function()
      vim.g.copilot_command = '/opt/homebrew/bin/copilot-language-server'
      vim.g.copilot_no_maps = true
      vim.g.copilot_filetypes = {
        ['*'] = false,
        lua = true,
        python = true,
        typescript = true,
        javascript = true,
        go = true,
        rust = true,
        sh = true, -- etc.
        json = true,
        css = true,
        html = true,
        typescriptreact = true,
        javascriptreact = true,
        zig = true,
        elm = true,
      }
    end,
    config = function()
      local group = vim.api.nvim_create_augroup('github_copilot', { clear = true })
      local function attach(buf)
        if vim.api.nvim_buf_is_valid(buf) then
          vim.api.nvim_buf_call(buf, function()
            vim.fn['copilot#OnFileType']()
          end)
        end
      end
      -- BufEnter catches buffers that weren't listed/modifiable when FileType fired
      vim.api.nvim_create_autocmd({ 'FileType', 'BufEnter' }, {
        group = group,
        callback = function(a)
          attach(a.buf)
        end,
      })

      vim.api.nvim_create_autocmd('BufUnload', {
        group = group,
        callback = function()
          vim.fn['copilot#OnBufUnload']()
        end,
      })
      vim.api.nvim_create_autocmd('VimLeavePre', {
        group = group,
        callback = function()
          vim.fn['copilot#OnVimLeavePre']()
        end,
      })
      -- Attach buffers opened before this plugin loaded ('later')
      for _, buf in ipairs(vim.api.nvim_list_bufs()) do
        if vim.api.nvim_buf_is_loaded(buf) then
          attach(buf)
        end
      end
    end,
  },

  { -- opencode.nvim: A modern AI assistant for Neovim
    'sudo-tee/opencode.nvim',
    load = 'later',
    event = 'VeryLazy',
    opts = {
      ui = {
        input = {
          text = {
            wrap = true, -- Wraps text inside input window
          },
        },
      },
      keymap_prefix = '<leader>a',
      keymap = {
        editor = {
          ['<leader>aa'] = { 'toggle' }, -- Open opencode. Close if opened
        },
      },
    },
  },

  {
    'dense-analysis/neural',
    cmd = { 'Neural' },
    deps = {
      'MunifTanjim/nui.nvim',
      'elpiloto/significant.nvim',
    },
    config = function()
      require('neural').setup({
        source = {
          openai = {
            api_key = vim.env.OPENAI_API_KEY,
            model = 'gpt-5.4-2026-03-05',
          },
        },
      })
    end,
  },
}
