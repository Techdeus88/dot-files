local schemas = package.loaded["schemastore"]
---@type vim.lsp.Config
return {
	cmd = { "yaml-language-server", "--stdio" },
	filetypes = { "yaml" },
	settings = {
		yaml = {
			schemaStore = { enable = false, url = "" },
			schemas = schemas and schemas.yaml.schemas() or {},
		},
	},
}
