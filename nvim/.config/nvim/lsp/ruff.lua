---@brief
---
--- https://github.com/astral-sh/ruff
---
--- A Language Server Protocol implementation for Ruff, an extremely fast Python linter and code formatter, written in Rust. It can be installed via `pip`.
---
--- ```sh
--- pip install ruff
--- ```
---
--- **Available in Ruff `v0.4.5` in beta and stabilized in Ruff `v0.5.3`.**
---
--- This is the new built-in language server written in Rust. It supports the same feature set as `ruff-lsp`, but with superior performance and no separate installation required.
---
--- Server settings can be provided via:
---
--- ```lua
--- vim.lsp.config('ruff', {
---   init_options = {
---     settings = {
---       -- Server settings should go here
---     }
---   }
--- })
--- ```
---@type vim.lsp.Config
return {
  cmd = { 'ruff', 'server' },
  cmd_env = { RUFF_TRACE = 'messages' },
  filetypes = { 'python' },
  root_markers = { 'pyproject.toml', 'ruff.toml', '.ruff.toml', '.git' },
  settings = {},
  ---@type vim.lsp.Config
  init_options = {
    settings = {
      logLevel = 'error',
    },
  },
  on_attach = function(client)
    -- Disable hover in favor of Pyright
    client.server_capabilities.hoverProvider = false
  end,
}
