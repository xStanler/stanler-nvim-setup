# Neovim setup for Windows.
# Fresh machine (PowerShell):
#   irm https://raw.githubusercontent.com/xStanler/stanler-nvim-setup/master/install.ps1 | iex
# Or, from an existing clone:
#   .\install.ps1
# Safe to run again: everything is skipped or updated in place.
# If a different Neovim setup is found, it asks whether to delete it or back it up.
# Skip the question with $env:NVIM_EXISTING = "delete" or "backup".

$ErrorActionPreference = "Stop"
$Repo = if ($env:NVIM_CONFIG_REPO) { $env:NVIM_CONFIG_REPO } else { "https://github.com/xStanler/stanler-nvim-setup.git" }
$RepoName = [IO.Path]::GetFileNameWithoutExtension($Repo)
$ConfigDir = Join-Path $env:LOCALAPPDATA "nvim"
$DataDir = Join-Path $env:LOCALAPPDATA "nvim-data" # plugins, Mason, history, swap files
$Stamp = Get-Date -Format "yyyy-MM-dd"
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

function Test-OwnClone {
	$gitConfig = Join-Path $ConfigDir ".git\config"
	(Test-Path $gitConfig) -and ((Get-Content $gitConfig -Raw) -match [regex]::Escape($RepoName))
}
function Get-BackupPath($path) {
	$target = "$path.bak-$Stamp"
	if (Test-Path $target) { $target = "$path.bak-" + (Get-Date -Format "yyyy-MM-dd-HHmmss") }
	$target
}

# 1. Existing Neovim setup (anything in the config folder that isn't this repo)
if ((Test-Path $ConfigDir) -and -not (Test-OwnClone)) {
	if (Get-Process nvim -ErrorAction SilentlyContinue) {
		throw "Neovim is running. Close every nvim window and run the script again."
	}
	$Old = @($ConfigDir, $DataDir) | Where-Object { Test-Path $_ }
	Write-Host ""
	Write-Host "Found an existing Neovim setup:" -ForegroundColor Yellow
	$Old | ForEach-Object { Write-Host "  $_" }

	$Choice = $env:NVIM_EXISTING
	while ($Choice -notin "delete", "backup") {
		Write-Host ""
		Write-Host "  [D] Delete it permanently"
		Write-Host "  [B] Back it up (renamed to <folder>.bak-$Stamp)"
		Write-Host "  [Q] Quit, change nothing"
		switch ((Read-Host "Choose d / b / q").Trim().ToLower()) {
			"d" { $Choice = "delete" }
			"b" { $Choice = "backup" }
			"q" { Write-Host "Nothing changed."; return }
		}
	}

	foreach ($dir in $Old) {
		if ($Choice -eq "delete") {
			Step "Deleting $dir"
			Remove-Item -LiteralPath $dir -Recurse -Force
		} else {
			$target = Get-BackupPath $dir
			Step "Backing up $dir -> $target"
			Move-Item -LiteralPath $dir -Destination $target
		}
	}
}

# 2. Things mise can't install
Step "Installing git, mise and SumatraPDF (LaTeX viewer) with winget"
foreach ($id in "Git.Git", "jdx.mise", "SumatraPDF.SumatraPDF") {
	winget install --id $id -e --silent --accept-source-agreements --accept-package-agreements | Out-Null
}
Refresh-Path

# 3. Config
if (-not (Test-Path $ConfigDir)) {
	Step "Cloning config into $ConfigDir"
	git clone $Repo $ConfigDir
} else {
	Step "Config already installed, pulling latest"
	git -C $ConfigDir pull --ff-only
}

# 4. Tools (global, so Neovim finds them from any folder)
Step "Installing tools with mise"
mise use -g -y @Tools

# 5. mise shims on the user PATH, so Neovim started from anywhere sees node/java/etc.
$Shims = Join-Path $env:LOCALAPPDATA "mise\shims"
$UserPath = [Environment]::GetEnvironmentVariable("Path", "User")
if (($UserPath -split ";") -notcontains $Shims) {
	Step "Adding mise shims to user PATH"
	[Environment]::SetEnvironmentVariable("Path", "$Shims;$UserPath", "User")
}
Refresh-Path

# 6. Plugins (pinned by lazy-lock.json) and language servers
Step "Installing Neovim plugins"
nvim --headless "+Lazy! restore" +qa
Step "Installing language servers"
nvim --headless "+MasonInstall $Servers" +qa

Step "Done. Open a new terminal and run: nvim"
Write-Host "Tip: use a Nerd Font in your terminal for icons, and WezTerm for image preview." -ForegroundColor DarkGray
