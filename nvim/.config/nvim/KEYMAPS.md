# Keymaps cheat-sheet

Leader is `<Space>`, local leader is `,` (set by packman in `init.lua`). `<leader>?` shows a
buffer's keymaps and which-key labels the groups (spec in `lua/plugins/ui.lua`).

Where mappings live:

- General: `plugin/20_keymaps.lua`
- LSP (buffer-local, set on attach): `plugin/langs/10_languages.lua`
- Tabline cycling and `<leader>bd`: `plugin/ui/tabline.lua`
- Floating terminal: `plugin/ui/terminal.lua`
- Tooling picker (`<leader>ut`): `plugin/ui/tooling.lua`
- Plugin-owned keys: the plugin's spec in `lua/plugins/*.lua`

Each key has one owner. Neovim defaults and mini.nvim mappings are not redefined.

## Leader groups

| Keys | Group | Bindings |
| --- | --- | --- |
| `<leader><space>` `<leader>/` | Find | fff: files, live grep |
| `<leader>b` | Buffer | `bd` smart close, `bo` close others, `bs` scratch, `by` yank buffer to clipboard |
| `<leader><Tab>` `<leader><S-Tab>` | Files | next/previous file in the tabline |
| `<leader>d` | Database | `ds` run query (n/x), `de` edit bind params, `dw` save query |
| `<leader>D` | Edit | delete without yanking (n/x) |
| `<leader>e` | Explore | netrw (`:Lexplore`) |
| `<leader>f` | Find | `ff` files (fff), `fF` `:find`, `fz` fuzzy grep, `fw` grep word (n/x), `fg` grep to quickfix, `fc` config files, `fr` recent files, `ft` terminal, `fCf`/`fCn`/`fCr` copy full path/name/relative path |
| `<leader>g` | Git + format | `gb` blame line, `gd`/`gD` diff vs index/`HEAD~`, `gt` toggle signs, `gf` format, `gF` format selection (x), `gs`/`gS` symbols, `gL` run codelens |
| `<leader>h` | Hunks | `hp` preview, `hs` stage/unstage (n/x), `hr` reset (n/x) |
| `<leader>l` | LSP | `ld` definition in vsplit, `lt` type definition, `li` implementation, `lr` references, `ls`/`lS` symbols, `lc`/`lC` incoming/outgoing calls, `lL` lint, `lwa`/`lwr`/`lwl` workspace folders |
| `<leader>n` | Notes | Obsidian: `no` open, `nf` find, `nn` new note, `nw` workspace |
| `<leader>o` | Opencode | opencode.nvim's own keys (`<leader>og` toggle) |
| `<leader>p` | Packman | `pm` UI |
| `<leader>q` `<leader>W` `<leader>R` | Session | quit, write, `:restart` |
| `<leader>r` | Config | `rc` edit config, `rn` rename file (tells LSP servers) |
| `<leader>s` | Search/lists | `sr` search and replace (grug-far), `ss` write session, `s"` registers, `s/` search history, `sa` autocmds, `sC` commands, `sj` jumps, `sl` loclist, `sm` marks, `sM` man, `sq` quickfix, `sh`/`sv` split below/right |
| `<leader>t` | Tabs | `tn` new, `td` duplicate, `tO` open file, `tx` close, `to` close others, `tr`/`tL` close right/left, `t]`/`t[` next/prev, `tf`/`tl` first/last, `tm` move last, `t>`/`t<` move |
| `<leader>u` | Toggles | `ut` tooling (LSP/linters/formatters), `ul` LspInfo, `uz`/`uZ` zen/zoom, `us`/`uS` scratch/select scratch, `un` dismiss notifications, `um` inline git diff, `ux`/`uX` diagnostics (Trouble), `uL`/`uQ` loclist/qflist (Trouble), `ue`/`uE` edgy, `ua` aerial, `ug` Neogit, `ud` DB UI, `ur` Rabbit, `uMt`/`uMf`/`uMr`/`uMs` mini.map |
| `<leader>v` | Visits/views | `va`/`vA` label add/remove, `vl`/`vL` labels, `vr`/`vR` recent, `vf`/`vF` frequent, `vc` CodeDiff, `vm` markdown preview (mpls) |
| `<leader>w` | Windows | proxy for `<C-w>`; `ww` other, `wq` close, `w-`/`w\|` split, `w=` equalize; edgy groups: `wa` AI, `wc` Copilot, `wd` data lab, `wo` code nav, `wx` triage, `ws` search, `wt` terminal, `wg` pick, `wz` close all |
| `<leader>x` | Diagnostics | `xq` to quickfix, `xl` to loclist, `xp`/`xP` pick (buffer/all), `xs` symbols, `xS` LSP list (Trouble) |

## LSP (buffer-local)

Hover is on `gK` (`K` selects up). Neovim defaults cover `grn` rename, `gra` code action, `grr` references, `gri`
implementation, `grt` type definition, `gO` symbols, `<C-s>` signature help (Insert),
`]d`/`[d` diagnostics. Added: `gd` definition, `gD` declaration, `ga` code action,
`gld` line diagnostics, `ghr`/`ghc` highlight/clear references. Insert `<C-f>` accepts a
Copilot inline suggestion.

## Without leader

| Keys | Action |
| --- | --- |
| `<C-h/j/k/l>` | Move between windows and Ghostty splits (smart-splits) |
| `<M-h/j/k/l>` | Resize windows (smart-splits) |
| `<M-H/J/K/L>` | Move line (normal) or selection (visual) (mini.move) |
| `<M-S-Up/Down>` | Move line or selection up/down (VS Code style, via mini.move) |
| `<S-Arrows>` | Start/extend a charwise visual selection (VS Code style; works from Insert) |
| `H/J/K/L` | Start/extend a charwise visual selection like `<S-Arrows>` (replaces screen top/bottom, join, hover) |
| `<` / `>` (visual) | Indent and keep the selection |
| `<Tab>` / `<S-Tab>` | Indent/dedent the line |
| `*` / `#` | Search word without jumping |
| `n` / `N` | Next/previous match, centered (mini.map) |
| `U` | Redo |
| `[p` / `]p` | Paste above/below (`:iput`) |
| `z0` | Accept first spelling suggestion |
| `zv` / `zj` / `zk` | Close all folds but current; close fold and open next/previous |
| `(` / `)` | Swap argument left/right (mini.operators) |
| `]h` `[h` `]H` `[H` | Git hunks (gitsigns); `ih` hunk textobject |
| `\|` / `<C-\|>` | Vertical/horizontal split |
| `<C-/>` | Floating terminal (toggle; `<Esc>` goes to the program) |
| `<C-,>` | Claude Code |
| `<C-:>` | Terminal in cwd |
| `<A-a>` | Select all |
| `\o` / `\t` | Toggle conceal / tabline |
| `<C-w><Space>` | Window hydra mode (which-key) |
| `q` | Closes help, quickfix and read-only output windows |
| `jj` (Insert) | Exit Insert mode (mini.keymap combo, no delay on `j`) |

## Provided by plugins / built-ins

- mini.bracketed: `[`/`]` + `b c d f i j l o q t u w x y` (and uppercase for first/last)
- mini.surround: `sa`, `sd`, `sr`, `sf`, `sh`
- mini.ai textobjects (`B` buffer, `F` function)
- mini.operators (`gr`, `gx`, `gm`, `gs`, `g=`)
- mini.comment: `gc`, `gcc`; mini.jump: `f`/`F`/`t`/`T` repeat with `;`
- Markdown: `L` link surround (`after/ftplugin/markdown.lua`)
