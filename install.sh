#!/usr/bin/env bash
# Neovim setup for macOS and Linux.
# Fresh machine:
#   curl -fsSL https://raw.githubusercontent.com/xStanler/stanler-nvim-setup/master/install.sh | bash
# Or, from an existing clone:
#   ./install.sh
#
# It asks which plugins you want (all checked by default) and remembers the answer in
# plugins.conf. To add plugins you left out, or new ones from a later version:
#   ./install.sh --update
#   curl -fsSL https://raw.githubusercontent.com/xStanler/stanler-nvim-setup/master/install.sh | bash -s -- --update
#
# Safe to run again: everything is skipped or updated in place.
# If a different Neovim setup is found, it asks whether to delete it or back it up.
# No questions (scripts, CI):
#   NVIM_EXISTING=delete or NVIM_EXISTING=backup
#   NVIM_PLUGINS=all, or names to turn on: NVIM_PLUGINS=lsp,telescope,claude
#   NVIM_UPDATE=1   (same as --update)
#
# After the first install, the `stanler-nvim` command runs this script from anywhere:
#   stanler-nvim --update    pull the latest config, add new plugins, sync plugins and tools
#   stanler-nvim --clean     delete old backups (<folder>.bak-<date>) left by the installer
#   stanler-nvim --uninstall remove the setup (asks what: config, plugins, Neovim, tools...)
#   stanler-nvim --help

set -euo pipefail

UPDATE="${NVIM_UPDATE:-}"
CLEAN=""
UNINSTALL=""
for arg in "$@"; do
	case "$arg" in
		-u | -update | --update) UPDATE=1 ;;
		-c | -clean | --clean) CLEAN=1 ;;
		-uninstall | --uninstall) UNINSTALL=1 ;;
		-h | -help | --help)
			cat <<'HELP'
stanler-nvim: install and update the stanler Neovim setup

  stanler-nvim             install, or pull the latest config and sync plugins and tools
  stanler-nvim --update    the same, and offer plugins you don't have yet
  stanler-nvim --clean     delete old backups left by the installer (<folder>.bak-<date>)
  stanler-nvim --uninstall remove the setup; asks what (config, plugins, Neovim, tools, backups)
  stanler-nvim --help      this text

Plugin versions:  :Lazy update in Neovim, then commit lazy-lock.json
HELP
			exit 0 ;;
		*) echo "Unknown option: $arg (try --help)"; exit 1 ;;
	esac
done

REPO="${NVIM_CONFIG_REPO:-https://github.com/xStanler/stanler-nvim-setup.git}"
REPO_NAME="$(basename "$REPO" .git)"
CONFIG_DIR="${XDG_CONFIG_HOME:-$HOME/.config}/nvim"
CONF_FILE="$CONFIG_DIR/plugins.conf"
DATA_DIRS=( # plugins, Mason, history, swap files, cache
	"${XDG_DATA_HOME:-$HOME/.local/share}/nvim"
	"${XDG_STATE_HOME:-$HOME/.local/state}/nvim"
	"${XDG_CACHE_HOME:-$HOME/.cache}/nvim"
)
STAMP="$(date +%Y-%m-%d)"

# ---------------------------------------------------------------- prompts
# Arrow-key menus in the style of `npx skills` / @clack/prompts.
# Keys are read from /dev/tty, so they work with "curl | bash" too.
# Works with macOS's bash 3.2 (no associative arrays).
R=$'\033[0m' DIM=$'\033[90m' CYAN=$'\033[36m' GREEN=$'\033[32m' YELLOW=$'\033[33m' BOLD=$'\033[1m' INV=$'\033[30;46m'
CLR=$'\033[2K'

TTY="${NVIM_TTY:-/dev/tty}" # where keys come from (NVIM_TTY is only for testing)
# Opens the terminal once as fd 3 for reading keys; fails when there is none
has_tty() {
	[[ -n "${TTY_OPEN:-}" ]] && return 0
	{ : <"$TTY"; } 2>/dev/null || return 1
	exec 3<"$TTY"; TTY_OPEN=1
}
cols() { local c; c="$(tput cols 2>/dev/null || echo 80)"; echo "${c:-80}"; }
cursor_on() { printf '\033[?25h'; }
trap cursor_on EXIT

