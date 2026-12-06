return {
	group = "ai",
	event = { "BufReadPost" },
	order = 50,
	{ -- claude-code.nvim (Claude AI)
		"greggh/claude-code.nvim",
		cmd = {
			"ClaudeCode",
			"ClaudeCodeContinue",
			"ClaudeCodeResume",
			"ClaudeCodeVerbose",
			"ClaudeWork",
			"ClaudePersonal",
			"ClaudeSwitch",
		},
		keys = { { "<C-,>", mode = "n", desc = "Toggle Claude Code" } },
		config = function()
			local claude_profiles = {
				work = "CLAUDE_CONFIG_DIR=~/.claudework claude",
				personal = "CLAUDE_CONFIG_DIR=~/.claude claude",
			}
			local claude_active_profile = "work"

			local profiles = claude_profiles

			local function kill_existing_terminal()
				local cc = require("claude-code")
				for id, bufnr in pairs(cc.claude_code.instances) do
					if bufnr and vim.api.nvim_buf_is_valid(bufnr) then
						local win_ids = vim.fn.win_findbuf(bufnr)
						for _, win_id in ipairs(win_ids) do
							pcall(vim.api.nvim_win_close, win_id, true)
						end
						pcall(vim.api.nvim_buf_delete, bufnr, { force = true })
					end
					cc.claude_code.instances[id] = nil
				end
			end

			local function set_profile(name)
				if not profiles[name] then
					vim.notify(
						"Claude: unknown profile '" .. name .. "'",
						vim.log.levels.ERROR
					)
					return
				end
				local cc = require("claude-code")
				if name ~= claude_active_profile then
					kill_existing_terminal()
					claude_active_profile = name
				end
				cc.config.command = profiles[name]
				cc.toggle()
			end

			vim.api.nvim_create_user_command("ClaudeWork", function()
				set_profile("work")
			end, { desc = "Open Claude Code with work profile" })

			vim.api.nvim_create_user_command("ClaudePersonal", function()
				set_profile("personal")
			end, { desc = "Open Claude Code with personal profile" })

			vim.api.nvim_create_user_command("ClaudeSwitch", function()
				vim.ui.select(vim.tbl_keys(profiles), {
					prompt = "Claude profile:",
					format_item = function(name)
						local marker = name == claude_active_profile
								and " (active)"
							or ""
						return name .. marker
					end,
				}, function(choice)
					if choice then
						set_profile(choice)
					end
				end)
			end, { desc = "Pick a Claude Code profile" })

			require("claude-code").setup({
				window = {
					split_ratio = 0.42,
					position = "vertical",
					enter_insert = false,
					hide_numbers = true,
					hide_signcolumn = true,
				},
				refresh = {
					enable = true,
					updatetime = 100,
					timer_interval = 1000,
					show_notifications = true,
				},
				git = { use_git_root = true },
				shell = {
					separator = "&&",
					pushd_cmd = "pushd",
					popd_cmd = "popd",
				},
				-- Command used to launch Claude Code
				command = profiles[claude_active_profile],
				command_variants = {
					continue = "--continue",
					resume = "--resume",
					verbose = "--verbose",
				},
				-- Keymaps
				keymaps = {
					toggle = { normal = "<C-,>", terminal = false },
					window_navigation = true,
					scrolling = true,
				},
			})
		end,
	},
	{ -- blink.cmp: A completion engine...
		"saghen/blink.cmp",
		deps = { "fang2hou/blink-copilot" },
		event = { "InsertEnter" },
		-- group = "completion",
		opts = function(_, opts)
			-- Ensure the nested tables exist safely
			opts.sources = opts.sources or {}
			opts.sources.default = opts.sources.default or {}

			-- Mutate by adding a new completion source to the list
			table.insert(opts.sources.default, "copilot")

			-- Define the provider options inline
			opts.sources.providers =
				vim.tbl_deep_extend("force", opts.sources.providers or {}, {
					copilot = {
						name = "copilot",
						module = "blink-copilot",
						score_offset = 100,
						async = true,
					},
				})
			return opts
		end,
	},
	{ -- Copilot (Code only)
		"github/copilot.vim.git",
		init = function()
			vim.g.copilot_no_maps = true
			vim.g.copilot_filetypes = {
				["*"] = false,
				lua = true,
				python = true,
				typescript = true,
				javascript = true,
				go = true,
				rust = true,
				sh = true, -- etc.
			}
		end,
		config = function()
			-- Block the normal Copilot suggestions
			vim.api.nvim_create_augroup("github_copilot", { clear = true })
			vim.api.nvim_create_autocmd({ "FileType", "BufUnload" }, {
				group = "github_copilot",
				callback = function(args)
					vim.fn["copilot#On" .. args.event]()
				end,
			})
			vim.fn["copilot#OnFileType"]()
		end,
	},
	-- {
	--  "huggingface/llm.nvim",
	--     cmd = "LLM",
	--     config = function()
	--         local llm = require("llm")
	--         llm.setup({
	--             api_token = "", -- cf Install paragraph
	--             model = "bigcode/starcoder2-15b",
	--             backend = "huggingface"
	--         })
	--     end
	-- }
}
