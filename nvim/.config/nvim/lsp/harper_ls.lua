---@type vim.lsp.Config
return {
    cmd = { 'harper-ls', '--stdio' },
    -- Out of the box, harper_ls can parse comments in languages like Lua, Go, or Rust,
    -- as well as standard Markdown files. Add any filetype you want it to look at.
    filetypes = {
        'markdown',
        'text',
        'tex',
        'typst',
    },
    root_markers = { '.git' },
    settings = {
        ['harper-ls'] = {
            linters = {
                SpellCheck = true,
                SentenceCapitalization = true,
                LongSentences = false, -- Turn off if it's too aggressive on your code comments
            },
            isolateEnglish = true,
        },
    },
}
