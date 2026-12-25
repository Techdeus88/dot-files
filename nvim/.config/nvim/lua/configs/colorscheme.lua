local colors = require("configs.palette")

local M = {}

M.default_scheme = "oxide"
M.file_path = vim.fn.stdpath("data") .. "/colorscheme.txt"

M["deus"] = "deus"
M["github_dark_default"] = "github_dark_default"
M["gore"] = "gore"
M["komau"] = "komau"
M["lackluster"] = "lackluster"
M["material"] = "material"
M["meowsoot"] = "meowsoot"
M["modus"] = "modus"
M["onenord"] = "onenord"
M["oxide"] = "oxide"
M["oxocarbon"] = "oxocarbon"
M["silentium"] = "silentium"
M["solarized-osaka"] = "solarized-osaka"

M.colorschemes = {
	M["deus"],
	M["github_dark_default"],
	M["gore"],
	M["komau"],
	M["lackluster"],
	M["material"],
	M["meowsoot"],
	M["modus"],
	M["onenord"],
	M["oxide"],
	M["oxocarbon"],
	M["silentium"],
	M["solarized-osaka"],
}

-- Scheme name -> pep plugin name (the repo tail, or the spec's `name`)
M.colorschemes_name = {
	deus = "deus",
	["github_dark_default"] = "github_dark_default",
	gore = "gore",
	komau = "komau",
	lackluster = "lackluster",
	material = "material",
	meowsoot = "meowsoot",
	modus = "modus",
	onenord = "onenord",
	oxide = "oxide",
	oxocarbon = "oxocarbon",
	silentium = "silentium",
	["solarized-osaka"] = "solarized-osaka",
}

local function is_valid(scheme)
	return type(scheme) == "string" and vim.tbl_contains(M.colorschemes, scheme)
end

-- Set M._current from the file; use the default if the file is missing, empty, or holds an unknown name
M.init = function()
	local scheme
	if vim.fn.filereadable(M.file_path) == 1 then
		scheme = vim.trim(vim.fn.readfile(M.file_path, "", 1)[1] or "")
	end
	if not is_valid(scheme) then
		scheme = M.default_scheme
		M.write_scheme(scheme)
	end
	M._current = scheme
	M.keep_unused_readable()
	return scheme
end

-- Cached scheme name; runs init on first call if startup hasn't set it yet
M.current_scheme = function()
	return M._current or M.init()
end

-- Overwrite the file with the given scheme name
M.write_scheme = function(scheme)
	if not is_valid(scheme) then
		return false
	end
	vim.fn.mkdir(vim.fn.fnamemodify(M.file_path, ":h"), "p")
	M._current = scheme
	return vim.fn.writefile({ scheme }, M.file_path, "s") == 0
end

M.load_scheme = function(scheme)
	scheme = scheme or M.current_scheme()
	local scheme_name = M.colorschemes_name[scheme]
	if not is_valid(scheme) then
		vim.notify(("%s is not an available colorscheme"):format(scheme), vim.log.levels.WARN)
		return false
	end

	local ok, err = pcall(vim.cmd.colorscheme, scheme_name)
	if not ok then
		vim.notify(("Failed to load %s: %s"):format(scheme, err), vim.log.levels.ERROR)
	end
	return ok
end

-- Make sure the scheme's plugin is loaded, then call `on_ready`.
-- Only the saved scheme's plugin passes `cond` at startup, so the others have to be
-- turned on with pep.enable (this session only). If the plugin still has to install,
-- `on_ready` waits for its `User PepLoad`.
local function ensure_plugin(scheme, on_ready)
	local pep = package.loaded["pep"]
	-- local name = M.colorscheme_plugins[scheme]
	local name = scheme
	local p = pep and name and pep.plugin(name)
	if not p or p.state == "loaded" then
		-- Not managed by pep (or already loaded): just try the colorscheme
		return on_ready()
	end

	if p.state == "disabled" and p.reason == "cond" then
		pep.enable(name, { force = true })
	elseif p.state == "pending" or p.state == "registered" then
		pep.load(name, "colorscheme")
	elseif p.state == "failed" or p.state == "disabled" then
		vim.notify(("Can't load %s: plugin %s is %s"):format(scheme, name, p.state), vim.log.levels.ERROR)
		return false
	end

	if p.state == "loaded" then
		return on_ready()
	end

	-- Installing or loading: apply once pep reports it loaded (or failed)
	local group = vim.api.nvim_create_augroup("configs_colorscheme_wait", { clear = true })
	vim.api.nvim_create_autocmd("User", {
		group = group,
		pattern = { "pepLoad", "pepLoadError" },
		callback = function(ev)
			if not (ev.data and ev.data.name == name) then
				return
			end
			vim.api.nvim_del_augroup_by_id(group)
			if ev.match == "pepLoad" then
				vim.schedule(on_ready)
			else
				vim.notify(("Failed to load plugin %s for %s"):format(name, scheme), vim.log.levels.ERROR)
			end
		end,
	})
	vim.notify(("Loading %s…"):format(name), vim.log.levels.INFO)
	return true
end

-- Persist the scheme, make sure its plugin is loaded, then apply it.
-- Use this instead of `:colorscheme` to switch
M.set_scheme = function(scheme)
	if not M.write_scheme(scheme) then
		vim.notify(("%s is not an available colorscheme"):format(tostring(scheme)), vim.log.levels.WARN)
		return false
	end
	return ensure_plugin(scheme, function()
		return M.load_scheme(scheme)
	end)
end
-- Don't fade out "unused" code (DiagnosticUnnecessary links to Comm
-- Re-applied on ColorScheme because colorschemes set it again.
function M.keep_unused_readable()
	vim.api.nvim_set_hl(0, "DiagnosticUnnecessary", {})
end

function M.apply_custom_highlights()
	-- [1] Core UI & Transparency
	local transparent_groups = {
		"Normal",
		"NormalNC",
		"LineNr",
		"Folded",
		"SignColumn",
		"EndOfBuffer",
		"VertSplit",
		"WinSeparator",
		"StatusLine",
		"StatusLineNC",
	}
	for _, group in ipairs(transparent_groups) do
		vim.api.nvim_set_hl(0, group, { fg = colors.text, bg = colors.none, ctermbg = colors.none })
	end

	local highlights = {
		-- UI Elements
		CmpItemMenu = { fg = colors.surface2 },
		CursorLineNr = { fg = colors.text, bold = true },
		FloatBorder = { bg = colors.base, fg = colors.surface0 },
		NormalFloat = { fg = colors.text, bg = colors.base },
		LineNr = { fg = colors.overlay0 },
		Pmenu = { bg = colors.mantle, fg = colors.text },
		PmenuSel = { bg = colors.surface0, fg = colors.text },
		Question = { fg = colors.blue },
		WarningMsg = { fg = colors.yellow },
		ErrorMsg = { fg = colors.red },
		YankHighlight = { bg = colors.surface2 },
		VertSplit = { bg = colors.none, fg = colors.surface0 },
		Visual = { bg = colors.surface1 },
		Search = { bg = colors.surface1, fg = colors.text },
		CurSearch = { bg = colors.yellow, fg = colors.base },
		Directory = { fg = colors.blue, bold = true },
		NonText = { fg = colors.surface2 },
		SpecialKey = { fg = colors.surface2 },

		-- [3] Plugin: WhichKey
		WhichKey = { fg = colors.pink },
		WhichKeyGroup = { fg = colors.blue },
		WhichKeySeparator = { fg = colors.overlay1 },
		WhichKeyDesc = { fg = colors.teal },
		WhichKeyFloat = { bg = colors.mantle },
		WhichKeyValue = { fg = colors.overlay1 },

		-- [4] Plugin: Other Integrations
		GitSignsChange = { fg = colors.peach },
		GitSignsAdd = { fg = colors.green },
		GitSignsDelete = { fg = colors.red },
		BlinkCmpLabelMatch = { fg = colors.blue, bold = true },
		YankyYanked = { bg = colors.surface2 },

		-- [5] Debugger (DAP)
		DapBreakpoint = { fg = colors.red, bold = true },
		DiagnosticErrorLine = { bg = "#51202A" },
		TreeCurrentFile = { fg = colors.yellow, bold = true },
		DapStopped = { fg = colors.green },
		DapLogPoint = { fg = colors.yellow },

		-- [6] Diagnostics
		DiagnosticError = { fg = colors.red },
		DiagnosticWarn = { fg = colors.yellow },
		DiagnosticInfo = { fg = colors.sky },
		DiagnosticHint = { fg = colors.teal },
		DiagnosticUnderlineError = { sp = colors.red, undercurl = true },
		DiagnosticUnderlineWarn = { sp = colors.yellow, undercurl = true },
		DiagnosticUnderlineInfo = { sp = colors.sky, undercurl = true },
		DiagnosticUnderlineHint = { sp = colors.teal, undercurl = true },
		DiagnosticUnnecessary = { fg = colors.overlay0, undercurl = true },

		-- [7] Syntax Overrides (General)
		Identifier = { fg = colors.text },
		Boolean = { fg = colors.mauve },
		Number = { fg = colors.mauve },
		Float = { fg = colors.mauve },
		PreProc = { fg = colors.mauve },
		PreCondit = { fg = colors.mauve },
		Include = { fg = colors.mauve },
		Define = { fg = colors.mauve },
		Conditional = { fg = colors.red },
		Repeat = { fg = colors.red },
		Keyword = { fg = colors.red },
		Typedef = { fg = colors.red },
		Exception = { fg = colors.red },
		Statement = { fg = colors.red },
		Error = { fg = colors.red },
		StorageClass = { fg = colors.peach },
		Tag = { fg = colors.peach },
		Label = { fg = colors.peach },
		Structure = { fg = colors.peach },
		Operator = { fg = colors.peach },
		Title = { fg = colors.peach, bold = true },
		Special = { fg = colors.yellow },
		SpecialChar = { fg = colors.yellow },
		Type = { fg = colors.yellow, bold = true },
		Function = { fg = colors.green, bold = true },
		Delimiter = { fg = colors.subtext2 },
		Ignore = { fg = colors.subtext2 },
		Macro = { fg = colors.teal },
		String = { fg = colors.teal },
		Comment = { fg = colors.overlay1, italic = true },

		-- Spell checking
		SpellBad = { undercurl = true },
		SpellCap = { undercurl = false },
		SpellLocal = { undercurl = false },
		SpellRare = { undercurl = false },

		-- [8] Treesitter & LSP Highlighting (Comprehensive)
		["@variable"] = { fg = colors.text },
		["@variable.builtin"] = { fg = colors.red },
		["@variable.parameter"] = { fg = colors.text },
		["@variable.member"] = { fg = colors.blue },
		["@property"] = { fg = colors.blue },
		["@field"] = { fg = colors.blue },
		["@parameter"] = { fg = colors.text },
		["@constant"] = { fg = colors.text },
		["@constant.builtin"] = { fg = colors.mauve },
		["@constructor"] = { fg = colors.green, bold = true },
		["@module"] = { fg = colors.yellow },
		["@namespace"] = { fg = colors.yellow },
		["@label"] = { fg = colors.peach },
		["@attribute"] = { fg = colors.mauve },
		["@none"] = { fg = colors.text },

		-- Language specific
		["@tag"] = { fg = colors.peach },
		["@tag.attribute"] = { fg = colors.green },
		["@tag.delimiter"] = { fg = colors.green },

		-- Feature Files (Cucumber/Gherkin)
		["@gherkin.feature"] = { fg = colors.peach, bold = true },
		["@gherkin.scenario"] = { fg = colors.peach, bold = true },
		["@gherkin.step"] = { fg = colors.text },
		["@gherkin.keyword"] = { fg = colors.peach, bold = true },
		["@gherkin.text"] = { fg = colors.text },
		["@gherkin.parameter"] = { fg = colors.sky },
		["@gherkin.tag"] = { fg = colors.mauve },
		["@keyword.gherkin"] = { fg = colors.peach, bold = true },
		["@string.gherkin"] = { fg = colors.teal },
		["@cucumber.step"] = { fg = colors.text },
		["@cucumber.keyword"] = { fg = colors.peach, bold = true },
		gherkinFeature = { fg = colors.peach, bold = true },
		gherkinScenario = { fg = colors.peach, bold = true },
		gherkinKeyword = { fg = colors.peach, bold = true },
		gherkinStep = { fg = colors.text },
		gherkinText = { fg = colors.text },
		gherkinParameter = { fg = colors.sky },
		gherkinTags = { fg = colors.mauve },

		-- Git Commit
		gitcommitSummary = { fg = colors.red, bold = true },
		gitcommitHeader = { fg = colors.peach },
		gitcommitOverflow = { fg = colors.red },
		gitcommitSelectedFile = { fg = colors.green },
		gitcommitDiscardedFile = { fg = colors.red },

		-- Markdown
		["@markup.heading.1.markdown"] = { fg = colors.yellow, bold = true },
		["@markup.heading.2.markdown"] = { fg = colors.peach, bold = true },
		["@markup.heading.3.markdown"] = { fg = colors.green, bold = true },
		["@markup.heading.4.markdown"] = { fg = colors.teal, bold = true },
		["@markup.heading.5.markdown"] = { fg = colors.blue, bold = true },
		["@markup.heading.6.markdown"] = { fg = colors.mauve, bold = true },
		["@markup.list"] = { fg = colors.peach },
		["@markup.list.checked"] = { fg = colors.green, strikethrough = true },
		["@markup.list.unchecked"] = { fg = colors.overlay1 },
		["@markup.link"] = { fg = colors.teal, underline = true },
		["@markup.link.label"] = { fg = colors.sky, bold = true },
		["@markup.link.url"] = {
			fg = colors.overlay0,
			underline = true,
			italic = true,
		},
		["@markup.raw"] = { fg = colors.green, bg = colors.surface0 },
		["@markup.raw.block"] = { fg = colors.text, bg = colors.surface0 },
		["@markup.raw.delimiter"] = { fg = colors.overlay0 },
		["@markup.italic"] = { fg = colors.subtext1, italic = true },
		["@markup.strong"] = { fg = colors.text, bold = true },
		["@markup.strikethrough"] = {
			fg = colors.overlay1,
			strikethrough = true,
		},
		["@markup.quote"] = {
			fg = colors.subtext0,
			italic = true,
			bg = colors.surface0,
		},

		-- LSP Semantic Tokens
		["@lsp.type.variable"] = { link = "@variable" },
		["@lsp.type.property"] = { link = "@property" },
		["@lsp.type.function"] = { link = "@function" },
		["@lsp.type.parameter"] = { fg = colors.text },
		["@lsp.type.member"] = { link = "@variable.member" },
		["@lsp.type.type"] = { link = "@type" },
		["@lsp.type.class"] = { link = "@type" },
		["@lsp.type.enum"] = { link = "@type" },
		["@lsp.type.enumMember"] = { link = "@variable.member" },
		["@lsp.type.namespace"] = { link = "@namespace" },
		["@lsp.typemod.variable.defaultLibrary"] = {
			link = "@variable.builtin",
		},

		-- Diff & Git (Fixes vdiff issues)
		DiffAdd = { bg = "#374a2f", fg = colors.none },
		DiffChange = { bg = "#2e3a4a", fg = colors.none },
		DiffDelete = { bg = "#4a2f2f", fg = colors.red },
		DiffText = { bg = "#3a5060", fg = colors.none },
		DiffTextAdd = { bg = "#2a5040", fg = colors.none }, -- 0.12: added text within a changed line
		diffAdded = { fg = colors.green },
		diffRemoved = { fg = colors.red },
		diffChanged = { fg = colors.blue },
		VDiffActiveFile = { link = "Search" },

		-- New highlight groups
		SnippetTabstopActive = { bg = colors.surface1, underline = true }, -- active snippet tabstop
		PmenuBorder = { fg = colors.surface2, bg = colors.mantle }, -- completion popup border (pumborder)
		PmenuShadow = { bg = colors.crust }, -- completion popup shadow
		OkMsg = { fg = colors.green }, -- success messages
		StderrMsg = { fg = colors.red }, -- stderr messages
		StdoutMsg = { fg = colors.text }, -- stdout messages
	}

	for group, opts in pairs(highlights) do
		vim.api.nvim_set_hl(0, group, opts)
	end
end

vim.api.nvim_create_autocmd("ColorScheme", { callback = M.keep_unused_readable })

-- :Colorscheme <name>  (completes from M.colorschemes)
vim.api.nvim_create_user_command("Colorscheme", function(opts)
	M.set_scheme(opts.args)
end, {
	nargs = 1,
	complete = function(lead)
		return vim.tbl_filter(function(name)
			return name:find(lead, 1, true) == 1
		end, M.colorschemes)
	end,
	desc = "Save and load a colorscheme",
})

local group = vim.api.nvim_create_augroup("configs_colorscheme_persist", { clear = true })

-- Set M._current at startup
vim.api.nvim_create_autocmd("VimEnter", {
	group = group,
	once = true,
	callback = function()
		if not M._current then
			M.init()
		end
	end,
})

return M
