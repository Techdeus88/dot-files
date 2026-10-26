--- ---------------------------------------------------
--- Techdeus config using Packman
-- ---------------------------------------------------
_G.Config = {}
-- Helpers plugin configs use (Config.new_autocmd, Config.icons, ...): before
-- setup(), since eager plugins and their dependencies load inside it

vim.loader.enable() -- byte-compile cache, covers every plugin's Lua modules

-- Message targets by kind (`:h ui-messages`); omitted kinds use `default`.
-- `msg` rather than `cmd` because tiny-cmdline sets 'cmdheight' to 0.
vim.o.messagesopt = 'hit-enter,history:500,progress:c,timeout:5000'
require('vim._core.ui2').enable({
    enable = true,
    msg = {
        targets = {
            default = 'msg',
            list_cmd = 'pager',
            lua_error = 'pager',
            rpc_error = 'pager',
            shell_err = 'pager',
            shell_out = 'pager',
            verbose = 'pager',
        },
        dialog = { height = 0.3 },
        msg = { height = 0.3 },
        pager = { height = 0.3 },
    },
})
-- Drop the native write message (a `progress` msg with id `nvim.bufwrite "<file>"`,
-- which 'shortmess' W no longer hides); the BufWritePost autocmd echoes its own
local ui2_msgs = require('vim._core.ui2.messages')
local ui2_msg_show = ui2_msgs.msg_show
ui2_msgs.msg_show = function(kind, content, replace_last, history, append, id, trigger)
    if type(id) == 'string' and id:find('^nvim%.bufwrite') then return end
    return ui2_msg_show(kind, content, replace_last, history, append, id, trigger)
end

----------------- Install the plugin manager ----------------
vim.pack.add({ 'https://github.com/techdeus88/packman' }, { confirm = false })
require('packman').setup({
    install = { colorscheme = { 'gore', 'techbase', 'interlinked' } },
    stats = { history = 1000 },
    mapleader = ' ',
    maplocalleader = ';',
    -- ui = { icons = 'packman' },
})
-- End-of-file --
