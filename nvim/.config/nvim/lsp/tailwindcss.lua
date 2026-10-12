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
    root_markers = {
        'tailwind.config.js',
        'tailwind.config.ts',
        'tailwind.config.cjs',
        'tailwind.config.mjs',
        'postcss.config.js',
        'package.json',
    },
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