intro() { printf '\n%s┌%s  %s %s %s\n' "$DIM" "$R" "$INV" "$1" "$R"; }
gap() { printf '%s│%s\n' "$DIM" "$R"; }
step() { gap; printf '%s●%s  %s\n' "$CYAN" "$R" "$*"; }
note() { printf '%s│  %s%s\n' "$DIM" "$*" "$R"; }
outro() { gap; printf '%s└%s  %s%s%s\n\n' "$DIM" "$R" "$GREEN" "$*" "$R"; }

# Replace a finished prompt ($1 rows) with a two-line summary
close_prompt() {
	printf '\033[%dA\033[J' "$1"
	printf '%s◇%s  %s\n%s│  %s%s\n' "$GREEN" "$R" "$2" "$DIM" "$3" "$R"
}

# read_key: sets KEY to up / down / space / enter / esc / <the character>
read_key() {
	local k rest
	IFS= read -rsn1 -u 3 k || { KEY=esc; return; }
	case "$k" in
		$'\033')
			if IFS= read -rsn2 -t 1 -u 3 rest; then
				case "$rest" in "[A" | "OA") KEY=up ;; "[B" | "OB") KEY=down ;; *) KEY=other ;; esac
			else KEY=esc; fi ;;
		" ") KEY=space ;;
		"") KEY=enter ;;
		$'\t') KEY=down ;;
		*) KEY="$k" ;;
	esac
}

# select_one "title" option...: sets CHOICE to the chosen index, or -1 for Esc / q
select_one() {
	local title="$1"; shift
	local opts=("$@") n=$# cur=0 rows=$(($# + 2)) i
	gap
	printf '\033[?25l'
	while :; do
		printf '%s%s◆%s  %s%s%s\n' "$CLR" "$CYAN" "$R" "$BOLD" "$title" "$R"
		for ((i = 0; i < n; i++)); do
			if ((i == cur)); then printf '%s%s│%s  %s●%s %s\n' "$CLR" "$CYAN" "$R" "$GREEN" "$R" "${opts[i]}"
			else printf '%s%s│%s  %s○ %s%s\n' "$CLR" "$CYAN" "$R" "$DIM" "${opts[i]}" "$R"; fi
		done
		printf '%s%s└%s\n' "$CLR" "$CYAN" "$R"
		read_key
		case "$KEY" in
			up | k) cur=$(((cur - 1 + n) % n)) ;;
			down | j) cur=$(((cur + 1) % n)) ;;
			enter) CHOICE=$cur; break ;;
			esc | q | Q) CHOICE=-1; break ;;
		esac
		printf '\033[%dA' "$rows"
	done
	cursor_on
	close_prompt "$rows" "$title" "$( ((CHOICE >= 0)) && echo "${opts[CHOICE]}" || echo cancelled)"
}

# select_many "title": checklist over the groups listed in ASK (indexes into the
# group arrays below); updates CHECKED. Returns 1 for Esc / q.
select_many() {
	local title="$1" n=${#ASK[@]} cur=0 rows=$((${#ASK[@]} + 3)) i g all width hint picked=""
	width=$(cols)
	gap
	printf '\033[?25l'
	while :; do
		printf '%s%s◆%s  %s%s%s\n' "$CLR" "$CYAN" "$R" "$BOLD" "$title" "$R"
		printf '%s%s│%s  %sup/down move  space toggle  a all/none  enter confirm%s\n' "$CLR" "$CYAN" "$R" "$DIM" "$R"
		for ((i = 0; i < n; i++)); do
			g=${ASK[i]}
			hint="${HINTS[g]}"; hint="${hint:0:$((width - ${#LABELS[g]} - 10 > 0 ? width - ${#LABELS[g]} - 10 : 0))}"
			printf '%s%s│%s  ' "$CLR" "$CYAN" "$R"
			((i == cur)) && printf '%s❯%s ' "$CYAN" "$R" || printf '  '
			[[ ${CHECKED[g]} == 1 ]] && printf '%s◼%s ' "$GREEN" "$R" || printf '%s◻%s ' "$DIM" "$R"
			((i == cur)) && printf '%s%s%s' "$BOLD" "${LABELS[g]}" "$R" || printf '%s' "${LABELS[g]}"
			printf '  %s%s%s\n' "$DIM" "$hint" "$R"
		done
		printf '%s%s└%s\n' "$CLR" "$CYAN" "$R"
		read_key
		g=${ASK[cur]}
		case "$KEY" in
			up | k) cur=$(((cur - 1 + n) % n)) ;;
			down | j) cur=$(((cur + 1) % n)) ;;
			space) CHECKED[g]=$((1 - CHECKED[g])) ;;
			a | A)
				all=0
				for i in "${ASK[@]}"; do [[ ${CHECKED[i]} == 1 ]] || all=1; done
				for i in "${ASK[@]}"; do CHECKED[i]=$all; done ;;
			enter) break ;;
			esc | q | Q) cursor_on; close_prompt "$rows" "$title" cancelled; return 1 ;;
		esac
		printf '\033[%dA' "$rows"
	done
	cursor_on
	for i in "${ASK[@]}"; do [[ ${CHECKED[i]} == 1 ]] && picked+="${picked:+, }${LABELS[i]}"; done
	close_prompt "$rows" "$title" "${picked:-none}"
}

