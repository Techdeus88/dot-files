-- Snacks pickers for diagnostics and LSP locations.
-- Items carry `file`/`buf` + `pos` ({ lnum 1-based, col 0-based }) so Snacks'
-- built-in "file" preview and "jump" confirm do the navigation.
local M = {}

local SEVERITY = {
	[vim.diagnostic.severity.ERROR] = { "Err", "DiagnosticError" },
	[vim.diagnostic.severity.WARN] = { "Warn", "DiagnosticWarn" },
	[vim.diagnostic.severity.INFO] = { "Info", "DiagnosticInfo" },
	[vim.diagnostic.severity.HINT] = { "Hint", "DiagnosticHint" },
}

---The file an item is about: the filename for an LSP location, the buffer's
---own path otherwise.
---@return string
local function path_of(item)
	if item.filename and item.filename ~= "" then
		return item.filename
	end
	return item.bufnr and vim.api.nvim_buf_get_name(item.bufnr) or ""
end

local function pick(title, items, format)
	if #items == 0 then
		vim.notify("nothing to show", vim.log.levels.INFO, { title = title })
		return
	end
	require("snacks").picker.pick({
		title = title,
		items = items,
		format = format,
		preview = "file",
		confirm = "jump",
	})
end

---@param items table[] diagnostics from vim.diagnostic.get (0-based .lnum/.col)
---@param title string
---@param opts? { scope?: "buffer"|"workspace" }
function M.diagnostics(items, title, opts)
	opts = opts or {}
	local rows = {}
	for _, d in ipairs(items) do
		local file = path_of(d)
		local rel = file ~= "" and vim.fn.fnamemodify(file, ":.") or "[No Name]"
		rows[#rows + 1] = {
			buf = d.bufnr,
			file = file ~= "" and file or nil,
			pos = { d.lnum + 1, d.col },
			severity = d.severity,
			rel = rel,
			message = d.message,
			text = ("%s %s"):format(rel, d.message),
		}
	end
	table.sort(rows, function(a, b)
		if a.severity ~= b.severity then
			return (a.severity or 9) < (b.severity or 9)
		end
		if a.rel ~= b.rel then
			return a.rel < b.rel
		end
		return a.pos[1] < b.pos[1]
	end)
	pick(title, rows, function(item)
		local sev = SEVERITY[item.severity] or { "?", "Comment" }
		local ret = { { ("[%s] "):format(sev[1]), sev[2] } }
		if opts.scope ~= "buffer" then
			ret[#ret + 1] = { item.rel, "SnacksPickerFile" }
			ret[#ret + 1] = { ":", "Comment" }
		end
		ret[#ret + 1] = { tostring(item.pos[1]), "SnacksPickerRow" }
		ret[#ret + 1] = { ": ", "Comment" }
		ret[#ret + 1] = { (item.message:gsub("\n", " ")) }
		return ret
	end)
end

---@param items table[] LSP locations / quickfix items (.filename or .bufnr, 1-based .lnum/.col, .text)
---@param title string
function M.locations(items, title)
	local rows = {}
	for _, loc in ipairs(items) do
		local file = path_of(loc)
		local rel = vim.fn.fnamemodify(file, ":.")
		local line = vim.trim(loc.text or "")
		rows[#rows + 1] = {
			buf = loc.bufnr,
			file = file,
			pos = { loc.lnum or 1, math.max((loc.col or 1) - 1, 0) },
			rel = rel,
			line = line,
			text = ("%s %s"):format(rel, line),
		}
	end
	pick(title, rows, function(item)
		return {
			{ item.rel, "SnacksPickerFile" },
			{ ":", "Comment" },
			{ tostring(item.pos[1]), "SnacksPickerRow" },
			{ ": ", "Comment" },
			{ item.line },
		}
	end)
end

return M
