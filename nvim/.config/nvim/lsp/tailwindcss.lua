return {
    cmd = { 'tailwindcss-language-server', '--stdio' },
    filetypes = {
        'html',
        'css',
        'scss',
        'javascript',
        'javascriptreact',
        'typescript',
        'typescriptreact',
        'svelte',
        'vue',
    },
    -- Only start in Tailwind projects (not every repo with a package.json)
    root_markers = {
        'tailwind.config.js',
        'tailwind.config.ts',
        'tailwind.config.cjs',
        'tailwind.config.mjs',
        'postcss.config.js',
        'postcss.config.mjs',
    },
    workspace_required = true,
    settings = {
        tailwindCSS = {
            experimental = {
                classRegex = {
                    { 'cva\\(([^)]*)\\)', '["\'`]([^"\'`]*).*?["\'`]' },
                    { 'cx\\(([^)]*)\\)', "(?:'|\"|`)([^']*)(?:'|\"|`)" },
                },
            },
        },
    },
}
