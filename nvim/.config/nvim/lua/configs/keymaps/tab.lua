-- ═══════════════════════════════════════════════════════════
-- TAB MANAGEMENT (when you need multiple workspaces)
-- ═══════════════════════════════════════════════════════════
local tab = {}

-- Read-only float: a nofile buffer, so no LSP attaches and nothing is saved
local function open_file_in_tab()
	vim.ui.input(
		{ prompt = "File to open in new tab: ", completion = "file" },
		function(path)
			if path and path ~= "" then
				vim.cmd({ cmd = "tabnew", args = { path } })
			end
		end
	)
end

local function duplicate_tab()
	local file = vim.fn.expand("%:p")
	if file == "" then
		vim.cmd.tabnew()
		return
	end

	vim.cmd({ cmd = "tabnew", args = { file } })
end

local function close_tabs_right()
	for tabb = vim.fn.tabpagenr("$"), vim.fn.tabpagenr() + 1, -1 do
		vim.cmd(tabb .. "tabclose")
	end
end

local function close_tabs_left()
	for tabb = vim.fn.tabpagenr() - 1, 1, -1 do
		vim.cmd(tabb .. "tabclose")
	end
end
local last_showtabline = vim.o.showtabline

local function toggle_tabline()
	if vim.o.showtabline ~= 0 then
		last_showtabline = vim.o.showtabline
		vim.o.showtabline = 0
	else
		vim.o.showtabline = last_showtabline
	end
end

-- Tabs
tab.normal = {
	{ "<leader><tab>l", "<cmd>tablast<cr>", "Last Tab", { silent = true } },
	{
		"<leader><tab>o",
		"<cmd>tabonly<cr>",
		"Close Other Tabs",
		{ silent = true },
	},
	{ "<leader><tab>F", "<cmd>tabfirst<cr>", "First Tab", { silent = true } },
	{ "<leader><tab>L", "<Cmd>tablast<CR>", "Last tab", { silent = true } },
	{ "<leader><tab><tab>", "<cmd>tabnew<cr>", "New Tab" },
	{ "<leader><tab>]", "<cmd>tabnext<cr>", "Next Tab" },
	{ "<leader><tab>[", "<cmd>tabprevious<cr>", "Previous Tab" },
	{ "<leader><tab>d", "<cmd>tabclose<cr>", "Close Tab" },
	{ "<leader><tab>r", "<cmd>TabRename<cr>", "Rename Tab" },
	{
		"<leader><tab>M",
		"<Cmd>tabmove<CR>",
		"Move tab to end",
		{ silent = true },
	},
	{ "<Leader><tab>D", duplicate_tab, "Duplicate tab", { silent = true } },
	{
		"<leader><tab>O",
		open_file_in_tab,
		"Open file in new tab",
		{ silent = true },
	},
	{
		"<leader><tab>cr",
		close_tabs_right,
		"Close tabs to the right",
		{ silent = true },
	},
	{
		"<leader><tab>cl",
		close_tabs_left,
		"Close tabs to the left",
		{ silent = true },
	},
	{
		"<leader><tab>l",
		"<Cmd>tabmove +1<CR>",
		"Move tab right",
		{ silent = true },
	},
	{
		"<leader><tab>h",
		"<Cmd>tabmove -1<CR>",
		"Move tab left",
		{ silent = true },
	},
	{ "<leader><tab>u", toggle_tabline, "Toggle tabline", { silent = true } },
}

return tab
