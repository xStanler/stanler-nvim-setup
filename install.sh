#!/usr/bin/env bash
# Neovim setup for macOS and Linux.
# Fresh machine:
#   curl -fsSL https://raw.githubusercontent.com/xStanler/stanler-nvim-setup/master/install.sh | bash
# Or, from an existing clone:
#   ./install.sh
# Safe to run again: everything is skipped or updated in place.

set -euo pipefail

REPO="${NVIM_CONFIG_REPO:-https://github.com/xStanler/stanler-nvim-setup.git}"
CONFIG_DIR="${XDG_CONFIG_HOME:-$HOME/.config}/nvim"
SERVERS="clangd pyright jdtls typescript-language-server texlab"
TOOLS=(
	neovim@0.12
	node@lts                                    # pyright, ts_ls
	java@temurin-25                             # jdtls
	ripgrep@latest                              # Telescope grep
	fd@latest                                   # Telescope file finder
	imagemagick@latest                          # image preview (non-PNG)
	github:tectonic-typesetting/tectonic@latest # LaTeX compiler
)

step() { printf '\033[36m==> %s\033[0m\n' "$*"; }

# 1. Things mise can't install: git, archive tools, PDF viewer
step "Installing system packages"
if [[ "$(uname)" == "Darwin" ]]; then
	command -v brew >/dev/null || { echo "Install Homebrew first: https://brew.sh"; exit 1; }
	brew install git mise
	brew install --cask skim # LaTeX viewer with sync
elif command -v apt-get >/dev/null; then
	sudo apt-get update && sudo apt-get install -y git curl unzip tar gzip zathura zathura-pdf-poppler
elif command -v dnf >/dev/null; then
	sudo dnf install -y git curl unzip tar gzip zathura zathura-pdf-mupdf
elif command -v pacman >/dev/null; then
	sudo pacman -S --needed --noconfirm git curl unzip tar gzip zathura zathura-pdf-mupdf
else
	echo "Unknown package manager: install git, curl, unzip, tar, gzip and zathura yourself."
fi

if ! command -v mise >/dev/null; then
	step "Installing mise"
	curl -fsSL https://mise.run | sh
	export PATH="$HOME/.local/bin:$PATH"
fi

# 2. Config
if [[ ! -d "$CONFIG_DIR" ]]; then
	step "Cloning config into $CONFIG_DIR"
	git clone "$REPO" "$CONFIG_DIR"
elif [[ ! -d "$CONFIG_DIR/.git" ]]; then
	echo "$CONFIG_DIR exists but is not a git clone. Move it away and run again."; exit 1
else
	step "Config already present, pulling latest"
	git -C "$CONFIG_DIR" pull --ff-only
fi

# 3. Tools (global, so Neovim finds them from any folder)
step "Installing tools with mise"
mise use -g -y "${TOOLS[@]}"

# 4. Activate mise in the shell so nvim sees node/java/etc.
user_shell="$(basename "${SHELL:-bash}")"
case "$user_shell" in
	zsh) rc="$HOME/.zshrc" ;;
	*) user_shell=bash; rc="$HOME/.bashrc" ;;
esac
if ! grep -q "mise activate" "$rc" 2>/dev/null; then
	step "Adding mise activation to $rc"
	echo "eval \"\$(mise activate $user_shell)\"" >>"$rc"
fi
export PATH="$HOME/.local/share/mise/shims:$PATH" # for the rest of this script

# 5. Plugins (pinned by lazy-lock.json) and language servers
step "Installing Neovim plugins"
nvim --headless "+Lazy! restore" +qa
step "Installing language servers"
nvim --headless "+MasonInstall $SERVERS" +qa

step "Done. Open a new terminal and run: nvim"
echo "Tip: use a Nerd Font in your terminal for icons, and kitty/WezTerm/Ghostty for image preview."
