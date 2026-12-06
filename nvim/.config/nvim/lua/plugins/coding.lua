local function is_closer(text)
	return text:match("^%s*[%]%)}]+[,;]?%s*$") ~= nil
		or text:match("^%s*end[%s%),;]*$") ~= nil
		or text:match("^%s*end%s*%-%-") ~= nil
		or text:match("^%s*fi%s*$") ~= nil
		or text:match("^%s*done%s*$") ~= nil
		or text:match("^%s*esac%s*$") ~= nil
end

-- Custom ufo provider: indent folds where a block's closing line belongs to the block.
-- Returns 0-based {startLine, endLine} ranges, as nvim-ufo expects.
local function cinch_provider(bufnr)
	local lines = vim.api.nvim_buf_get_lines(bufnr, 0, -1, false)
	local ts = vim.bo[bufnr].tabstop
	local sw = vim.bo[bufnr].shiftwidth
	if sw == 0 then
		sw = ts
	end
	local tab = string.rep(" ", ts)

	local level, blank, closer = {}, {}, {}
	for i, text in ipairs(lines) do
		blank[i] = text:match("^%s*$") ~= nil
		if not blank[i] then
			local lead = text:match("^%s*"):gsub("\t", tab)
			level[i] = math.floor(#lead / sw)
			closer[i] = is_closer(text)
		end
	end

	local n = #lines
	local ranges = {}
	local nxt = nil -- next nonblank line index, filled right to left
	local next_nonblank = {}
	for i = n, 1, -1 do
		next_nonblank[i] = nxt
		if not blank[i] then
			nxt = i
		end
	end

	for i = 1, n do
		local nb = next_nonblank[i]
		if not blank[i] and not closer[i] and nb and level[nb] > level[i] then
			local base, last = level[i], i
			for j = i + 1, n do
				if not blank[j] then
					if level[j] > base then
						last = j
					elseif closer[j] and level[j] == base then
						last = j
						break
					else
						break
					end
				end
			end
			if last > i then
				table.insert(ranges, { startLine = i - 1, endLine = last - 1 })
			end
		end
	end
	return ranges
end

-- `first line ⋯ last line (count)` for a closed fold.
local function cinch_fold_text(virt_text, lnum, end_lnum, width, truncate)
	local last = vim.trim(
		vim.api.nvim_buf_get_lines(0, end_lnum - 1, end_lnum, false)[1] or ""
	)
	local suffix = {
		{ " ⋯ ", "Comment" },
		{ last, "Folded" },
		{ " (" .. (end_lnum - lnum + 1) .. ")", "Comment" },
	}
	local suffix_width = 0
	for _, chunk in ipairs(suffix) do
		suffix_width = suffix_width + vim.fn.strdisplaywidth(chunk[1])
	end

	local result, cur = {}, 0
	local target = width - suffix_width
	for _, chunk in ipairs(virt_text) do
		local text, hl = chunk[1], chunk[2]
		local w = vim.fn.strdisplaywidth(text)
		if target > cur + w then
			table.insert(result, chunk)
		else
			text = truncate(text, target - cur)
			table.insert(result, { text, hl })
			cur = cur + vim.fn.strdisplaywidth(text)
			break
		end
		cur = cur + w
	end
	vim.list_extend(result, suffix)
	return result
end

return {
	group = "coding",
	event = { "BufReadPost", "BufNewFile" },
	order = 50,
	{ -- shell-raining: hlchunk.nvim
		"shellRaining/hlchunk.nvim",
		config = function()
			local hlchunk = require("hlchunk")
			-- Embedded icons (no dependency on core.icons)
			local hlchunk_icons = {
				horizontal_line = "─",
				vertical_line = "│",
				left_top = "╭",
				left_bottom = "╰",
				right_arrow = "─",
			}

			hlchunk.setup({
				line_num = { enable = true, style = "#806d9c" },
				chunk = {
					enable = false,
					use_treesitter = true,
					chars = hlchunk_icons,
					style = { { fg = "#00ffff" }, { fg = "#ff00ff" } }, -- Custom colors: Cyan + Magenta
					duration = 50, -- No animation for instant highlighting
					delay = 150, -- Optimized delay for responsive navigation
					max_file_size = 1024 * 1024, -- Performance limit
					error_sign = true, -- Color change on syntax errors (Cyan → Pink)
				},
				indent = {
					enable = false, -- Native leadmultispace handles indent lines
				},
			})

			-- require("hlchunk").setup({
			-- chunk = {
			--     enable = false,
			--     chars = {
			--         horizontal_line = "─",
			--         vertical_line = "│",
			--         left_top = "╭",
			--         left_bottom = "╰",
			--         right_arrow = ">"
			--     },
			--     style = "#806d9c"
			-- }
			-- })
		end,
	},
	{ -- nvim-treesitter: (Language Parsers)
		"nvim-treesitter/nvim-treesitter",
		deps = {
			{
				"nvim-treesitter/nvim-treesitter-context",
				keys = {
					{
						"[x",
						function()
							require("treesitter-context").go_to_context(
								vim.v.count1
							)
						end,
						desc = "Jump to context",
					},
					{
						"<leader>tc",
						"<cmd>TSContext toggle<cr>",
						desc = "Toggle Treesitter context",
					},
				},
			},
			{
				"nvim-treesitter/nvim-treesitter-textobjects",
				version = "main",
			},
			{
				"windwp/nvim-ts-autotag",
				opts = {},
				ft = {
					"javascriptreact",
					"typescriptreact",
					"javascript",
					"typescript",
					"html",
					"vue",
					"php",
				},
			},
		},
		build = ":TSUpdate",
		after = function()
			vim.api.nvim_create_autocmd("User", {
				pattern = "TSUpdate",
				callback = function()
					require("nvim-treesitter.parsers").lua.install_info.generate =
						true
				end,
			})
		end,
		config = function()
			-- ================================
			-- Tree-sitter
			-- ================================
			-- Define languages which will have parsers installed and auto enabled
			-- After changing this, restart Neovim once to install necessary parsers. Wait
			-- for the installation to finish before opening a file for added language(s).
			local ts_languages = {
				"bash",
				"c",
				"comment",
				"cpp",
				"css",
				"diff",
				"dockerfile",
				"gitcommit",
				"git_config",
				"git_rebase",
				"go",
				"gomod",
				"gowork",
				"gosum",
				"html",
				"http",
				"javascript",
				"json",
				"latex",
				"lua",
				"luadoc",
				"luap",
				"make",
				"markdown",
				"markdown_inline",
				"printf",
				"python",
				"query",
				"regex",
				"rust",
				"ssh_config",
				"svelte",
				"typescript",
				"vim",
				"vimdoc",
				"yaml",
				"tsx",
				"scss",
				"typst",
			}
			local isnt_installed = function(lang)
				return #vim.api.nvim_get_runtime_file(
					"parser/" .. lang .. ".*",
					false
				) == 0
			end
			local to_install = vim.tbl_filter(isnt_installed, ts_languages)
			if #to_install > 0 then
				require("nvim-treesitter").install(to_install)
			end

			-- Fixed, small window: height changes between scopes read as flicker
			require("treesitter-context").setup({
				max_lines = 3,
				multiline_threshold = 1,
				trim_scope = "outer",
				min_window_height = 20,
				separator = "-",
				mode = "topline", -- scopes follow the window's top line, not each cursor move
			})
			-- Text objects for treesitter
			require("nvim-treesitter-textobjects").setup({
				select = {
					lookahead = true, -- Automatically jump forward to textobj, similar to targets.vim
				},
				move = { set_jumps = true },
			})
			local sel = require("nvim-treesitter-textobjects.select")
			local move = require("nvim-treesitter-textobjects.move")
			local swap = require("nvim-treesitter-textobjects.swap")
			local map = vim.keymap.set

			-- Text objects: use with d, c, y, v  (e.g. daf, cif, vac)
			for key, obj in pairs({
				af = "@function.outer",
				["if"] = "@function.inner",
				ac = "@class.outer",
				ic = "@class.inner",
				aa = "@parameter.outer",
				ia = "@parameter.inner",
			}) do
				map({ "x", "o" }, key, function()
					sel.select_textobject(obj, "textobjects")
				end)
			end

			-- Motions
			map({ "n", "x", "o" }, "]f", function()
				move.goto_next_start("@function.outer", "textobjects")
			end)
			map({ "n", "x", "o" }, "[f", function()
				move.goto_previous_start("@function.outer", "textobjects")
			end)
			map({ "n", "x", "o" }, "]c", function()
				move.goto_next_start("@class.outer", "textobjects")
			end)
			map({ "n", "x", "o" }, "[c", function()
				move.goto_previous_start("@class.outer", "textobjects")
			end)
			map({ "n", "x", "o" }, "]a", function()
				move.goto_next_start("@parameter.inner", "textobjects")
			end)
			map({ "n", "x", "o" }, "[a", function()
				move.goto_previous_start("@parameter.inner", "textobjects")
			end)

			-- Swap arguments
			map("n", "<leader>a", function()
				swap.swap_next("@parameter.inner")
			end, { desc = "Swap with next parameter" })
			map("n", "<leader>A", function()
				swap.swap_previous("@parameter.inner")
			end, { desc = "Swap with previous parameter" })

			-- vim.g._ts_force_sync_parsing = true
			vim.keymap.set("n", "[T", function()
				require("treesitter-context").go_to_context(vim.v.count1)
			end, { silent = true, desc = "Jump to upper context" })
		end,
	},
	{ -- nvim-ufo: code folding
		"kevinhwang91/nvim-ufo",
		deps = { "kevinhwang91/promise-async" },
		config = function()
			require("ufo").setup({
				provider_selector = function()
					return cinch_provider
				end,
				fold_virt_text_handler = cinch_fold_text,
			})

			vim.keymap.set("n", "zR", require("ufo").openAllFolds)
			vim.keymap.set("n", "zM", require("ufo").closeAllFolds)
		end,
	},
	{ -- substitute: swap text by buffer
		"gbprod/substitute.nvim",
		config = function()
			require("substitute").setup({})
			vim.keymap.set(
				"n",
				"s",
				require("substitute").operator,
				{ noremap = true }
			)
			vim.keymap.set(
				"n",
				"ss",
				require("substitute").line,
				{ noremap = true }
			)
			vim.keymap.set(
				"n",
				"S",
				require("substitute").eol,
				{ noremap = true }
			)
			vim.keymap.set(
				"x",
				"s",
				require("substitute").visual,
				{ noremap = true }
			)
		end,
	},
}
