-- https://docs.basedpyright.com

---@type vim.lsp.Config
return {
    cmd = { 'basedpyright-langserver', '--stdio' },
    filetypes = { 'python' },
    root_markers = {
        {
            'pyproject.toml',
            'setup.py',
            'setup.cfg',
            'requirements.txt',
            'Pipfile',
            'pyrightconfig.json',
        },
        '.git',
    },
    settings = {
        basedpyright = {
            analysis = {
                autoSearchPaths = true,
                useLibraryCodeForTypes = true,
                diagnosticMode = 'openFilesOnly',
            },
        },
    },
    on_attach = function(client, bufnr)
        vim.api.nvim_buf_create_user_command(
            bufnr,
            'LspPyrightOrganizeImports',
            function()
                client:exec_cmd({
                    title = 'Organize imports',
                    command = 'basedpyright.organizeimports',
                    arguments = { vim.uri_from_bufnr(bufnr) },
                }, { bufnr = bufnr })
            end,
            { desc = 'Organize imports' }
        )

        vim.api.nvim_buf_create_user_command(bufnr, 'LspPyrightSetPythonPath', function(opts)
            local settings = vim.deepcopy(client.settings)
            settings.python =
                vim.tbl_extend('force', settings.python or {}, { pythonPath = opts.args })
            client.settings = settings
            client:notify('workspace/didChangeConfiguration', { settings = nil })
        end, {
            desc = 'Reconfigure basedpyright with the provided python path',
            nargs = 1,
            complete = 'file',
        })
    end,
}
