-- peek.lua: show any Lua value, pretty, in a centered float.
--   require('peek')(value, { title = 'my table', depth = 3 })
--   :Peek <lua expression>        e.g. :Peek require('pep').opts

local M = {}

-- Where a function was defined, as a short label safe to embed in a string.
local function where(fn)
	local info = debug.getinfo(fn, "S")
	if info.what == "C" then
		return "builtin"
	end
	local src, kind = info.source or "?", (info.source or ""):sub(1, 1)
	if kind == "@" then -- a file: keep the module path after lua/, else the file name
		src = src:sub(2)
		src = src:match("/lua/(.+)$")
			or (src:find("^/") and vim.fn.fnamemodify(src, ":t"))
			or src
	elseif kind == "=" then -- load(s, '=name')
		src = src:sub(2)
	else -- load(s): the source is the code itself
		src = "string"
	end
	-- No quotes or escapes, so vim.inspect keeps "…" and the unquote below matches.
	src = src:gsub("[%c\"'\\]", "")
	return ("%s:%d"):format(src, info.linedefined)
end

-- Render a value as readable Lua: sorted keys, no metatables,
-- functions shown with where they were defined.
function M.format(value, opts)
	opts = opts or {}
	local text = vim.inspect(value, {
		depth = opts.depth,
		process = function(item, path)
			if path[#path] == vim.inspect.METATABLE then
				return nil
			end
			if type(item) == "function" then
				return ("\1function() end --[[ %s ]]\1"):format(where(item))
			end
			if item == vim.NIL then
				return "\1vim.NIL\1"
			end
			return item
		end,
	})
	-- Unquote the markers so functions read as code, not strings.
	return (text:gsub('"\\1(.-)\\1"', "%1"))
end

function M.open(value, opts)
	opts = opts or {}
	local lines = vim.split(M.format(value, opts), "\n")

	local width = #(opts.title or "") + 4
	for _, l in ipairs(lines) do
		width = math.max(width, vim.fn.strdisplaywidth(l))
	end
	width = math.min(width + 2, math.floor(vim.o.columns * 0.8))
	local height = math.min(#lines, math.floor(vim.o.lines * 0.8))

	local buf = vim.api.nvim_create_buf(false, true)
	vim.api.nvim_buf_set_lines(buf, 0, -1, false, lines)
	vim.bo[buf].modifiable = false
	vim.bo[buf].bufhidden = "wipe"
	vim.bo[buf].filetype = "lua"

	local win = vim.api.nvim_open_win(buf, true, {
		relative = "editor",
		style = "minimal",
		border = "rounded",
		title = (" %s "):format(opts.title or "peek"),
		title_pos = "center",
		footer = " q close · za fold · zM/zR all ",
		footer_pos = "right",
		width = width,
		height = height,
		row = math.floor((vim.o.lines - height) / 2) - 1,
		col = math.floor((vim.o.columns - width) / 2),
	})

	local wo = vim.wo[win]
	wo.cursorline = true
	wo.wrap = false
	wo.foldmethod = "indent"
	wo.foldlevel = opts.foldlevel or 2
	wo.foldtext = "" -- show the folded line itself, highlighted
	wo.fillchars = "fold: "
	wo.winhighlight = "NormalFloat:Normal,FloatBorder:FloatBorder"

	for _, lhs in ipairs({ "q", "<Esc>" }) do
		vim.keymap.set(
			"n",
			lhs,
			"<cmd>close<cr>",
			{ buffer = buf, nowait = true }
		)
	end
	vim.keymap.set("n", "<CR>", "za", { buffer = buf })
	return buf, win
end

setmetatable(M, {
	__call = function(_, ...)
		return M.open(...)
	end,
})

vim.api.nvim_create_user_command("Peek", function(cmd)
	local chunk, err = load("return " .. cmd.args, "=Peek")
	if not chunk then
		return vim.notify(err, vim.log.levels.ERROR)
	end
	local ok, value = pcall(chunk)
	if not ok then
		return vim.notify(value, vim.log.levels.ERROR)
	end
	M.open(value, { title = cmd.args })
end, { nargs = "+", complete = "lua", desc = "Show a Lua value in a float" })

return M
