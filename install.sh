#!/usr/bin/env bash
# Neovim setup for macOS and Linux.
# Fresh machine:
#   curl -fsSL https://raw.githubusercontent.com/xStanler/stanler-nvim-setup/master/install.sh | bash
# Or, from an existing clone:
#   ./install.sh
# Safe to run again: everything is skipped or updated in place.
# If a different Neovim setup is found, it asks whether to delete it or back it up.
# Skip the question with NVIM_EXISTING=delete or NVIM_EXISTING=backup.

set -euo pipefail

REPO="${NVIM_CONFIG_REPO:-https://github.com/xStanler/stanler-nvim-setup.git}"
REPO_NAME="$(basename "$REPO" .git)"
CONFIG_DIR="${XDG_CONFIG_HOME:-$HOME/.config}/nvim"
DATA_DIRS=( # plugins, Mason, history, swap files, cache
	"${XDG_DATA_HOME:-$HOME/.local/share}/nvim"
	"${XDG_STATE_HOME:-$HOME/.local/state}/nvim"
	"${XDG_CACHE_HOME:-$HOME/.cache}/nvim"
)
STAMP="$(date +%Y-%m-%d)"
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

is_own_clone() { [[ -f "$CONFIG_DIR/.git/config" ]] && grep -q "$REPO_NAME" "$CONFIG_DIR/.git/config"; }

backup_path() {
	local target="$1.bak-$STAMP"
	[[ -e "$target" ]] && target="$1.bak-$(date +%Y-%m-%d-%H%M%S)"
	echo "$target"
}

# 1. Existing Neovim setup (anything in the config folder that isn't this repo)
if [[ -d "$CONFIG_DIR" ]] && ! is_own_clone; then
	if pgrep -x nvim >/dev/null 2>&1; then
		echo "Neovim is running. Close every nvim window and run the script again."; exit 1
	fi
	old=()
	for dir in "$CONFIG_DIR" "${DATA_DIRS[@]}"; do
		[[ -e "$dir" ]] && old+=("$dir")
	done
	printf '\n\033[33mFound an existing Neovim setup:\033[0m\n'
	printf '  %s\n' "${old[@]}"

	choice="${NVIM_EXISTING:-}"
	while [[ "$choice" != delete && "$choice" != backup ]]; do
		printf '\n  [D] Delete it permanently\n'
		printf '  [B] Back it up (renamed to <folder>.bak-%s)\n' "$STAMP"
		printf '  [Q] Quit, change nothing\n'
		printf 'Choose d / b / q: '
		# read from the terminal: with "curl | bash" stdin is the script itself
		if ! read -r answer </dev/tty; then
			echo; echo "No terminal to ask. Set NVIM_EXISTING=delete or NVIM_EXISTING=backup."; exit 1
		fi
		case "$answer" in
			d | D) choice=delete ;;
			b | B) choice=backup ;;
			q | Q) echo "Nothing changed."; exit 0 ;;
		esac
	done

	for dir in "${old[@]}"; do
		if [[ "$choice" == delete ]]; then
			step "Deleting $dir"
			rm -rf "$dir"
		else
			target="$(backup_path "$dir")"
			step "Backing up $dir -> $target"
			mv "$dir" "$target"
		fi
	done
fi

# 2. Things mise can't install: git, archive tools, PDF viewer
step "Installing system packages"
if [[ "$(uname)" == "Darwin" ]]; then
	command -v brew >/dev/null || { echo "Install Homebrew first: https://brew.sh"; exit 1; }
	brew install git mise
	brew install --cask skim # LaTeX viewer with sync
	# Skim: Cmd+Shift+click in the PDF jumps to that line in Neovim. Uses mise's
	# shim path because Skim started from Finder doesn't see the shell's PATH.
	defaults write -app Skim SKTeXEditorPreset -string "Custom"
	defaults write -app Skim SKTeXEditorCommand -string "$HOME/.local/share/mise/shims/nvim"
	defaults write -app Skim SKTeXEditorArguments -string "--headless -c \"VimtexInverseSearch %line '%file'\""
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

# 3. Config
if [[ ! -d "$CONFIG_DIR" ]]; then
	step "Cloning config into $CONFIG_DIR"
	git clone "$REPO" "$CONFIG_DIR"
else
	step "Config already installed, pulling latest"
	git -C "$CONFIG_DIR" pull --ff-only
fi

# 4. Tools (global, so Neovim finds them from any folder)
step "Installing tools with mise"
mise use -g -y "${TOOLS[@]}"

# 5. Activate mise in the shell so nvim sees node/java/etc.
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

# 6. Plugins (pinned by lazy-lock.json) and language servers
step "Installing Neovim plugins"
nvim --headless "+Lazy! restore" +qa
step "Installing language servers"
nvim --headless "+MasonInstall $SERVERS" +qa

step "Done. Open a new terminal and run: nvim"
echo "Tip: use a Nerd Font in your terminal for icons, and kitty/WezTerm/Ghostty for image preview."
