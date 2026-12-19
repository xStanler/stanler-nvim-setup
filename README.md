# stanler-nvim-setup

**Website: [xstanler.github.io/stanler-nvim-setup](https://xstanler.github.io/stanler-nvim-setup/)** (downloads, plugins, commands)

My Neovim setup. It installs itself, with the same result on **Windows, macOS and Linux**:
one command on a fresh machine, then open `nvim`.

- **Plugins**: [lazy.nvim](https://github.com/folke/lazy.nvim), pinned to exact versions by `lazy-lock.json`.
  The installer lets you [pick which ones you want](#choosing-plugins)
- **Claude Code** in a side panel, connected to the editor ([keys](#claude-code))
- **Language servers**: [Mason](https://github.com/mason-org/mason.nvim) + Neovim's built-in LSP. C/C++, Python, Java, JS/TS, LaTeX
- **Tools** (Neovim, Node, Java, ripgrep…): [mise](https://mise.jdx.dev)

---

## Install

### Windows (PowerShell)

```powershell
irm https://raw.githubusercontent.com/xStanler/stanler-nvim-setup/master/install.ps1 | iex
```

### macOS / Linux

```sh
curl -fsSL https://raw.githubusercontent.com/xStanler/stanler-nvim-setup/master/install.sh | bash
```

On macOS, install [Homebrew](https://brew.sh) first. On Linux the script uses `apt`, `dnf` or `pacman`, and asks for `sudo`.

### Choosing plugins

The installer asks which plugins you want. Everything is checked; uncheck what you don't need:

```
◆  Which plugins do you want?
│  up/down move  space toggle  a all/none  enter confirm
│  ❯ ◼ Autopairs  close brackets and quotes automatically
│    ◼ Claude Code  Claude Code in a side panel, edits shown as diffs (needs the claude CLI)
│    ◻ Comment  gcc / gc{motion} to comment lines
│    ◼ Start screen  dashboard with recent files and projects
│    …
└
```

Your choice is saved in `plugins.conf` in the config folder (git ignores it). Tools are installed only for the plugins
you pick: no Node/Java/language servers without *Language servers*, no tectonic or PDF viewer without *LaTeX*.

**Change plugins later**, add or remove, with `--update`. It pulls the latest config and shows the same checklist
with your current choice (plugins you have and new ones checked, ones you turned off unchecked). Unchecked plugins
are removed:

```sh
stanler-nvim --update
```

If you don't have the `stanler-nvim` command yet (installed before it existed), run the installer once more, or:

```powershell
& ([scriptblock]::Create((irm https://raw.githubusercontent.com/xStanler/stanler-nvim-setup/master/install.ps1))) -Update
```
```sh
curl -fsSL https://raw.githubusercontent.com/xStanler/stanler-nvim-setup/master/install.sh | bash -s -- --update
```

To **remove** a plugin, set it to `off` in `plugins.conf`, restart Neovim and run `:Lazy clean`.
Without asking (automation): `NVIM_PLUGINS=all` or a list such as `NVIM_PLUGINS=lsp,telescope,claude`.

A plugin added to the repo later stays off on your machines until you add it, and Neovim tells you on start
that it's available.

| Plugin (`plugins.conf` name) | What it is | Installs too |
|---|---|---|
| Autopairs (`autopairs`) | closes brackets and quotes | |
| Claude Code (`claude`) | [Claude Code](#claude-code) in a side panel | needs the `claude` CLI ([install](https://docs.claude.com/en/docs/claude-code/setup)) |
| Comment (`comment`) | `gcc` / `gc` to comment | |
| Start screen (`dashboard`) | dashboard with recent files and projects | |
| Git signs (`gitsigns`) | changed lines in the sign column, hunk actions | |
| Harpoon (`harpoon`) | mark files and jump straight to them | |
| Image preview (`image`) | images and PDFs inside Neovim | ImageMagick |
| LaTeX (`latex`) | vimtex, live PDF preview | tectonic, SumatraPDF / Skim / zathura |
| Language servers (`lsp`) | LSP + autocomplete | Node, Java 25, clangd, pyright, jdtls, ts_ls, texlab |
| Smear cursor (`smear-cursor`) | cursor animation | |
| Statusline (`statusline`) | vim-airline | |
| Telescope (`telescope`) | fuzzy find files, grep | ripgrep, fd |
| File tree (`tree`) | nvim-tree | |
| Undo glow (`undo-glow`) | highlights what undo/paste/yank changed | |
| VimBeGood (`vim-be-good`) | Vim motions game | |

Always installed: the onedark and rose-pine colorschemes and icons (`core.lua`).

### What the script does

| Step | Windows | macOS | Linux |
|---|---|---|---|
| Existing setup | asks: delete or back up ([below](#already-have-a-neovim-setup)) | same | same |
| System packages | winget: git, mise | brew: git, mise | git, curl, unzip (+ mise via mise.run) |
| Clone config to | `%LOCALAPPDATA%\nvim` | `~/.config/nvim` | `~/.config/nvim` |
| Choose plugins | checklist, all checked ([above](#choosing-plugins)) | same | same |
| Tools via mise (global) | Neovim 0.12, plus for the chosen plugins: Node LTS + Java 25 (LSP), ripgrep + fd (Telescope), ImageMagick (images), tectonic (LaTeX) | same | same |
| PDF viewer (LaTeX only) | SumatraPDF | Skim | zathura |
| Put mise tools on PATH | adds shims to user PATH | `mise activate` in `.zshrc`/`.bashrc` | same |
| Plugins | `:Lazy restore` (versions from `lazy-lock.json`) | same | same |
| Language servers (LSP only) | clangd, pyright, jdtls, ts_ls, texlab | same | same |

When it finishes, **open a new terminal** (so PATH is reloaded) and run `nvim`.

### Already have a Neovim setup?

Before installing anything, the script checks for a different Neovim setup on the machine. If it finds one,
it lists the folders and asks what to do with them (arrow keys, Enter):

```
●  Found an existing Neovim setup:
│  C:\Users\you\AppData\Local\nvim
│  C:\Users\you\AppData\Local\nvim-data
│
◆  What should happen to it?
│  ● Back it up (renamed to <folder>.bak-2026-12-03)
│  ○ Delete it permanently
│  ○ Quit, change nothing
└
```

| Choice | Result |
|---|---|
| **Back it up** | Each folder is renamed to `<folder>.bak-<date>`. To go back, delete the new folder and rename the backup |
| **Delete** | Old config, plugins, language servers, history and cache are removed for good |
| **Quit** (or Esc) | Nothing is changed |

Folders it checks:

| | Windows | macOS / Linux |
|---|---|---|
| Config | `%LOCALAPPDATA%\nvim` | `~/.config/nvim` |
| Plugins, Mason, history | `%LOCALAPPDATA%\nvim-data` | `~/.local/share/nvim`, `~/.local/state/nvim` |
| Cache | (inside `nvim-data`) | `~/.cache/nvim` |

Notes:
- **Close Neovim first.** The script stops if `nvim` is running, because open files can't be moved or deleted.
- If the config folder is already a clone of **this** repo, it doesn't ask. It just updates with `git pull`,
  so running the script again is safe.
- A second backup on the same day gets the time added (`.bak-2026-12-03-150054`), so backups never overwrite each other.
- To skip the question (e.g. in automation), set the answer beforehand:
  ```powershell
  $env:NVIM_EXISTING = "delete"   # or "backup"
  irm https://raw.githubusercontent.com/xStanler/stanler-nvim-setup/master/install.ps1 | iex
  ```
  ```sh
  curl -fsSL https://raw.githubusercontent.com/xStanler/stanler-nvim-setup/master/install.sh | NVIM_EXISTING=delete bash
  ```

### The `stanler-nvim` command

The installer adds a `stanler-nvim` command (in `~/.local/bin` on every OS) that runs it from anywhere:

| Command | What it does |
|---|---|
| `stanler-nvim` | Pull the latest config, then sync plugins, language servers and tools |
| `stanler-nvim --update` | The same, and show the plugin checklist to add or remove plugins |
| `stanler-nvim --clean` | Delete old backups (`<folder>.bak-<date>`). Lists them with their size; pick which ones |
| `stanler-nvim --uninstall` | Remove the setup. Asks what: config, plugins/language servers/history, the command and Neovim (checked), plugin tools and old backups (unchecked, other programs may use Node or Java), then asks to confirm |
| `stanler-nvim --help` | List the options |

While it runs, the screen shows only a progress bar, the finished steps and the current one with a spinner.
The output of the tools it runs (winget, brew, apt, git, mise, Neovim) goes to a log file: `%TEMP%\stanler-nvim-install.log`
on Windows, `$TMPDIR/stanler-nvim-install.log` (or `/tmp/…`) on macOS/Linux. If a step fails, it shows the last lines of
the log and where to find it.

Updating resets local changes to `lazy-lock.json` first: lazy.nvim rewrites it (for example without the plugins
you turned off), and the repo's copy is what gets installed. To bump plugin versions, use `:Lazy update` and commit.

`--uninstall` keeps git, mise and the PDF viewer. Without a terminal (scripts) it needs `NVIM_UNINSTALL=yes`.

### Recommended extras (not installed by the script)

- A **[Nerd Font](https://www.nerdfonts.com)** set as your terminal font. Without it, icons show as boxes.
- A terminal with the **kitty graphics protocol** for image preview: [WezTerm](https://wezfurlong.org/wezterm/) (all OSes),
  kitty or Ghostty. Windows Terminal can't show images.
- A full TeX distribution (TeX Live / MiKTeX / MacTeX) only if you need `latexmk`. Otherwise tectonic is used.

---

## Everyday use

| Task | How |
|---|---|
| Update plugins | `:Lazy update`, then commit the new `lazy-lock.json` |
| Plugin status / profiling | `:Lazy` |
| Language servers | `:Mason` (`i` install, `X` uninstall, `U` update all) |
| Add a language server | add its name to `ensure_installed` in `lua/stanler/plugins/lsp.lua` |
| Is something broken? | `:checkhealth`, `:checkhealth snacks` (images), `:checkhealth vim.lsp` |
| Which server is attached? | `:checkhealth vim.lsp` |
| Update tools (Node, Java…) | `mise upgrade` in a terminal |
| Sync config to another machine | `git pull` in the config folder, then `:Lazy restore` |
| Add / remove plugins | `stanler-nvim --update`, or edit `plugins.conf` ([details](#choosing-plugins)) |
| Update everything | `stanler-nvim --update` |
| Delete old backups | `stanler-nvim --clean` |
| Uninstall | `stanler-nvim --uninstall` |

### Language servers

| Language | Server | Needs |
|---|---|---|
| C / C++ | clangd | — (for projects: a `compile_commands.json`) |
| Python | pyright | Node.js |
| Java | jdtls | Java 25 (taken from mise, even if an older Java is on PATH) |
| JavaScript / TypeScript | ts_ls | Node.js |
| LaTeX | texlab | — |

### Autocomplete

The completion menu ([blink.cmp](https://github.com/saghen/blink.cmp)) opens while you type and pulls from:
- **LSP**: code completion for every language above
- **Path**: file and folder names
- **Snippets**: [friendly-snippets](https://github.com/rafamadriz/friendly-snippets) for many languages
  (e.g. `for`, `class`, `main` in C++; `begin`, `fig`, `eq` in LaTeX)
- **Buffer**: words from open files

### LaTeX

Open a `.tex` file and press `\ll`. It compiles, and SumatraPDF / Skim / zathura opens the PDF.
- With `latexmk` installed: compiles continuously and rebuilds on every save.
- Without it: **tectonic** rebuilds on every save. It downloads missing packages by itself.

The viewer reloads the PDF after every build, so you see the result live.
Put Neovim and the PDF side by side. The first build of a document can take a minute while tectonic downloads packages.

**Jumping between source and PDF** (needs a build first):

| Direction | How |
|---|---|
| Neovim → PDF | `\lv` scrolls the PDF to the cursor's line and highlights it |
| PDF → Neovim | **SumatraPDF**: double-click · **zathura**: Ctrl+click · **Skim**: Cmd+Shift+click. The cursor jumps to that line of the `.tex` file |

Setup per viewer:
- SumatraPDF and zathura are configured automatically when vimtex opens them.
- Skim is configured by `install.sh`. If it doesn't work, set it by hand: Skim → Settings → Sync → Preset **Custom**,
  Command `~/.local/share/mise/shims/nvim`, Arguments `--headless -c "VimtexInverseSearch %line '%file'"`.

After jumping back, the terminal may stay behind the PDF window. Click it (or Alt+Tab) to continue typing.

### Image preview

Open any image (`.png`, `.jpg`, `.gif`, `.webp`, `.pdf`…) to see it in the buffer. Images in Markdown
render inline. Works in WezTerm / kitty / Ghostty. Run `:checkhealth snacks` if they don't show.

---

## Shortcuts

`<leader>` is **Space**. `<C-x>` means Ctrl+x, `<S-x>` means Shift+x.
Keys for an optional plugin only exist if you installed it.

### General

| Keys | Mode | Action |
|---|---|---|
| `<C-d>` / `<C-u>` | normal | half page down / up, cursor stays centered |
| `n` | normal | next search match, centered, then visual mode |
| `q` | normal | visual **block** mode (replaces macro recording) |
| `:W` | command | same as `:w` (typo guard) |
| `<leader>cppt` | normal | replace buffer with a C++ template |

### Files & search (Telescope)

| Keys | Action |
|---|---|
| `<leader>pf` | find files |
| `<C-p>` | find git-tracked files (all files outside a git repo) |
| `<leader>ps` | grep for a word (asks for it) |

Inside Telescope: `<C-n>`/`<C-p>` move, `<CR>` open, `<C-x>` split, `<C-v>` vertical split, `<Esc>` close.

### Harpoon

[Harpoon](https://github.com/ThePrimeagen/harpoon/tree/harpoon2) keeps a short list of the files you work on, so you can jump to them with one key.

| Keys | Action |
|---|---|
| `<leader>m` | mark the current file (adds it to the list) |
| `<C-e>` | open / close the list. Edit it like text: `dd` removes a file, reorder lines, `<CR>` opens one |
| `<leader>1` … `<leader>4` | jump to file 1 … 4 |
 list is kept per project folder and survives restarts.

### File tree (nvim-tree)

| Keys | Action |
|---|---|
| `<C-n>` | toggle tree |
| `<leader>e` | reveal current file in the tree |
| `<CR>` / `o` | open file / folder |
| `u` | go up one folder |
| `a` / `d` / `r` | add / delete / rename file |
| `H` | show/hide dotfiles (hidden by default) |
| `g?` | help with all tree keys |

### Terminal

| Keys | Action |
|---|---|
| `<leader>t` / `<leader>tr` | terminal on the right |
| `<leader>td` | terminal at the bottom |
| `:term` | terminal on the right |
| `<Esc><Esc>` | leave terminal-insert mode |
| `<C-w>` + `h/j/k/l` | move to another window, straight from the terminal |

`<leader>t` waits about a second, in case you're typing `<leader>tr`/`<leader>td`. `<leader>tr` opens instantly.

### Claude Code

[claudecode.nvim](https://github.com/coder/claudecode.nvim) runs Claude Code in a panel on the right and connects
it to Neovim: Claude sees your selection and open files, and its edits open as diffs you accept or reject.
Needs the `claude` CLI on PATH ([install](https://docs.claude.com/en/docs/claude-code/setup)).

| Keys | Mode | Action |
|---|---|---|
| `<leader>ac` | normal | open / close the Claude panel |
| `<C-q>` | inside the panel | close the panel (no need to leave terminal mode) |
| `<leader>af` | normal | focus Claude |
| `<leader>ar` / `<leader>aC` | normal | resume an old session / continue the last one |
| `<leader>ab` | normal | add the current file to Claude's context |
| `<leader>as` | visual | send the selection to Claude |
| `<leader>aa` / `<leader>ad` | normal | accept / reject Claude's diff |

Panel side and width: `split_side` and `split_width_percentage` in `lua/stanler/plugins/claude.lua`.

### Code (LSP)

| Keys | Mode | Action |
|---|---|---|
| `gd` | normal | go to definition |
| `gy` | normal | go to type definition |
| `gi` | normal | go to implementation |
| `gr` | normal | list references |
| `K` | normal | hover documentation |
| `[g` / `]g` | normal | previous / next diagnostic (error, warning) |
| `<leader>rn` | normal | rename symbol |
| `<leader>ca` | normal | code action (quick fix, import…) |
| `<leader>f` | normal / visual | format file / selection |
| `<C-o>` | normal | jump back (after `gd` etc.) |

### Completion

| Keys | Action |
|---|---|
| `<Tab>` / `<S-Tab>` | next / previous item (also jumps through snippet fields) |
| `<CR>` | accept the selected item (just a newline when nothing is selected) |
| `<C-space>` | open menu / toggle docs |
| `<C-e>` | close menu |

### Comments

| Keys | Mode | Action |
|---|---|---|
| `gcc` | normal | toggle comment on line |
| `gc` + motion | normal | toggle comment, e.g. `gcip` = paragraph |
| `gc` | visual | toggle comment on selection |

### Edit highlights (undo-glow)

These work as usual, and briefly highlight what changed:

| Keys | Action |
|---|---|
| `u` / `<C-r>` | undo / redo |
| `p` / `P` | paste after / before |
| `y` | yank (copy) |
| `N`, `*`, `#`, `/` search | search matches |

The cursor also leaves a short animated trail when it jumps ([smear-cursor](https://github.com/sphamba/smear-cursor.nvim)).

### Git (gitsigns)

Changed lines are marked in the left column: added, changed, deleted.

| Keys | Action |
|---|---|
| `]h` / `[h` | next / previous change |
| `<leader>hp` | preview the change |
| `<leader>hs` | stage the change |
| `<leader>hr` | reset (undo) the change |
| `<leader>hb` | blame current line |
| `<leader>hd` | diff the file against the index |

### LaTeX (vimtex), in `.tex` files

| Keys | Action |
|---|---|
| `\ll` | start / stop compiling |
| `\lv` | show cursor position in the PDF |
| double-click in SumatraPDF | jump to that line in Neovim (zathura: Ctrl+click, Skim: Cmd+Shift+click) |
| `\le` | show errors |
| `\lc` | clean auxiliary files |
| `\lt` | table of contents |

### Start screen (dashboard)

| Key | Action |
|---|---|
| `f` | find files |
| `g` | grep |
| `c` | open config files |
| `u` | update plugins |
| `m` | Mason |

---

## Layout

```
init.lua                       base options, loads lua/stanler
install.ps1 / install.sh       installers
lazy-lock.json                 pinned plugin versions (commit it)
lua/stanler/
  mise.lua                     puts mise tools on Neovim's PATH (works even with a stale terminal PATH)
  remap.lua                    keymaps, tab width, terminal
  lazy.lua                     lazy.nvim bootstrap (clones itself)
  selection.lua                loads the plugins switched on in plugins.conf
  plugins/
    core.lua                   colorschemes, icons (always loaded)
    claude.lua                 Claude Code panel
    lsp.lua                    Mason, language servers, LSP keys, completion
    latex.lua                  vimtex + PDF viewer per OS
    telescope.lua, tree.lua, dashboard.lua, statusline.lua, gitsigns.lua, ...
                               one file per optional plugin
plugins.conf                   your plugin choice (written by the installer, not in git)
```

**Adding a plugin to the setup:** create `lua/stanler/plugins/<name>.lua` that returns a list of lazy.nvim
specs, with this as its first line:

```lua
-- Plugin: <Name> | <short description shown in the installer>
```

Commit it with the updated `lazy-lock.json`. Other machines get it with `stanler-nvim --update`.
A file without that first line isn't optional: it loads everywhere. If the plugin needs an external tool,
add it next to the others in step 5 of `install.ps1` and `install.sh`.

## Settings worth knowing

- Tab inserts **4 spaces**, and indenting uses 4 spaces too (`remap.lua`).
- Colorscheme is **onedark (darker)**. `:colorscheme rose-pine` switches for the session.
- Dotfiles are hidden in the file tree (`H` toggles them).
