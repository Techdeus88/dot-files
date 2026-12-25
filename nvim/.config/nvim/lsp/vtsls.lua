-- The settings both TypeScript servers need, so the two lsp/*.lua files that
-- configure them do not drift apart.

---@return table
local function typescript_settings()
	return {
		-- Node ESM wants the extension on a relative import, and tsserver reuses
		-- the tsconfig's bundler resolution to decide it is optional. This is what
		-- makes an auto-import write ./thing.js rather than ./thing.
		preferences = {
			importModuleSpecifierEnding = "js",
			preferTypeOnlyAutoImports = true,
		},
		-- The hints are off by default, so the toggle had nothing to show in
		-- TypeScript.
		inlayHints = {
			parameterNames = {
				enabled = "literals",
				suppressWhenArgumentMatchesName = true,
			},
			parameterTypes = { enabled = true },
			variableTypes = { enabled = true },
			propertyDeclarationTypes = { enabled = false },
			functionLikeReturnTypes = { enabled = true },
			enumMemberValues = { enabled = true },
		},
	}
end

local typescript = typescript_settings()
local root_markers = {
	"bun.lock",
	"bun.lockb",
	"package-lock.json",
	"pnpm-lock.yaml",
	"yarn.lock",
	".git",
	"package.json",
	"jsconfig.json",
	"tsconfig.json",
}
return {
	cmd = { "vtsls", "--stdio" },
	init_options = { hostInfo = "neovim" },
	filetypes = {
		"javascript",
		"javascriptreact",
		"typescript",
		"typescriptreact",
		-- "javascript.jsx",
		-- "typescript.tsx",
	},
	root_dir = function(bufnr, on_dir)
		local deno_root = vim.fs.root(bufnr, { "deno.json", "deno.jsonc" })
		local deno_lock_root = vim.fs.root(bufnr, { "deno.lock" })
		local project_root = vim.fs.root(bufnr, root_markers)
		if
			deno_lock_root
			and (not project_root or #deno_lock_root > #project_root)
		then
			return
		end
		if deno_root and (not project_root or #deno_root >= #project_root) then
			return
		end
		on_dir(project_root or vim.fn.getcwd())
	end,
	settings = {
		typescript = vim.tbl_deep_extend("force", typescript, {
			tsserver = {
				maxTsServerMemory = 4096,
			},
		}),
		javascript = typescript,
		vtsls = {
			autoUseWorkspaceTsdk = true,
			experimental = {
				completion = { enableServerSideFuzzyMatch = true },
			},
		},
	},
}