# ---------------------------------------------------------------- helpers
is_own_clone() { [[ -f "$CONFIG_DIR/.git/config" ]] && grep -q "$REPO_NAME" "$CONFIG_DIR/.git/config"; }

backup_path() {
	local target="$1.bak-$STAMP"
	[[ -e "$target" ]] && target="$1.bak-$(date +%Y-%m-%d-%H%M%S)"
	echo "$target"
}

# Backups made by step 1: <config or data folder>.bak-<date>
find_backups() {
	local dir b
	BACKUPS=()
	for dir in "$CONFIG_DIR" "${DATA_DIRS[@]}"; do
		for b in "$dir".bak-*; do [[ -d "$b" ]] && BACKUPS+=("$b"); done
	done
	return 0
}

# The `stanler-nvim` command: a link in ~/.local/bin to this script in the config folder
install_launcher() {
	local bin="$HOME/.local/bin" target="$CONFIG_DIR/install.sh"
	if [[ "$(readlink "$bin/stanler-nvim" 2>/dev/null)" != "$target" ]]; then
		step "Adding the stanler-nvim command ($bin/stanler-nvim)"
		mkdir -p "$bin"
		chmod +x "$target"
		ln -sf "$target" "$bin/stanler-nvim"
	fi
	case ":$PATH:" in
		*":$bin:"*) ;;
		*) if ! grep -qs '\.local/bin' "$rc"; then
			step "Adding ~/.local/bin to PATH in $rc"
			echo 'export PATH="$HOME/.local/bin:$PATH"' >>"$rc"
		fi ;;
	esac
}

# Optional plugin groups: files in lua/stanler/plugins/ starting with "-- Plugin: Label | hint"
NAMES=() LABELS=() HINTS=() STATES=() CHECKED=()
load_groups() {
	local f line rest
	for f in "$CONFIG_DIR"/lua/stanler/plugins/*.lua; do
		IFS= read -r line <"$f" || true
		[[ "$line" =~ ^--[[:space:]]*Plugin:[[:space:]]*(.*)$ ]] || continue
		rest="${BASH_REMATCH[1]}"
		NAMES+=("$(basename "$f" .lua)")
		LABELS+=("${rest%% | *}")
		if [[ "$rest" == *" | "* ]]; then HINTS+=("${rest#* | }"); else HINTS+=(""); fi
		STATES+=(new)
		CHECKED+=(1)
	done
}
conf_state() { # state of group $1 in plugins.conf, empty if not listed
	[[ -f "$CONF_FILE" ]] || return 0
	sed -n "s/^[[:space:]]*$1[[:space:]]*=[[:space:]]*\([A-Za-z]*\).*/\1/p" "$CONF_FILE" | tail -n1 | tr 'A-Z' 'a-z'
}
write_conf() {
	local i
	{
		echo "# Plugins to load. Written by install.ps1 / install.sh; edit freely."
		echo "# After changing it restart Neovim: :Lazy install adds plugins turned on, :Lazy clean removes ones turned off."
		echo "# Groups missing from this file (new in a later version) stay off until you run the installer with --update."
		for i in "${!NAMES[@]}"; do echo "${NAMES[i]} = ${STATES[i]}"; done
	} >"$CONF_FILE"
}
is_on() {
	local i
	for i in "${!NAMES[@]}"; do [[ "${NAMES[i]}" == "$1" && "${STATES[i]}" == on ]] && return 0; done
	return 1
}

