vim.g.netrw_banner = 0 -- hide the top banner
vim.g.netrw_winsize = 25 -- fix the left split width
vim.g.netrw_browse_split = 0 -- open files in the previous window
vim.g.netrw_altfile = 1 -- keep the alternate file correct
vim.g.netrw_liststyle = 1 -- Long listing view
vim.g.netrw_sort_by = "size"

vim.api.nvim_create_autocmd("FileType", {
	pattern = "netrw",
	callback = function(args)
		local opts = { buffer = args.buf, silent = true }
		vim.keymap.set("n", "q", ":Lexplore<cr>", opts)
		vim.keymap.set("n", "<esc>", ":Lexplore<cr>", opts)
	end,
})
local function augroup(name, opts)
	opts = opts or { clear = true }
	return vim.api.nvim_create_augroup("user_" .. name, opts)
end

---------------------------------------------------------------------------
-- Netrw buffer mappings
---------------------------------------------------------------------------
vim.api.nvim_create_autocmd("FileType", {
	group = augroup("NetrwMappings", { clear = true }),
	pattern = "netrw",
	callback = function(ev)
		local buf = ev.buf
		local map = function(lhs, rhs, opts)
			opts = vim.tbl_extend(
				"force",
				{ buffer = buf, silent = true },
				opts or {}
			)
			vim.keymap.set("n", lhs, rhs, opts)
		end

		map("<C-c>", "<cmd>bd<CR>", { desc = "Close netrw buffer" })
		map("<Tab>", "mf", { remap = true, desc = "Mark file" })
		map("<S-Tab>", "mF", { remap = true, desc = "Unmark all files" })

		map("%", function()
			local dir = vim.b.netrw_curdir or vim.fn.expand("%:p:h")
			vim.ui.input({ prompt = "Enter filename: " }, function(input)
				if not input or input == "" then
					return
				end
				vim.fn.system({ "touch", dir .. "/" .. input })
				vim.api.nvim_feedkeys(vim.keycode("<C-l>"), "n", false)
			end)
		end, { desc = "Create file" })
	end,
})
