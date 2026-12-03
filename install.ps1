# Neovim setup for Windows.
# Fresh machine (PowerShell):
#   irm https://raw.githubusercontent.com/xStanler/stanler-nvim-setup/master/install.ps1 | iex
# Or, from an existing clone:
#   .\install.ps1
# Safe to run again: everything is skipped or updated in place.

$ErrorActionPreference = "Stop"
$Repo = if ($env:NVIM_CONFIG_REPO) { $env:NVIM_CONFIG_REPO } else { "https://github.com/xStanler/stanler-nvim-setup.git" }
$ConfigDir = Join-Path $env:LOCALAPPDATA "nvim"
$Servers = "clangd pyright jdtls typescript-language-server texlab"
$Tools = @(
	"neovim@0.12",
	"node@lts",                                     # pyright, ts_ls
	"java@temurin-25",                              # jdtls
	"ripgrep@latest",                               # Telescope grep
	"fd@latest",                                    # Telescope file finder
	"imagemagick@latest",                           # image preview (non-PNG)
	"github:tectonic-typesetting/tectonic@latest"   # LaTeX compiler
)

function Step($msg) { Write-Host "==> $msg" -ForegroundColor Cyan }
function Refresh-Path {
	$env:Path = [Environment]::GetEnvironmentVariable("Path", "Machine") + ";" +
		[Environment]::GetEnvironmentVariable("Path", "User")
}

# 1. Things mise can't install
Step "Installing git, mise and SumatraPDF (LaTeX viewer) with winget"
foreach ($id in "Git.Git", "jdx.mise", "SumatraPDF.SumatraPDF") {
	winget install --id $id -e --silent --accept-source-agreements --accept-package-agreements | Out-Null
}
Refresh-Path

# 2. Config
if (-not (Test-Path $ConfigDir)) {
	Step "Cloning config into $ConfigDir"
	git clone $Repo $ConfigDir
} elseif (-not (Test-Path (Join-Path $ConfigDir ".git"))) {
	throw "$ConfigDir exists but is not a git clone. Move it away and run again."
} else {
	Step "Config already present, pulling latest"
	git -C $ConfigDir pull --ff-only
}

# 3. Tools (global, so Neovim finds them from any folder)
Step "Installing tools with mise"
mise use -g -y @Tools

# 4. mise shims on the user PATH, so Neovim started from anywhere sees node/java/etc.
$Shims = Join-Path $env:LOCALAPPDATA "mise\shims"
$UserPath = [Environment]::GetEnvironmentVariable("Path", "User")
if (($UserPath -split ";") -notcontains $Shims) {
	Step "Adding mise shims to user PATH"
	[Environment]::SetEnvironmentVariable("Path", "$Shims;$UserPath", "User")
}
Refresh-Path

# 5. Plugins (pinned by lazy-lock.json) and language servers
Step "Installing Neovim plugins"
nvim --headless "+Lazy! restore" +qa
Step "Installing language servers"
nvim --headless "+MasonInstall $Servers" +qa

Step "Done. Open a new terminal and run: nvim"
Write-Host "Tip: use a Nerd Font in your terminal for icons, and WezTerm for image preview." -ForegroundColor DarkGray
