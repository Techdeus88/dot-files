-- Tools and languages live in ~/.config/efm-langserver/config.yaml
return {
	cmd = { "efm-langserver" },
	filetypes = {
		-- "lua",
		"sh",
		"javascript",
		"typescript",
		"json",
		"yaml",
		"markdown",
	},
	root_markers = { ".git" },
	init_options = {
		documentFormatting = true,
		documentRangeFormatting = true,
	},
}
