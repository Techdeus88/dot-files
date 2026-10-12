# Keymaps cheat-sheet

Leader is `<Space>`. Sources of truth:

- Custom global keymaps and leader group clues: `plugin/20_keymaps.lua`
- Terminal / tabs / `<Leader>bd`: `plugin/core/ui.lua`
- LSP (buffer-local, set on attach), `<Leader>x`, formatting and linting: `plugin/50_lsp.lua`
- Plugin-specific maps (`mini.*`, zen-mode): `plugin/40_plugins.lua`
- Markdown-only surround `L`: `after/ftplugin/markdown.lua`

Each key has one owner. If a plugin or Neovim already provides a mapping, it is
not redefined here (see "Provided by plugins / built-ins").

## Leader groups

| Key | Group | Bindings |
| --- | --- | --- |
| `<Leader>b` | Buffer | `bb` list (pick), `bd` smart close (`mini.bufremove`), `bo` close others, `bs` scratch |
| `<Leader>e` | Explore | `ee` netrw (`:Lexplore`), `ef` file tree, `ec` file tree at current file |
| `<Leader>f` | Find | `ff` find file (`:find`), `fg` grep to quickfix (`:grep`), `fF` files (pick), `fG` live grep (pick), `fw` grep word, `fh` help, `fk` keymaps, `fo` old files, `fr` resume picker, `f/` search history, `f:` command history |
| `<Leader>g` | Git | `ga` added diff, `gA` added diff buffer, `gc` commit, `gC` amend, `gd` diff, `gD` diff buffer, `gl` log, `gL` log buffer, `go` toggle overlay, `gs` show at cursor (normal + visual) |
| `<Leader>l` | Language (LSP) | `la` code action preview (normal + visual), `lf` format, `ll` lint, `lr` rename, `lR` references, `li` implementation, `lt` type definition, `ls` document symbols, `lS` workspace symbols, `lv` definition in vsplit |
| `<Leader>m` | Map | `mt` toggle, `mf` focus, `mr` refresh, `ms` switch side |
| `<Leader>o` | Other | `or` resize window, `ot` trim trailspace, `oz` zoom |
| `<Leader>p` | Path | `pf` copy full path, `pr` copy relative path |
| `<Leader>r` | Config/Rename | `rc` edit config, `rn` rename current file |
| `<Leader>s` | Session | `sd` delete, `sn` new, `sr` read, `sR` restart (use to reload config), `sw` write |
| `<Leader>t` | Tab | `tn` new, `tx` close, `tm` move to last, `t>` right, `t<` left, `tO` open file, `td` duplicate, `tr` close right, `tL` close left |
| `<Leader>v` | Visits | `va` add label, `vA` remove label, `vl` select label (all), `vL` select label (cwd), `vr`/`vR` recent (all/cwd), `vf`/`vF` frequent (all/cwd) |
| `<Leader>x` | Diagnostics | `xx` to quickfix, `xl` to location list, `xd` line float, `xp` pick (buffer), `xP` pick (all) |
| `<Leader>z` | Zen | `zz` toggle zen mode |

## Standalone leader maps

| Key | Action |
| --- | --- |
| `<Leader>d` | Delete without yanking (normal + visual) |

## Windows, buffers, splits

| Key | Action |
| --- | --- |
| `<C-h/j/k/l>` | Move between windows (`mini.basics`) |
| `<C-Up/Down/Left/Right>` | Resize window (`mini.basics`) |
| `|` | Vertical split (`<C-w>v`/`<C-w>s` still work) |
| `[b` / `]b` | Previous / next buffer (`mini.bracketed`) |
| `<C-/>` | Toggle floating terminal (normal + terminal) |
| `<Esc>` (floating terminal only) | Close floating terminal |
| `q` (quickfix, help, `:Git`, other special windows) | Close window (buffer-local; macros still use `q` elsewhere) |

## Editing

| Key | Action |
| --- | --- |
| `J` | Join lines, keep cursor |
| `[p` / `]p` | Paste above / below (`:iput`) |
| `P` (visual) | Paste without yanking (built-in) |
| `Y` | Yank to end of line (built-in) |
| `<M-h/j/k/l>` | Move line / selection (`mini.move`) |
| `J` / `K` (visual) | Move selection down / up |
| `<` / `>` (visual) | Indent and reselect |
| `(` / `)` | Swap argument left / right (`mini.operators` + `mini.ai`) |
| `n` / `N` / `*` / `#` | Search, centered, refreshes `mini.map` |
| `<C-d>` / `<C-u>` | Half page, centered |
| `<C-s>` | Save (normal, insert, visual; `mini.basics`) |
| `jj` (insert) | Exit Insert mode (`mini.keymap` combo) |
| `<Esc>` (insert) | Disabled (`<nop>`) on purpose, use `jj` |

## Completion (insert mode)

| Key | Action |
| --- | --- |
| `<Tab>` / `<S-Tab>` | Snippet jump (blink), else next / prev item |
| `<CR>` | Accept selected item, else `mini.pairs` newline |
| `<C-space>` / `<C-e>` / `<C-y>` | Show / hide / accept (blink defaults) |
| `<C-j>` | Expand snippet (`mini.snippets`) |

Command-line completion is provided by `mini.cmdline` (blink's cmdline is off).

## LSP (buffer-local)

| Key | Action |
| --- | --- |
| `gd` / `gD` | Definition / declaration |
| `K` | Hover (Neovim default) |
| `<Leader>l*` | See Language group above |

`gr`, `gri`, `grn`, ... are **not** LSP maps here: `gr` is the `mini.operators`
replace operator, which removes Neovim's built-in `gr*` LSP defaults.

## Diagnostics

| Key | Action |
| --- | --- |
| `[d` / `]d` | Previous / next diagnostic (`mini.bracketed`) |
| `[D` / `]D` | First / last diagnostic in buffer |
| `<C-w>d` | Diagnostic float under cursor (built-in) |
| `\d` | Toggle diagnostics (`mini.basics`) |
| `<Leader>x*` | See Diagnostics group above |

## Provided by plugins / built-ins (see `:h` for the full set)

- `mini.basics`: `go`/`gO` empty line, `gy`/`gp` system clipboard, `gV`, `g/` (visual), `\` option toggles (`\h` search highlight, `\n`, `\r`, `\w`, `\s`, ...)
- `mini.surround`: `sa`, `sd`, `sr`, `sf`, `sF`, `sh` (+ `l`/`n` variants)
- `mini.ai`: `a` / `i` textobjects, plus `aF`/`iF` function, `aB`/`iB` buffer
- `mini.bracketed`: `[` / `]` + `b c d f h i j l o q t u w x y` (uppercase for first/last)
- `mini.diff`: `gh` apply hunk, `gH` reset hunk, `[h`/`]h` hunks, `gh` textobject
- `mini.operators`: `g=` evaluate, `gm` multiply, `gr` replace, `gs` sort, `gx` exchange
- `mini.comment`: `gc`, `gcc`
- `mini.align`: `ga`, `gA`
- `mini.splitjoin`: `gS`
- `mini.jump`: `f`/`F`/`t`/`T` across lines, `;` repeat
- `mini.jump2d`: `<CR>` start 2d jump
- `mini.files`: bookmarks `'c` config, `'p` plugins, `'w` cwd
