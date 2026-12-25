-- Icons (keep your existing Config.icons and Config.kind_icons tables here, unchanged)
local M = {}

function M.global()
  vim.g.mapleader = ' '
  vim.g.maplocalleader = '\\'

  vim.g.loaded_node_provider = 0
  vim.g.loaded_python3_provider = 0
  vim.g.loaded_perl_provider = 0
  vim.g.loaded_ruby_provider = 0

  vim.g.netrw_liststyle = 1 -- Long listing view
  vim.g.netrw_sort_by = 'size'
  -- Paths come from `vim.fn.stdpath`, NOT from `$HOME .. "/.config/nvim"`: stdpath is the only
  -- resolver that honours NVIM_APPNAME (`NVIM_APPNAME=nvim nvim` → `~/.config/nvim`) as
  -- well as XDG_CONFIG_HOME / XDG_CACHE_HOME. With the path hardcoded, an install in any directory
  -- other than `~/.config/nvim` read its `.snapshots`, `.version` and `.configs` from a foreign
  -- directory — the snapshot came back empty and the plugin loader never started.
  _G.Config = {
    cache_path = vim.fn.stdpath('cache'),
    home = os.getenv('HOME') or '',
    remote_cache = {},
    state_cache = {},
    deus_path = vim.fn.stdpath('config'),
    ui = {},
    nonprog_modes = {
      markdown = true,
      org = true,
      orgagenda = true,
      text = true,
    },
  }

  -- Autocmd helpers. clear = true makes re-sourcing the config safe.
  local augroup = vim.api.nvim_create_augroup('custom-config', { clear = true })

  Config.new_autocmd = function(event, pattern, callback, desc)
    vim.api.nvim_create_autocmd(event, {
      group = augroup,
      pattern = pattern,
      callback = callback,
      desc = desc,
    })
  end

  Config.on_packchanged = function(plugin_name, kinds, callback, desc)
    Config.new_autocmd('PackChanged', '*', function(ev)
      local name, kind = ev.data.spec.name, ev.data.kind
      if not (name == plugin_name and vim.tbl_contains(kinds, kind)) then
        return
      end
      if not ev.data.active then
        vim.cmd.packadd(plugin_name)
      end
      callback(ev.data)
    end, desc)
  end

  Config.group_number = function(num, sep)
    if num < 1000 then
      return tostring(num)
    end

    local grouped = tostring(num):reverse():gsub('(%d%d%d)', '%1' .. sep:reverse()):reverse()
    return (grouped:gsub('^' .. vim.pesc(sep), ''))
  end
  -- Startup scheduling helpers. mini.misc replaces these once it loads.
  -- Until then they do the same job, using pep when available.
  Config.time = Config.time
    or function(name, f)
      local Pep = package.loaded['pep']
      return Pep and Pep.time and Pep.time(name, f) or f
    end

  local function safely(when, f)
    if type(f) ~= 'function' then
      -- level 3: blame the caller of Config.now/later/on_event, not this file
      error(('Config: %s expects a function, got %s'):format(when, type(f)), 3)
    end

    local function run()
      local ok, err = xpcall(f, debug.traceback)
      if not ok then
        vim.notify(err, vim.log.levels.ERROR)
      end
    end

    if when == 'now' then
      return run()
    end
    if when == 'later' then
      return vim.schedule(run)
    end

    local kind, what = when:match('^(%a+):(.+)$')
    if kind == 'event' then
      vim.api.nvim_create_autocmd(what, { once = true, callback = run })
    elseif kind == 'filetype' then
      vim.api.nvim_create_autocmd('FileType', {
        pattern = what,
        once = true,
        callback = run,
      })
    end
  end

  Config.now = Config.now or function(f)
    safely('now', f)
  end

  Config.later = Config.later or function(f)
    safely('later', f)
  end

  Config.now_if_args = Config.now_if_args or (vim.fn.argc(-1) > 0 and Config.now or Config.later)

  Config.later_if_args = Config.later_if_args or (vim.fn.argc(-1) > 0 and Config.later or Config.now)

  Config.on_event = Config.on_event or function(ev, f)
    safely('event:' .. ev, f)
  end

  Config.on_filetype = Config.on_filetype or function(ft, f)
    safely('filetype:' .. ft, f)
  end

  Config.hl_str = function(hl, str)
    if type(str) == 'table' then
      str = table.concat(str, '')
    end
    return '%#' .. hl .. '#' .. str .. '%*'
  end
end

return M
