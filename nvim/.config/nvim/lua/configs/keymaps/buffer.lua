-- ═══════════════════════════════════════════════════════════
-- BUFFER NAVIGATION (think browser tabs)
-- ═══════════════════════════════════════════════════════════
local function new_scratch_buffer()
	local buf = vim.api.nvim_create_buf(true, true)
	vim.api.nvim_win_set_buf(0, buf)
end

local function append_to_scratch(lines, opts)
	opts = opts or {}
	-- Normalize a single string into a list of lines
	if type(lines) == "string" then
		lines = vim.split(lines, "\n", { plain = true })
	end

	local win = require("snacks").scratch.open(opts)
	if not (win and win.buf and vim.api.nvim_buf_is_valid(win.buf)) then
		return
	end

	-- Append to the end (or replace line 1 if the buffer is currently empty)
	local line_count = vim.api.nvim_buf_line_count(win.buf)
	local first_line = vim.api.nvim_buf_get_lines(win.buf, 0, 1, false)[1]
	local start_idx = (line_count == 1 and first_line == "") and 0 or line_count

	vim.api.nvim_buf_set_lines(win.buf, start_idx, -1, false, lines)
end

local function close_other_buffers()
	local cur = vim.api.nvim_get_current_buf()
	for _, buf in ipairs(vim.api.nvim_list_bufs()) do
		if
			buf ~= cur
			and vim.bo[buf].buflisted
			and not vim.bo[buf].modified
			and vim.bo[buf].buftype == ""
		then
			vim.api.nvim_buf_delete(buf, {})
		end
	end
end

-- Tab/Shift-Tab: Like browser tabs, feels natural
-- Alternative buffer switching (vim-style)
local buffer = {}

buffer.normal = {
	{ "<Tab>", ":bnext<CR>", "Next Buffer" },
	{ "<S-Tab>", ":bprevious<CR>", "Previous buffer" },
	{ "<leader>bn", ":bnext<CR>", "Next buffer" },
	{ "<leader>bp", ":bprevious<CR>", "Previous buffer" },
	{ "<S-h>", "<cmd>bprevious<cr>", "Prev Buffer" },
	{ "<S-l>", "<cmd>bnext<cr>", "Next Buffer" },
	{ "[b", "<cmd>bprevious<cr>", "Prev Buffer" },
	{ "]b", "<cmd>bnext<cr>", "Next Buffer" },
	{ "<leader>bb", "<cmd>e #<cr>", "Switch to Other Buffer" },
	{ "<leader>`", "<cmd>e #<cr>", "Switch to Other Buffer" },
	{
		"<Leader>bc",
		close_other_buffers,
		"Close other buffers",
		{ silent = true },
	},
	{
		"<Leader>by",
		"<Cmd>%yank +<CR>",
		"Yank buffer to clipboard",
		{ silent = true },
	},
	{
		"<Leader>bs",
		new_scratch_buffer,
		"New scratch buffer",
		{ silent = true },
	},
	{
		"<Leader>ft",
		"<Cmd>terminal<CR>",
		"Terminal in current directory",
		{ silent = true },
	},
	{
		"<C-:>",
		"<Cmd>terminal<CR>",
		"Terminal in current directory",
		{ silent = true },
	},
	{
		-- Send current line (Normal) or selection (Visual) to scratch
		"<leader>sw",
		function()
			local mode = vim.fn.mode()
			local lines
			if mode == "n" then
				lines = { vim.api.nvim_get_current_line() }
			else
				-- Exit visual mode first so '< and '> marks update
				vim.api.nvim_feedkeys(
					vim.api.nvim_replace_termcodes("<Esc>", true, false, true),
					"nx",
					false
				)
				lines = vim.fn.getregion(
					vim.fn.getpos("'<"),
					vim.fn.getpos("'>"),
					{ type = mode }
				)
			end
			append_to_scratch(lines, { ft = vim.bo.filetype })
		end,
		"Write line/selection to Scratch",
		{ mode = { "n", "x" } },
	},
	-- Prompt for live input and send to scratch
	{
		"<leader>si",
		function()
			vim.ui.input({ prompt = "Scratch note: " }, function(input)
				if input and input ~= "" then
					append_to_scratch(input, { ft = "markdown" })
				end
			end)
		end,
		"Input live line to Scratch",
	},
}

return buffer
