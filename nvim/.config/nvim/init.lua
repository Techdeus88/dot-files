_G.Config = {}

local gr = vim.api.nvim_create_augroup('custom-config', {})
Config.new_autocmd = function(event, pattern, callback, desc)
    local opts = { group = gr, pattern = pattern, callback = callback, desc = desc }
    vim.api.nvim_create_autocmd(event, opts)
end

Config.on_packchanged = function(plugin_name, kinds, callback, desc)
    local f = function(ev)
        local name, kind = ev.data.spec.name, ev.data.kind
        if not (name == plugin_name and vim.tbl_contains(kinds, kind)) then
            return
        end
        if not ev.data.active then vim.cmd.packadd(plugin_name) end
        callback(ev.data)
    end
    Config.new_autocmd('PackChanged', '*', f, desc)
end

vim.pack.add({ 'https://github.com/nvim-mini/mini.nvim' })

local MiniMisc = require('mini.misc')

Config.now = function(f) MiniMisc.safely('now', f) end

Config.later = function(f) MiniMisc.safely('later', f) end

Config.now_if_args = vim.fn.argc(-1) > 0 and Config.now or Config.later

Config.on_event = function(ev, f) MiniMisc.safely('event:' .. ev, f) end

Config.on_filetype = function(ft, f) MiniMisc.safely('filetype:' .. ft, f) end

vim.g.mapleader = ' ' -- Set leader key
vim.g.maplocalleader = ' ' -- Set local leader key
