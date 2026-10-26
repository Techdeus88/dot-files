return {
    cmd = { 'vtsls', '--stdio' },
    filetypes = { 'javascript', 'javascriptreact', 'typescript', 'typescriptreact' },
    root_markers = { 'tsconfig.json', 'package.json', 'jsconfig.json', '.git' },
    settings = {
        vtsls = {
            autoUseWorkspaceTsdk = true,
            experimental = {
                completion = { enableServerSideFuzzyMatch = true },
            },
        },
        typescript = {
            inlayHints = {
                parameterNames = {
                    enabled = 'all',
                    suppressWhenArgumentMatchesName = false,
                },
                parameterTypes = { enabled = true },
                variableTypes = {
                    enabled = true,
                    suppressWhenTypeMatchesName = true,
                },
                propertyDeclarationTypes = { enabled = true },
                functionLikeReturnTypes = { enabled = true },
                enumMemberValues = { enabled = true },
            },
            implementationsCodeLens = {
                enabled = true,
                showOnAllClassMethods = true,
                showOnInterfaceMethods = true,
            },
            referencesCodeLens = { enabled = true, showOnAllFunctions = true },
        },
        javascript = {
            inlayHints = {
                parameterNames = {
                    enabled = 'all',
                    suppressWhenArgumentMatchesName = false,
                },
                parameterTypes = { enabled = true },
                variableTypes = {
                    enabled = true,
                    suppressWhenTypeMatchesName = true,
                },
                propertyDeclarationTypes = { enabled = true },
                functionLikeReturnTypes = { enabled = true },
                enumMemberValues = { enabled = true },
            },
            implementationsCodeLens = {
                enabled = true,
                showOnAllClassMethods = true,
                showOnInterfaceMethods = true,
            },
            referencesCodeLens = { enabled = true, showOnAllFunctions = true },
        },
    },
}
