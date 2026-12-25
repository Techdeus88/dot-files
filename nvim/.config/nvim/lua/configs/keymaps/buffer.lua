-- ═══════════════════════════════════════════════════════════
-- BUFFER NAVIGATION (think browser tabs)
-- ═══════════════════════════════════════════════════════════
local funcs = require("configs.funcs")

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

local buffer = {}

buffer.normal = {
	-- Tab/Shift-Tab: Like browser tabs, feels natural
	-- Alternative buffer switching (vim-style)
	{ "<Tab>", ":bnext<CR>", "Next Buffer" },
	{ "<S-Tab>", ":bprevious<CR>", "Previous buffer" },
	{ "<leader>bn", ":bnext<CR>", "Next buffer" },
	{ "<leader>bp", ":bprevious<CR>", "Previous buffer" },
	{ "<S-h>", "<cmd>bprevious<cr>", "Prev Buffer" },
	{ "<S-l>", "<cmd>bnext<cr>", "Next Buffer" },
	{ "[b", "<cmd>bprevious<cr>", "Prev Buffer" },
	{ "]b", "<cmd>bnext<cr>", "Next Buffer" },
	{ "<leader>bb", "<cmd>e #<cr>", "Switch to Other Buffer" },
	-- Switch to Other Buffer: <leader>bb
	{
		"<leader>fb",
		function()
			require("snacks").picker.buffers()
		end,
		"Buffers",
	},
	-- 	vpick({
	-- 		source = "buffers",
	-- 		title = "Buffers",
	-- 		vim.fn.getbufinfo({ buflisted = 1 }),
	-- 		{
	-- 			title = "Buffers",
	-- 			skip_single = false,
	-- 			filter = true,
	-- 			format = function(item)
	-- 				-- bufname, not the getbufinfo field: that one is the resolved path
	-- 				local name = vim.fn.bufname(item.bufnr)
	-- 				return name ~= "" and name or "[No Name]"
	-- 			end,
	-- 			preview = function(item, ctx)
	-- 				vim.fn.bufload(item.bufnr)
	-- 				ctx.set_buf(item.bufnr)
	-- 			end,
	-- 			on_confirm = function(item)
	-- 				vim.cmd("buffer " .. item.bufnr)
	-- 			end,
	-- 		},
	-- 	})
	{
		"<Leader>bc",
		function()
			funcs.close_other_buffers()
		end,
		"Close other buffers",
		{ silent = true },
	},

	{ "<leader>bb", "<Cmd>buffer #<CR>", "Other buffer" },

	{
		"<leader>bd",
		function()
			funcs.close({ vim.api.nvim_get_current_buf() })
		end,
		"Close buffer",
	},

	{
		"<leader>bD",
		function()
			funcs.close({ vim.api.nvim_get_current_buf() }, true)
		end,
		"Close buffer (force)",
	},

	{
		"<leader>bl",
		function()
			funcs.close(funcs.relative("left"))
		end,
		"Close left buffers",
	},

	{
		"<leader>br",
		function()
			funcs.close(funcs.relative("right"))
		end,
		"Close right buffers",
	},

	{
		"<leader>ba",
		function()
			funcs.close(funcs.listed())
		end,
		"Close all buffers",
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
		-- visual only: normal <leader>sw is snacks' "Visual selection or word"
		{ mode = "x" },
	},
	-- <leader>si is snacks' Icons picker, which has always won it; free a key to bring this back
	-- -- Prompt for live input and send to scratch
	-- {
	-- 	"<leader>si",
	-- 	function()
	-- 		vim.ui.input({ prompt = "Scratch note: " }, function(input)
	-- 			if input and input ~= "" then
	-- 				append_to_scratch(input, { ft = "markdown" })
	-- 			end
	-- 		end)
	-- 	end,
	-- 	"Input live line to Scratch",
	-- },
}

return buffer