# ================================================================ run
if [[ -n "$UNINSTALL" ]]; then
	intro "stanler nvim setup: uninstall"
	if pgrep -x nvim >/dev/null 2>&1; then
		outro "Neovim is running. Close every nvim window and run the script again."; exit 1
	fi
	launcher="$HOME/.local/bin/stanler-nvim"
	find_backups
	# Reuse the plugin checklist: it shows LABELS/HINTS for the indexes in ASK
	KEYS=(config data command neovim tools)
	LABELS=("Config" "Plugins, language servers, history" "stanler-nvim command" "Neovim" "Plugin tools")
	HINTS=("$CONFIG_DIR" "${DATA_DIRS[*]}" "$launcher" "installed with mise" "node, java, ripgrep, fd, imagemagick, tectonic (other programs may use them)")
	CHECKED=(1 1 1 1 0)
	if ((${#BACKUPS[@]} > 0)); then
		KEYS+=(backups); LABELS+=("Old backups"); HINTS+=("${BACKUPS[*]}"); CHECKED+=(0)
	fi
	NAMES=() ASK=()
	for i in "${!KEYS[@]}"; do ASK+=("$i"); done
	if has_tty; then
		select_many "What do you want to remove?" || { outro "Nothing changed."; exit 0; }
		any=""; for i in "${!KEYS[@]}"; do [[ ${CHECKED[i]} == 1 ]] && any=1; done
		[[ -n "$any" ]] || { outro "Nothing changed."; exit 0; }
		select_one "Remove it for good?" "No, keep everything" "Yes, remove it"
		[[ "$CHOICE" == 1 ]] || { outro "Nothing changed."; exit 0; }
	elif [[ "${NVIM_UNINSTALL:-}" != yes ]]; then
		outro "No terminal to ask. Set NVIM_UNINSTALL=yes to remove config, plugins, the command and Neovim."; exit 1
	fi
	picked() { local i; for i in "${!KEYS[@]}"; do [[ "${KEYS[i]}" == "$1" && ${CHECKED[i]} == 1 ]] && return 0; done; return 1; }
	remove_dir() { if [[ -e "$1" ]]; then step "Deleting $1"; rm -rf "$1"; fi; }

	cd "$HOME" # don't stay inside a folder we delete
	if picked config; then remove_dir "$CONFIG_DIR"; fi
	if picked data; then for d in "${DATA_DIRS[@]}"; do remove_dir "$d"; done; fi
	if picked backups; then for b in "${BACKUPS[@]}"; do remove_dir "$b"; done; fi
	if picked command && [[ -L "$launcher" || -e "$launcher" ]]; then step "Deleting $launcher"; rm -f "$launcher"; fi
	if command -v mise >/dev/null; then
		if picked neovim; then step "Removing Neovim (mise)"; mise unuse -g neovim >/dev/null 2>&1 || true; fi
		if picked tools; then
			step "Removing plugin tools (mise)"
			for t in node java ripgrep fd imagemagick github:tectonic-typesetting/tectonic; do mise unuse -g "$t" >/dev/null 2>&1 || true; done
		fi
	elif picked neovim || picked tools; then
		note "mise not found: Neovim and tools were not removed."
	fi
	note "Kept: git, mise, the PDF viewer, and the mise/PATH lines in your shell rc."
	outro "Uninstalled."
	exit 0
fi

if [[ -n "$CLEAN" ]]; then
	intro "stanler nvim setup: clean"
	find_backups
	((${#BACKUPS[@]} > 0)) || { outro "No backups to delete."; exit 0; }
	# Reuse the plugin checklist: it shows LABELS/HINTS for the indexes in ASK
	NAMES=() LABELS=() HINTS=() CHECKED=() ASK=()
	for i in "${!BACKUPS[@]}"; do
		LABELS+=("${BACKUPS[i]}"); HINTS+=("$(du -sh "${BACKUPS[i]}" 2>/dev/null | cut -f1)"); CHECKED+=(1); ASK+=("$i")
	done
	if has_tty; then
		select_many "Which backups do you want to delete?" || { outro "Nothing changed."; exit 0; }
	else
		note "No terminal to ask: deleting every backup."
	fi
	n=0
	for i in "${!BACKUPS[@]}"; do
		[[ ${CHECKED[i]} == 1 ]] || continue
		step "Deleting ${BACKUPS[i]}"
		rm -rf "${BACKUPS[i]}"
		n=$((n + 1))
	done
	if ((n == 0)); then outro "Nothing changed."; else outro "Deleted $n backup(s)."; fi
	exit 0
fi

intro "stanler nvim setup${UPDATE:+: update}"

# 1. Existing Neovim setup (anything in the config folder that isn't this repo)
if [[ -d "$CONFIG_DIR" ]] && ! is_own_clone; then
	if pgrep -x nvim >/dev/null 2>&1; then
		outro "Neovim is running. Close every nvim window and run the script again."; exit 1
	fi
	old=()
	for dir in "$CONFIG_DIR" "${DATA_DIRS[@]}"; do
		[[ -e "$dir" ]] && old+=("$dir")
	done
	gap; printf '%s●  Found an existing Neovim setup:%s\n' "$YELLOW" "$R"
	for dir in "${old[@]}"; do note "$dir"; done

	choice="${NVIM_EXISTING:-}"
	if [[ "$choice" != delete && "$choice" != backup ]]; then
		has_tty || { outro "No terminal to ask. Set NVIM_EXISTING=delete or NVIM_EXISTING=backup."; exit 1; }
		select_one "What should happen to it?" "Back it up (renamed to <folder>.bak-$STAMP)" "Delete it permanently" "Quit, change nothing"
		case "$CHOICE" in
			0) choice=backup ;;
			1) choice=delete ;;
			*) outro "Nothing changed."; exit 0 ;;
		esac
	fi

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

# 2. Things mise can't install: git and archive tools
step "Installing system packages"
if [[ "$(uname)" == "Darwin" ]]; then
	command -v brew >/dev/null || { outro "Install Homebrew first: https://brew.sh"; exit 1; }
	brew install git mise
elif command -v apt-get >/dev/null; then
	sudo apt-get update && sudo apt-get install -y git curl unzip tar gzip
elif command -v dnf >/dev/null; then
	sudo dnf install -y git curl unzip tar gzip
elif command -v pacman >/dev/null; then
	sudo pacman -S --needed --noconfirm git curl unzip tar gzip
else
	note "Unknown package manager: install git, curl, unzip, tar and gzip yourself."
fi

if ! command -v mise >/dev/null; then
	step "Installing mise"
	curl -fsSL https://mise.run | sh
	export PATH="$HOME/.local/bin:$PATH"
fi

# 3. Config
fresh=""
if [[ ! -d "$CONFIG_DIR" ]]; then
	fresh=1
	step "Cloning config into $CONFIG_DIR"
	git clone -q "$REPO" "$CONFIG_DIR"
else
	step "Config already installed, pulling latest"
	# lazy.nvim rewrites lazy-lock.json (e.g. without the plugins you turned off). The repo's copy wins:
	# step 7 restores the pinned versions from it.
	if ! git -C "$CONFIG_DIR" diff --quiet -- lazy-lock.json; then
		note "Resetting local changes to lazy-lock.json (run :Lazy update after, and commit, to bump plugins)"
		git -C "$CONFIG_DIR" checkout -q -- lazy-lock.json
	fi
	git -C "$CONFIG_DIR" pull -q --ff-only || {
		outro "git pull failed: you have local changes in $CONFIG_DIR. Commit or stash them (git -C \"$CONFIG_DIR\" stash), then run again."
		exit 1
	}
fi

# 4. Choose plugins
load_groups
had_conf=""; [[ -f "$CONF_FILE" ]] && had_conf=1
for i in "${!NAMES[@]}"; do
	if [[ -n "$had_conf" ]]; then
		s="$(conf_state "${NAMES[i]}")"; [[ -n "$s" ]] && STATES[i]="$s"
	elif [[ -z "$fresh" ]]; then
		STATES[i]=on # installed before plugin selection existed: everything is loaded
	fi
done

ASK=() # groups to offer in the checklist
for i in "${!NAMES[@]}"; do
	if [[ -z "$had_conf" && -n "$fresh" ]] || [[ -n "$UPDATE" && "${STATES[i]}" != on ]]; then
		ASK+=("$i")
		[[ "${STATES[i]}" == off ]] && CHECKED[i]=0 || CHECKED[i]=1 # new: checked, turned off before: unchecked
	fi
done

if ((${#ASK[@]} > 0)); then
	title="Which plugins do you want?"; [[ -n "$UPDATE" ]] && title="Which plugins do you want to add?"
	if [[ -n "${NVIM_PLUGINS:-}" ]]; then
		for i in "${ASK[@]}"; do
			CHECKED[i]=0
			[[ ",${NVIM_PLUGINS// /,}," == *",all,"* || ",${NVIM_PLUGINS// /,}," == *",${NAMES[i]},"* ]] && CHECKED[i]=1
		done
	elif has_tty; then
		if ! select_many "$title"; then
			if [[ -n "$fresh" ]]; then
				note "Cancelled. Keeping every plugin; run with --update later to change."
				for i in "${ASK[@]}"; do CHECKED[i]=1; done
			else
				outro "Nothing changed."; exit 0
			fi
		fi
	else
		note "No terminal to ask: $([[ -n "$UPDATE" ]] && echo "adding new plugins" || echo "installing every plugin"). Set NVIM_PLUGINS to choose."
	fi
	for i in "${ASK[@]}"; do [[ ${CHECKED[i]} == 1 ]] && STATES[i]=on || STATES[i]=off; done
elif [[ -n "$UPDATE" ]]; then
	step "Every plugin is already installed, nothing to add"
fi
# Not asked: new groups stay off; say how to get them
new=""
for i in "${!NAMES[@]}"; do
	[[ "${STATES[i]}" == new ]] && { new+="${new:+, }${LABELS[i]}"; STATES[i]=off; }
done
[[ -n "$new" ]] && note "New plugins available: $new. Run with --update to add them."
write_conf

# 5. Tools for the chosen plugins (global, so Neovim finds them from any folder)
TOOLS=(neovim@0.12)
is_on telescope && TOOLS+=(ripgrep@latest fd@latest)                     # grep, file finder
is_on lsp && TOOLS+=(node@lts java@temurin-25)                           # pyright/ts_ls, jdtls
is_on image && TOOLS+=(imagemagick@latest)                               # non-PNG images
is_on latex && TOOLS+=(github:tectonic-typesetting/tectonic@latest)      # LaTeX compiler
names=""; for t in "${TOOLS[@]}"; do t="${t%%@*}"; names+="${names:+, }${t##*/}"; done
step "Installing tools with mise: $names"
mise use -g -y "${TOOLS[@]}"

if is_on latex; then
	step "Installing a PDF viewer for LaTeX"
	if [[ "$(uname)" == "Darwin" ]]; then
		brew install --cask skim # LaTeX viewer with sync
		# Skim: Cmd+Shift+click in the PDF jumps to that line in Neovim. Uses mise's
		# shim path because Skim started from Finder doesn't see the shell's PATH.
		defaults write -app Skim SKTeXEditorPreset -string "Custom"
		defaults write -app Skim SKTeXEditorCommand -string "$HOME/.local/share/mise/shims/nvim"
		defaults write -app Skim SKTeXEditorArguments -string "--headless -c \"VimtexInverseSearch %line '%file'\""
	elif command -v apt-get >/dev/null; then
		sudo apt-get install -y zathura zathura-pdf-poppler
	elif command -v dnf >/dev/null; then
		sudo dnf install -y zathura zathura-pdf-mupdf
	elif command -v pacman >/dev/null; then
		sudo pacman -S --needed --noconfirm zathura zathura-pdf-mupdf
	else
		note "Install zathura (or another PDF viewer) yourself."
	fi
fi

# 6. Activate mise in the shell so nvim sees node/java/etc.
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

# 7. Plugins (pinned by lazy-lock.json) and language servers
step "Installing Neovim plugins"
nvim --headless "+Lazy! restore" +qa
if is_on lsp; then
	step "Installing language servers"
	nvim --headless "+MasonInstall clangd pyright jdtls typescript-language-server texlab" +qa
fi

# 8. The stanler-nvim command, and a reminder about old backups
install_launcher
find_backups
if ((${#BACKUPS[@]} > 0)); then note "${#BACKUPS[@]} old backup(s) kept. Delete them with: stanler-nvim --clean"; fi

if is_on claude && ! command -v claude >/dev/null; then
	note "Claude Code needs the claude CLI: curl -fsSL https://claude.ai/install.sh | bash"
fi
note "Update later: stanler-nvim --update (or edit $CONF_FILE)"
note "Tip: use a Nerd Font in your terminal for icons, and kitty/WezTerm/Ghostty for image preview."
outro "Done. Open a new terminal and run: nvim"
