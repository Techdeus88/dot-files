-- ═══════════════════════════════════════════════════════════
-- WINDOW MANAGEMENT (splitting and navigation)
-- ═══════════════════════════════════════════════════════════
local window = {}

local opts = { noremap = true, silent = true }
local remap = { remap = true }

window.normal = {
	-- Move between windows with Ctrl+hjkl (like tmux)
	{ "<C-h>", "<C-w>h", "Go to Left Window", remap },
	{ "<C-j>", "<C-w>j", "Go to Lower Window", remap },
	{ "<C-k>", "<C-w>k", "Go to Upper Window", remap },
	{ "<C-l>", "<C-w>l", "Go to Right Window", remap },
	-- Resize windows with Ctrl+Shift+arrows (macOS friendly)
	{ "<C-S-Up>", "<cmd>resize +5<CR>", "Resize Up", opts },
	{ "<C-S-Down>", "<cmd>resize -5<CR>", "Resize Down", opts },
	{ "<C-S-Left>", "<cmd>vertical resize -5<CR>", "Resize Left", opts },
	{ "<C-S-Right>", "<cmd>vertical resize +5<CR>", "Resize Right", opts },
	-- Window splitting
	{ "<leader>ww", "<C-W>p", "Other Window", remap },
	{ "<leader>wq", "<C-W>c", "Close Window", remap },
	{ "<leader>w-", "<C-W>s", "Split Window Below", remap },
	{ "<leader>sh", "<C-W>s", "Split Window Below", remap },
	{ "<leader>w|", "<C-W>v", "Split Window Right", remap },
	{ "<leader>|", "<C-W>v", "Split Window Right", remap },
	{ "<leader>sv", "<C-W>v", "Split Window Right", remap },
}

return window
