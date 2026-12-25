return {
	{ -- blink.cmp (+ mini.snippets, friendly-snippets)
		"saghen/blink.cmp",
		-- version = vim.version.range("1.x"),
		version = "main",
		deps = {
			"Kaiser-Yang/blink-cmp-avante", -- autocompletion for blink.cmp
			"saghen/blink.lib",
			"rafamadriz/friendly-snippets",
			"moyiz/blink-emoji.nvim",
		},
		event = { "InsertEnter" },
		build = function()
			-- Build the rust fuzzy matcher (`cargo build --release`) without blocking.
			-- Rebuild any time with `:BlinkCmp build` (log: `:BlinkCmp build-log`).
			local async = vim.async
			return async.run(function()
				-- blink returns its own Task type, so adapt it to a callback and
				-- suspend this vim.async task until cargo finishes.
				local ok, err = async.await(function(done)
					-- v2 (main): blink.cmp.build() -> blink.lib.Task (on_resolve/on_reject)
					-- v1:        blink.cmp.fuzzy.build.build() -> blink.cmp.Task (on_completion/on_failure)
					local cmp = require("blink.cmp")
					local task = cmp.build and cmp.build()
						or require("blink.cmp.fuzzy.build").build()
					local on_ok = task.on_resolve or task.on_completion
					local on_err = task.on_reject or task.on_failure
					on_ok(task, function()
						done(true)
					end)
					on_err(task, function(e)
						done(false, e)
					end)
					task:on_cancel(function()
						done(false, "cancelled")
					end)
					-- closed by vim.async if this task is cancelled mid-build
					return {
						close = function(_, on_closed)
							task:cancel()
							if on_closed then
								on_closed()
							end
						end,
					}
				end)
				if not ok then
					error(("blink.cmp build failed: %s"):format(vim.inspect(err)), 0)
				end
			end)
		end,
		opts = function()
			local function get_lsp_completion_context(completion)
				local ok, source_name = pcall(function()
					return vim.lsp.get_client_by_id(completion.client_id).name
				end)
				if not ok then
					return nil
				end

				if source_name == "vtsls" then
					return completion.detail
				elseif source_name == "basedpyright" and completion.labelDetails ~= nil then
					return completion.labelDetails.description
				elseif source_name == "texlab" then
					return completion.detail
				elseif source_name == "clangd" then
					local doc = completion.documentation
					if doc == nil then
						return nil
					end

					local import_str = doc.value:gsub("[\n]+", "")

					local str = import_str:match("<(.-)>")
					if str then
						return "<" .. str .. ">"
					end

					str = import_str:match("[\"'](.-)[\"']")
					if str then
						return '"' .. str .. '"'
					end

					return nil
				end
			end
			return {
				signature = { enabled = true },
				sources = {
					default = {
						"lsp",
						"path",
						"snippets",
						"buffer",
						"emoji",
						"avante",
					},
					per_filetype = {
						opencode_ask = { "lsp", "buffer" },
						sql = { "dadbod", "snippets", "buffer" },
						mysql = { "dadbod", "snippets", "buffer" },
						plsql = { "dadbod", "snippets", "buffer" },
					},
					providers = {
						avante = {
							module = "blink-cmp-avante",
							name = "Avante",
							opts = {},
						},
						dadbod = {
							name = "Dadbod",
							module = "vim_dadbod_completion.blink",
						},
						buffer = {
							name = "buffer",
							max_items = 4,
						},
						emoji = {
							module = "blink-emoji",
							name = "Emoji",
							score_offset = 15, -- Tune by preference
							opts = {
								insert = true, -- Insert emoji (default) or complete its name
								---@type string|table|fun():table
								trigger = function()
									return { ":" }
								end,
							},
							should_show_items = function()
								return vim.tbl_contains(
									-- Enable emoji completion only for git commits and markdown.
									-- By default, enabled for all file-types.
									{ "gitcommit", "markdown", "text" },
									vim.o.filetype
								)
							end,
						},
						lsp = {
							name = "LSP",
							fallbacks = {},
						},
						path = {
							name = "path",
							opts = {
								get_cwd = function(_)
									return vim.fn.getcwd()
								end,
							},
						},
						snippets = {
							name = "snippets",
						},
					},
				},
				keymap = {
					["<C-space>"] = {
						"show",
						"show_documentation",
						"hide_documentation",
					},
					["<Tab>"] = {
						function(blink)
							if blink.snippet_active() then
								return blink.accept()
							else
								return blink.select_and_accept()
							end
						end,
						"snippet_forward",
						"fallback",
					},
					["<S-Tab>"] = { "snippet_backward", "fallback" },
					["<C-p>"] = { "select_prev", "fallback" },
					["<C-n>"] = { "select_next", "fallback" },
					["<C-b>"] = { "scroll_documentation_up", "fallback" },
					["<C-f>"] = { "scroll_documentation_down", "fallback" },
					["<Up>"] = { "fallback" },
					["<Down>"] = { "fallback" },
				},
				cmdline = {
					keymap = {
						["<Tab>"] = {
							"show_and_insert_or_accept_single",
							"select_next",
						},
						["<C-p>"] = { "select_prev", "fallback" },
						["<C-n>"] = { "select_next", "fallback" },
						["<Up>"] = { "fallback" },
						["<Down>"] = { "fallback" },
					},
					completion = {
						menu = { auto_show = true },
					},
				},
				snippets = { preset = "mini_snippets" },
				completion = {
					keyword = {
						range = "full",
					},
					list = {
						selection = { preselect = true, auto_insert = false },
					},
					documentation = {
						window = {
							border = "rounded",
							min_width = 20,
							max_width = 100,
						},
						auto_show = true,
						auto_show_delay_ms = 500,
					},
					menu = {
						min_width = 34,
						max_height = 10,
						draw = {
							treesitter = { "lsp" },
							align_to = "cursor",
							padding = 1,
							gap = 3,
							columns = {
								{ "kind_icon", gap = 1, "label" },
								{ "label_description" },
							},
							components = {
								kind_icon = {
									ellipsis = false,
									text = function(ctx)
										return ctx.kind_icon
									end,
									highlight = function(ctx)
										return "BlinkCmpKind" .. ctx.kind
									end,
								},
								label = {
									width = {
										fill = true,
										max = 60,
									},
									text = function(ctx)
										return ctx.label .. ctx.label_detail
									end,
									highlight = function(ctx)
										local highlights = {
											{
												0,
												#ctx.label,
												group = ctx.deprecated and "BlinkCmpLabelDeprecated" or "BlinkCmpLabel",
											},
										}
										if ctx.label_detail then
											table.insert(highlights, {
												#ctx.label,
												#ctx.label + #ctx.label_detail,
												group = "BlinkCmpLabelDetail",
											})
										end

										for _, idx in ipairs(ctx.label_matched_indices) do
											table.insert(highlights, {
												idx,
												idx + 1,
												group = "BlinkCmpLabelMatch",
											})
										end

										return highlights
									end,
								},
								label_description = {
									text = function(ctx)
										return get_lsp_completion_context(ctx.item)
									end,
									highlight = "BlinkCmpLabelDescription",
								},
							},
						},
					},
				},
				appearance = {
					nerd_font_variant = "normal",
					kind_icons = require("configs.icons").kind_icons_spaced,
					use_nvim_cmp_as_default = false,
				},
			}
		end,
		config = function(_, opts)
			-- blink.cmp v2 dropped `blink.cmp.lib.async`, but blink-emoji.nvim still
			-- requires it (only for `async.task.empty():map(...)`). Map it onto
			-- v2's `blink.lib.task`; skipped on v1, where the real module exists.
			if
				#vim.api.nvim_get_runtime_file("lua/blink/cmp/lib/async.lua", false)
					== 0
				and not package.preload["blink.cmp.lib.async"]
			then
				package.preload["blink.cmp.lib.async"] = function()
					local task = require("blink.lib.task")
					return {
						task = setmetatable({
							empty = function()
								return task.resolve()
							end,
						}, { __index = task }),
					}
				end
			end

			-- Define language patterns to work better with 'friendly-snippets'
			local latex_patterns = { "latex/**/*.json", "**/latex.json" }
			local lang_patterns = {
				tex = latex_patterns,
				plaintex = latex_patterns,
				-- Recognize special injected language of markdown tree-sitter parser
				markdown_inline = { "markdown.json" },
			}

			local snippets = require("mini.snippets")
			local config_path = vim.fn.stdpath("config")

			snippets.setup({
				snippets = {
					-- Always load 'snippets/global.json' from config directory
					snippets.gen_loader.from_file(config_path .. "/snippets/global.json"),
					-- Load from 'snippets/' directory of plugins, like 'friendly-snippets'
					snippets.gen_loader.from_lang({
						lang_patterns = lang_patterns,
					}),
				},
				mappings = {
					stop = "<C-c>",
				},
				expand = {
					insert = function(snippet)
						return require("mini.snippets").default_insert(snippet, {
							empty_tabstop = "",
							empty_tabstop_final = "†",
						})
					end,
				},
			})
			require("blink.cmp").setup(opts)
		end,
	},
}
