---@type vim.lsp.Config
return {
    cmd = { 'lua-language-server' },
    filetypes = { 'lua' },
    -- Order is priority: project config files win over an enclosing `.git`
    -- (like the dotfiles repo). Nested list means equal priority.
    -- Settings live in each project's `.luarc.json`: any `settings` here makes
    -- Neovim send didChangeConfiguration, which makes lua_ls load twice.
    root_markers = {
        {
            '.luarc.json',
            '.luarc.jsonc',
            '.luacheckrc',
            '.stylua.toml',
            'stylua.toml',
            'selene.toml',
            'selene.yml',
        },
        '.git',
    },
}
-- ---@type vim.lsp.Config
-- return {
--     cmd = { 'lua-language-server' },
--     filetypes = { 'lua' },
--     -- Order is priority: project config files win over an enclosing `.git`
--     -- (like the dotfiles repo). Nested list means equal priority.
--     root_markers = {
--         {
--             '.luarc.json',
--             '.luarc.jsonc',
--             '.luacheckrc',
--             '.stylua.toml',
--             'stylua.toml',
--             'selene.toml',
--             'selene.yml',
--         },
--         '.git',
--     },
--     -- In the Neovim config, load Neovim's runtime (`vim.*`, `vim.uv`, LSP types
--     -- like `vim.lsp.Config`) and 'vim.pack' plugins as library
--     on_init = function(client)
--         local root = client.root_dir and vim.fn.resolve(client.root_dir)
--         if root ~= vim.fn.resolve(vim.fn.stdpath('config')) then return end
--
--         local plugins = vim.fn.stdpath('data') .. '/site/pack/core/opt/*'
--         local library = vim.fn.glob(plugins, false, true)
--         table.insert(library, 1, vim.env.VIMRUNTIME)
--
--         client.config.settings.Lua =
--             vim.tbl_deep_extend('force', client.config.settings.Lua, {
--                 runtime = {
--                     version = 'LuaJIT',
--                     path = { 'lua/?.lua', 'lua/?/init.lua' },
--                 },
--                 workspace = { checkThirdParty = false, library = library },
--             })
--     end,
--     settings = {
--         Lua = {
--             diagnostics = {
--                 disable = { 'missing-parameters', 'missing-fields' },
--             },
--         },
--     },
-- }
