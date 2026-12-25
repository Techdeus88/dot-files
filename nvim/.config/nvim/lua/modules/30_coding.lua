local keys = require("configs.keys")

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
local function fold_provider(bufnr)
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
local function fold_text(virt_text, lnum, end_lnum, width, truncate)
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
	{ -- shell-raining: hlchunk.nvim
		"shellRaining/hlchunk.nvim",
		event = { "BufReadPost", "BufNewFile" },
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
					enable = true,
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
		version = "main",
		event = { "BufReadPost", "BufNewFile" },
		deps = {
			{
				"nvim-treesitter/nvim-treesitter-context",
				keys = keys.spec("nvim-treesitter-context"), -- configs/keymaps/plugins.lua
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
					require("nvim-treesitter.parsers").lua.install_info.generate = true
				end,
			})
		end,
		config = function()
			-- ================================
			-- Tree-sitter
			-- ================================
			-- Parsers install on demand: the first file of a filetype installs that
			-- filetype's parser (and what it requires) if Neovim can't find one.
			-- `:TSInstall <lang>` adds one by hand.
			local requested = {} -- asked for this session, so a failure isn't retried per file
			local queue, busy = {}, false

			local function has_parser(lang)
				return #vim.api.nvim_get_runtime_file(
						"parser/" .. lang .. ".*",
						false
					) > 0
			end

			-- Highlight the open buffers that were waiting for `lang`
			local function start_highlight(lang)
				-- queries looked up before the install are cached as missing
				vim.treesitter.query.get:clear()
				for _, buf in ipairs(vim.api.nvim_list_bufs()) do
					local ft = vim.bo[buf].filetype
					if
						vim.api.nvim_buf_is_loaded(buf)
						and vim.treesitter.language.get_lang(ft) == lang
					then
						-- configs/autocmds.lua decides which buffers get it
						vim.api.nvim_buf_call(buf, function()
							vim.api.nvim_exec_autocmds("FileType", {
								group = "user_TreesitterStart",
								pattern = ft,
								modeline = false,
							})
						end)
					end
				end
			end

			-- One at a time: nvim-treesitter blocks the editor when two installs
			-- share a dependency (tsx and typescript)
			local function install_next()
				local lang = not busy and table.remove(queue, 1)
				if not lang then
					return
				end
				busy = true
				require("nvim-treesitter")
					.install(lang)
					:await(vim.schedule_wrap(function()
						busy = false
						if has_parser(lang) then
							start_highlight(lang)
						end
						install_next()
					end))
			end

			local function ensure_parser(buf)
				-- files only: picker previews and plugin windows don't install
				if not vim.api.nvim_buf_is_loaded(buf) or vim.bo[buf].buftype ~= "" then
					return
				end
				local lang = vim.treesitter.language.get_lang(vim.bo[buf].filetype)
				if
					not lang
					or requested[lang]
					or has_parser(lang)
					or not require("nvim-treesitter.parsers")[lang]
				then
					return
				end
				requested[lang] = true
				queue[#queue + 1] = lang
				install_next()
			end

			vim.api.nvim_create_autocmd("FileType", {
				group = vim.api.nvim_create_augroup(
					"user_TreesitterInstall",
					{ clear = true }
				),
				callback = function(ev)
					ensure_parser(ev.buf)
				end,
			})
			-- The file that loaded this plugin may already have its filetype
			vim.tbl_map(ensure_parser, vim.api.nvim_list_bufs())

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
			keys.set("nvim-treesitter-textobjects") -- objects, motions, swaps
		end,
	},

	{ -- nvim-ufo: code folding
		"kevinhwang91/nvim-ufo",
		deps = { "kevinhwang91/promise-async" },
		event = { "BufReadPost", "BufNewFile" },
		config = function()
			require("ufo").setup({
				provider_selector = function()
					return fold_provider
				end,
				fold_virt_text_handler = fold_text,
			})

			keys.set("nvim-ufo")
		end,
	},

	{ -- substitute: swap text by buffer
		"gbprod/substitute.nvim",
		event = { "BufReadPost", "BufNewFile" },
		config = function()
			require("substitute").setup({})
			keys.set("substitute.nvim")
		end,
	},
	{
		"windwp/nvim-autopairs",
		event = { "InsertEnter" },
		opts = {},
	},
}
