# Neovim setup for Windows, macOS and Linux in one command

A free Neovim config that installs itself. It brings the editor, the tools and the plugins, asks which ones you want, and keeps your old setup as a backup if you say so.

[Download](https://xstanler.github.io/stanler-nvim-setup/#download) [View the source](https://github.com/xStanler/stanler-nvim-setup) Try the player: tick the plugins you want and the install command below changes to match.

## Which plugins? LSP, search, file tree and more Download and install

Paste one line into a terminal, or download the installer and run it yourself. Both do the same thing. Plugins ticked in the player apply to a new install; if you already have it, use `stanler-nvim --update`.

### Windows, in PowerShell

```
irm https://raw.githubusercontent.com/xStanler/stanler-nvim-setup/master/install.ps1 | iex
```

[Download install.ps1](https://raw.githubusercontent.com/xStanler/stanler-nvim-setup/master/install.ps1)

Then run it from your Downloads folder:

```
powershell -ExecutionPolicy Bypass -File "$HOME\Downloads\install.ps1"
```

Needs winget, which comes with Windows 11.

### macOS, in Terminal

```
curl -fsSL https://raw.githubusercontent.com/xStanler/stanler-nvim-setup/master/install.sh | bash
```

[Download install.sh](https://raw.githubusercontent.com/xStanler/stanler-nvim-setup/master/install.sh)

Then run it from your Downloads folder:

```
bash ~/Downloads/install.sh
```

Install [Homebrew](https://brew.sh) first.

### Linux, in a terminal

```
curl -fsSL https://raw.githubusercontent.com/xStanler/stanler-nvim-setup/master/install.sh | bash
```

[Download install.sh](https://raw.githubusercontent.com/xStanler/stanler-nvim-setup/master/install.sh)

Then run it from your Downloads folder:

```
bash ~/Downloads/install.sh
```

Works with apt, dnf and pacman, and asks for your sudo password.

Want every file? [Download the whole repository as a ZIP](https://github.com/xStanler/stanler-nvim-setup/archive/refs/heads/master.zip). It is a good idea to [read a script](https://github.com/xStanler/stanler-nvim-setup/blob/master/install.sh) before you run it.

## Plugins you can choose

Colorschemes (onedark and rose-pine) and icons are always installed. Everything else is up to you, and tools are only downloaded for the plugins you keep.

| Plugin | What it does | Also installs |
| --- | --- | --- |
| Autopairs | Closes brackets and quotes for you |  |
| Claude Code | Claude Code in a side panel, with edits shown as diffs | Needs the claude CLI |
| Comment | `gcc` and `gc` to comment lines |  |
| Start screen | Recent files and projects when you open Neovim |  |
| Git signs | Changed lines in the margin, stage or reset a change |  |
| Harpoon | Mark files and jump straight back to them |  |
| Image preview | Images and PDFs inside Neovim (WezTerm, kitty, Ghostty) | ImageMagick |
| LaTeX | vimtex with live PDF preview and jumping both ways | tectonic and a PDF viewer |
| Language servers | LSP and autocomplete for C, C++, Python, Java, JavaScript, TypeScript and LaTeX | Node, Java 25, five servers |
| Smear cursor | A trail when the cursor jumps |  |
| Statusline | vim-airline status bar |  |
| Telescope | Fuzzy find files and search their contents | ripgrep, fd |
| File tree | nvim-tree file explorer |  |
| Undo glow | Highlights what undo, paste and yank changed |  |
| VimBeGood | A game for practising Vim motions |  |

## One command afterwards

The installer adds `stanler-nvim` to your terminal, so you never have to find the script again.

`stanler-nvim`

Gets the latest config and syncs plugins, language servers and tools.

`stanler-nvim --update`

The same, and shows the plugin checklist so you can add or remove plugins.

`stanler-nvim --clean`

Lists old backups with their size and deletes the ones you pick.

`stanler-nvim --uninstall`

Asks what to remove, then asks you to confirm. git and mise stay.

### First keys to learn

`Space` is the leader key.

| `Space` `p` `f` | Find a file |
| --- | --- |
| `Space` `p` `s` | Search inside files |
| `Ctrl` `n` | Open or close the file tree |
| `g` `d` | Go to definition |
| `Space` `a` `c` | Open or close Claude Code |

[All shortcuts are in the README](https://github.com/xStanler/stanler-nvim-setup#shortcuts).

## Questions

### Will it delete my current Neovim config?

Not without asking. If it finds a different setup, you choose: back it up (renamed with today's date), delete it, or quit and change nothing.

### Does Neovim work on Windows with this?

Yes. On Windows 11 the PowerShell installer uses winget and mise to install git, Neovim 0.12 and the tools your plugins need. You don't need WSL.

### What does it install on my computer?

git, mise and Neovim 0.12, then only what your plugins need: Node and Java for language servers, ripgrep and fd for Telescope, ImageMagick for image preview, tectonic and a PDF viewer for LaTeX.

### How do I update or remove it?

Run `stanler-nvim --update` to update and change plugins, or `stanler-nvim --uninstall` to remove it.

### Why do the icons show as boxes?

Set a [Nerd Font](https://www.nerdfonts.com) as your terminal font.

### Is it free?

Yes. It is open source under the MIT license.
