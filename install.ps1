# Neovim setup for Windows.
# Fresh machine (PowerShell):
#   irm https://raw.githubusercontent.com/xStanler/stanler-nvim-setup/master/install.ps1 | iex
# Or, from an existing clone:
#   .\install.ps1
#
# It asks which plugins you want (all checked by default) and remembers the answer in
# plugins.conf. To add plugins you left out, or new ones from a later version:
#   .\install.ps1 -Update
#   & ([scriptblock]::Create((irm https://raw.githubusercontent.com/xStanler/stanler-nvim-setup/master/install.ps1))) -Update
#
# Safe to run again: everything is skipped or updated in place.
# If a different Neovim setup is found, it asks whether to delete it or back it up.
# No questions (scripts, CI):
#   $env:NVIM_EXISTING = "delete" or "backup"
#   $env:NVIM_PLUGINS  = "all", or names to turn on: "lsp,telescope,claude"
#   $env:NVIM_UPDATE   = "1"   (same as -Update)
#
# After the first install, the `stanler-nvim` command runs this script from anywhere:
#   stanler-nvim --update    pull the latest config, add new plugins, sync plugins and tools
#   stanler-nvim --clean     delete old backups (<folder>.bak-<date>) left by the installer
#   stanler-nvim --uninstall remove the setup (asks what: config, plugins, Neovim, tools...)
#   stanler-nvim --help
param(
	[switch]$Update,
	[switch]$Clean,
	[switch]$Uninstall,
	[switch]$Help,
	[Parameter(ValueFromRemainingArguments = $true)][string[]]$Rest
)

$ErrorActionPreference = "Stop"
# Accept --update / --clean / --help as well (how PowerShell binds them depends on how it was started)
foreach ($a in $Rest) {
	switch -Regex ($a) {
		'^--?(u|update)$' { $Update = $true }
		'^--?(c|clean)$' { $Clean = $true }
		'^--?uninstall$' { $Uninstall = $true }
		'^(--?(h|help)|/\?)$' { $Help = $true }
		default { throw "Unknown option: $a (try --help)" }
	}
}
if ($Help) {
	@"
stanler-nvim: install and update the stanler Neovim setup

  stanler-nvim             install, or pull the latest config and sync plugins and tools
  stanler-nvim --update    the same, and offer plugins you don't have yet
  stanler-nvim --clean     delete old backups left by the installer (<folder>.bak-<date>)
  stanler-nvim --uninstall remove the setup; asks what (config, plugins, Neovim, tools, backups)
  stanler-nvim --help      this text

Plugin versions:  :Lazy update in Neovim, then commit lazy-lock.json
"@
	return
}
$Update = $Update -or [bool]$env:NVIM_UPDATE
$Repo = if ($env:NVIM_CONFIG_REPO) { $env:NVIM_CONFIG_REPO } else { "https://github.com/xStanler/stanler-nvim-setup.git" }
$RepoName = [IO.Path]::GetFileNameWithoutExtension($Repo)
$ConfigDir = Join-Path $env:LOCALAPPDATA "nvim"
$DataDir = Join-Path $env:LOCALAPPDATA "nvim-data" # plugins, Mason, history, swap files
$ConfFile = Join-Path $ConfigDir "plugins.conf"
$Stamp = Get-Date -Format "yyyy-MM-dd"

# ---------------------------------------------------------------- prompts
# Arrow-key menus in the style of `npx skills` / @clack/prompts.
# Glyphs are built from code points so the file stays ASCII (PowerShell 5.1 reads
# BOM-less files as ANSI).
try { [Console]::OutputEncoding = [Text.Encoding]::UTF8 } catch {}
$G = @{
	Bar = [string][char]0x2502; Top = [string][char]0x250C; End = [string][char]0x2514
	Active = [string][char]0x25C6; Done = [string][char]0x25C7; Step = [string][char]0x25CF
	On = [string][char]0x25FC; Off = [string][char]0x25FB; Radio = [string][char]0x25CB; Ptr = [string][char]0x276F
}

function Test-Interactive {
	try { $Host.Name -eq "ConsoleHost" -and -not [Console]::IsInputRedirected -and [Console]::WindowWidth -gt 0 }
	catch { $false }
}

# Write-Row text color [text color ...]: one screen line, cut to the window width and
# padded with spaces so a redraw fully covers the previous one.
function Write-Row {
	$width = [Math]::Max(20, [Console]::WindowWidth - 1)
	$used = 0
	for ($i = 0; $i -lt $args.Count; $i += 2) {
		$text = [string]$args[$i]
		$color = if ($args[$i + 1]) { $args[$i + 1] } else { "Gray" }
		if ($used + $text.Length -gt $width) { $text = $text.Substring(0, [Math]::Max(0, $width - $used)) }
		if ($text) { Write-Host $text -ForegroundColor $color -NoNewline }
		$used += $text.Length
	}
	Write-Host (" " * ($width - $used))
}

function Write-Intro($title) { Write-Host ""; Write-Host "$($G.Top)  " -ForegroundColor DarkGray -NoNewline; Write-Host " $title " -ForegroundColor Black -BackgroundColor Cyan }
function Write-Gap { Write-Host $G.Bar -ForegroundColor DarkGray }
function Step($msg) { Write-Gap; Write-Host "$($G.Step)  " -ForegroundColor Cyan -NoNewline; Write-Host $msg }
function Write-Note($msg) { Write-Host "$($G.Bar)  " -ForegroundColor DarkGray -NoNewline; Write-Host $msg -ForegroundColor DarkGray }
function Write-Outro($msg) { Write-Gap; Write-Host "$($G.End)  " -ForegroundColor DarkGray -NoNewline; Write-Host $msg -ForegroundColor Green; Write-Host "" }

# Replace a finished prompt with a two-line summary
function Close-Prompt($top, $rows, $title, $answer) {
	[Console]::SetCursorPosition(0, $top)
	for ($i = 0; $i -lt $rows; $i++) { Write-Row "" }
	[Console]::SetCursorPosition(0, $top)
	Write-Host "$($G.Done)  " -ForegroundColor Green -NoNewline; Write-Host $title
	Write-Host "$($G.Bar)  " -ForegroundColor DarkGray -NoNewline; Write-Host $answer -ForegroundColor DarkGray
}

# Pick one: returns the index of the chosen option, or -1 for Esc / q
function Select-One($title, [string[]]$options) {
	Write-Gap
	$cur = 0; $rows = $options.Count + 2
	$draw = {
		Write-Row "$($G.Active)  " Cyan $title White
		for ($i = 0; $i -lt $options.Count; $i++) {
			if ($i -eq $cur) { Write-Row "$($G.Bar)  " Cyan "$($G.Step) " Green $options[$i] White }
			else { Write-Row "$($G.Bar)  " Cyan "$($G.Radio) " DarkGray $options[$i] DarkGray }
		}
		Write-Row $G.End Cyan
	}
	& $draw
	$top = [Console]::CursorTop - $rows
	$choice = $null
	[Console]::CursorVisible = $false
	try {
		while ($null -eq $choice) {
			switch ([Console]::ReadKey($true).Key.ToString()) {
				{ $_ -in "UpArrow", "K" } { $cur = ($cur - 1 + $options.Count) % $options.Count }
				{ $_ -in "DownArrow", "J", "Tab" } { $cur = ($cur + 1) % $options.Count }
				"Enter" { $choice = $cur }
				{ $_ -in "Escape", "Q" } { $choice = -1 }
			}
			[Console]::SetCursorPosition(0, $top); & $draw
		}
	} finally { [Console]::CursorVisible = $true }
	Close-Prompt $top $rows $title $(if ($choice -ge 0) { $options[$choice] } else { "cancelled" })
	$choice
}

# Check several: $items are objects with Label, Hint and Checked; Checked is updated in place.
# Returns $false for Esc / q.
function Select-Many($title, $items) {
	Write-Gap
	$cur = 0; $rows = $items.Count + 3
	$draw = {
		Write-Row "$($G.Active)  " Cyan $title White
		Write-Row "$($G.Bar)  " Cyan "up/down move  space toggle  a all/none  enter confirm" DarkGray
		for ($i = 0; $i -lt $items.Count; $i++) {
			$it = $items[$i]; $here = $i -eq $cur
			Write-Row "$($G.Bar)  " Cyan `
				$(if ($here) { "$($G.Ptr) " } else { "  " }) Cyan `
				$(if ($it.Checked) { "$($G.On) " } else { "$($G.Off) " }) $(if ($it.Checked) { "Green" } else { "DarkGray" }) `
				$it.Label $(if ($here) { "White" } else { "Gray" }) `
				$(if ($it.Hint) { "  $($it.Hint)" } else { "" }) DarkGray
		}
		Write-Row $G.End Cyan
	}
	& $draw
	$top = [Console]::CursorTop - $rows
	$done = $null
	[Console]::CursorVisible = $false
	try {
		while ($null -eq $done) {
			switch ([Console]::ReadKey($true).Key.ToString()) {
				{ $_ -in "UpArrow", "K" } { $cur = ($cur - 1 + $items.Count) % $items.Count }
				{ $_ -in "DownArrow", "J", "Tab" } { $cur = ($cur + 1) % $items.Count }
				"Spacebar" { $items[$cur].Checked = -not $items[$cur].Checked }
				"A" { $all = @($items | Where-Object { -not $_.Checked }).Count -gt 0; foreach ($it in $items) { $it.Checked = $all } }
				"Enter" { $done = $true }
				{ $_ -in "Escape", "Q" } { $done = $false }
			}
			[Console]::SetCursorPosition(0, $top); & $draw
		}
	} finally { [Console]::CursorVisible = $true }
	$picked = @($items | Where-Object Checked | ForEach-Object Label) -join ", "
	Close-Prompt $top $rows $title $(if (-not $done) { "cancelled" } elseif ($picked) { $picked } else { "none" })
	$done
}

# ---------------------------------------------------------------- helpers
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

# Backups made by step 1: <config or data folder>.bak-<date>
function Get-Backups {
	foreach ($dir in $ConfigDir, $DataDir) {
		Get-ChildItem -LiteralPath (Split-Path $dir) -Directory -Filter "$(Split-Path $dir -Leaf).bak-*" -ErrorAction SilentlyContinue
	}
}
function Get-SizeText($path) {
	$bytes = (Get-ChildItem -LiteralPath $path -Recurse -Force -File -ErrorAction SilentlyContinue | Measure-Object Length -Sum).Sum
	if ($bytes -ge 1GB) { "{0:N1} GB" -f ($bytes / 1GB) } elseif ($bytes -ge 1MB) { "{0:N0} MB" -f ($bytes / 1MB) } else { "{0:N0} KB" -f ($bytes / 1KB) }
}

# The `stanler-nvim` command: a small .cmd in ~\.local\bin that runs this script from the config folder
function Install-Launcher {
	$bin = Join-Path $env:USERPROFILE ".local\bin"
	$launcher = Join-Path $bin "stanler-nvim.cmd"
	$body = "@echo off`r`npowershell -NoProfile -ExecutionPolicy Bypass -File `"%LOCALAPPDATA%\nvim\install.ps1`" %*`r`n"
	if (-not (Test-Path $launcher) -or (Get-Content $launcher -Raw) -ne $body) {
		Step "Adding the stanler-nvim command ($launcher)"
		New-Item -ItemType Directory -Force $bin | Out-Null
		[IO.File]::WriteAllText($launcher, $body)
	}
	$userPath = [Environment]::GetEnvironmentVariable("Path", "User")
	if (($userPath -split ";") -notcontains $bin) {
		Step "Adding $bin to user PATH"
		[Environment]::SetEnvironmentVariable("Path", "$bin;$userPath", "User")
	}
}

# Optional plugin groups: files in lua/stanler/plugins/ starting with "-- Plugin: Label | hint"
function Get-PluginGroups {
	Get-ChildItem (Join-Path $ConfigDir "lua\stanler\plugins\*.lua") | Sort-Object Name | ForEach-Object {
		$line = Get-Content $_.FullName -TotalCount 1 -Encoding UTF8
		if ($line -match '^--\s*Plugin:\s*(.+?)\s*\|\s*(.*)$') {
			[pscustomobject]@{ Name = $_.BaseName; Label = $Matches[1]; Hint = $Matches[2]; State = "new"; Checked = $true }
		}
	}
}
function Read-PluginConf {
	$conf = @{}
	if (Test-Path $ConfFile) {
		foreach ($line in Get-Content $ConfFile) {
			if ($line -match '^\s*([\w.-]+)\s*=\s*(\w+)') { $conf[$Matches[1]] = $Matches[2].ToLower() }
		}
	}
	$conf
}
function Write-PluginConf($groups) {
	$lines = @(
		"# Plugins to load. Written by install.ps1 / install.sh; edit freely."
		"# After changing it restart Neovim: :Lazy install adds plugins turned on, :Lazy clean removes ones turned off."
		"# Groups missing from this file (new in a later version) stay off until you run the installer with -update."
	) + @($groups | ForEach-Object { "{0} = {1}" -f $_.Name, $_.State })
	[IO.File]::WriteAllLines($ConfFile, [string[]]$lines) # UTF-8 without BOM
}

# ================================================================ run
if ($Uninstall) {
	Write-Intro "stanler nvim setup: uninstall"
	if (Get-Process nvim -ErrorAction SilentlyContinue) { throw "Neovim is running. Close every nvim window and run the script again." }
	$launcher = Join-Path $env:USERPROFILE ".local\bin\stanler-nvim.cmd"
	$backups = @(Get-Backups)
	$items = @(
		[pscustomobject]@{ Key = "config"; Label = "Config"; Hint = $ConfigDir; Checked = $true }
		[pscustomobject]@{ Key = "data"; Label = "Plugins, language servers, history"; Hint = $DataDir; Checked = $true }
		[pscustomobject]@{ Key = "command"; Label = "stanler-nvim command"; Hint = $launcher; Checked = $true }
		[pscustomobject]@{ Key = "neovim"; Label = "Neovim"; Hint = "installed with mise"; Checked = $true }
		[pscustomobject]@{ Key = "tools"; Label = "Plugin tools"; Hint = "node, java, ripgrep, fd, imagemagick, tectonic (other programs may use them)"; Checked = $false }
	)
	if ($backups.Count -gt 0) {
		$items += [pscustomobject]@{ Key = "backups"; Label = "Old backups"; Hint = (@($backups | ForEach-Object Name) -join ", "); Checked = $false }
	}
	if (Test-Interactive) {
		if (-not (Select-Many "What do you want to remove?" $items)) { Write-Outro "Nothing changed."; return }
		if (@($items | Where-Object Checked).Count -eq 0) { Write-Outro "Nothing changed."; return }
		if ((Select-One "Remove it for good?" @("No, keep everything", "Yes, remove it")) -ne 1) { Write-Outro "Nothing changed."; return }
	} elseif ($env:NVIM_UNINSTALL -ne "yes") {
		throw "No terminal to ask. Set `$env:NVIM_UNINSTALL = 'yes' to remove config, plugins, the command and Neovim."
	}
	function Picked($key) { @($items | Where-Object { $_.Key -eq $key -and $_.Checked }).Count -gt 0 }
	function Remove-Dir($path) { if (Test-Path -LiteralPath $path) { Step "Deleting $path"; Remove-Item -LiteralPath $path -Recurse -Force } }
	function Remove-MiseTool($tool) { try { mise unuse -g $tool 2>$null | Out-Null } catch {} }

	Set-Location $env:USERPROFILE # a folder can't be deleted while we're in it
	if (Picked "config") { Remove-Dir $ConfigDir }
	if (Picked "data") { Remove-Dir $DataDir }
	if (Picked "backups") { foreach ($b in $backups) { Remove-Dir $b.FullName } }
	if ((Picked "command") -and (Test-Path $launcher)) { Step "Deleting $launcher"; Remove-Item -LiteralPath $launcher -Force }
	if (Get-Command mise -ErrorAction SilentlyContinue) {
		if (Picked "neovim") { Step "Removing Neovim (mise)"; Remove-MiseTool "neovim" }
		if (Picked "tools") {
			Step "Removing plugin tools (mise)"
			foreach ($t in "node", "java", "ripgrep", "fd", "imagemagick", "github:tectonic-typesetting/tectonic") { Remove-MiseTool $t }
		}
	} elseif ((Picked "neovim") -or (Picked "tools")) { Write-Note "mise not found: Neovim and tools were not removed." }
	Write-Note "Kept: git, mise$(if (Get-Command SumatraPDF -ErrorAction SilentlyContinue) { ', SumatraPDF' }). Remove with: winget uninstall jdx.mise"
	Write-Outro "Uninstalled."
	return
}

if ($Clean) {
	Write-Intro "stanler nvim setup: clean"
	$backups = @(Get-Backups)
	if ($backups.Count -eq 0) { Write-Outro "No backups to delete."; return }
	$items = @($backups | ForEach-Object { [pscustomobject]@{ Label = $_.FullName; Hint = Get-SizeText $_.FullName; Checked = $true } })
	if (Test-Interactive) {
		if (-not (Select-Many "Which backups do you want to delete?" $items)) { Write-Outro "Nothing changed."; return }
	} else {
		Write-Note "No terminal to ask: deleting every backup."
	}
	$picked = @($items | Where-Object Checked)
	if ($picked.Count -eq 0) { Write-Outro "Nothing changed."; return }
	foreach ($it in $picked) {
		Step "Deleting $($it.Label)"
		Remove-Item -LiteralPath $it.Label -Recurse -Force
	}
	Write-Outro "Deleted $($picked.Count) backup(s)."
	return
}

Write-Intro $(if ($Update) { "stanler nvim setup: update" } else { "stanler nvim setup" })

# 1. Existing Neovim setup (anything in the config folder that isn't this repo)
if ((Test-Path $ConfigDir) -and -not (Test-OwnClone)) {
	if (Get-Process nvim -ErrorAction SilentlyContinue) {
		throw "Neovim is running. Close every nvim window and run the script again."
	}
	$Old = @($ConfigDir, $DataDir) | Where-Object { Test-Path $_ }
	Write-Gap
	Write-Host "$($G.Step)  " -ForegroundColor Yellow -NoNewline; Write-Host "Found an existing Neovim setup:" -ForegroundColor Yellow
	$Old | ForEach-Object { Write-Note $_ }

	$Choice = $env:NVIM_EXISTING
	if ($Choice -notin "delete", "backup") {
		if (-not (Test-Interactive)) { throw "No terminal to ask. Set `$env:NVIM_EXISTING = 'delete' or 'backup'." }
		switch (Select-One "What should happen to it?" @("Back it up (renamed to <folder>.bak-$Stamp)", "Delete it permanently", "Quit, change nothing")) {
			0 { $Choice = "backup" }
			1 { $Choice = "delete" }
			default { Write-Outro "Nothing changed."; return }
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

# 2. git and mise (mise can't install these itself)
Step "Installing git and mise with winget"
foreach ($id in "Git.Git", "jdx.mise") {
	winget install --id $id -e --silent --accept-source-agreements --accept-package-agreements | Out-Null
}
Refresh-Path

# 3. Config
$Fresh = -not (Test-Path $ConfigDir)
if ($Fresh) {
	Step "Cloning config into $ConfigDir"
	git clone -q $Repo $ConfigDir
} else {
	Step "Config already installed, pulling latest"
	# lazy.nvim rewrites lazy-lock.json (e.g. without the plugins you turned off). The repo's copy wins:
	# step 7 restores the pinned versions from it.
	git -C $ConfigDir diff --quiet -- lazy-lock.json
	if ($LASTEXITCODE -ne 0) {
		Write-Note "Resetting local changes to lazy-lock.json (run :Lazy update after, and commit, to bump plugins)"
		git -C $ConfigDir checkout -q -- lazy-lock.json
	}
	git -C $ConfigDir pull -q --ff-only
	if ($LASTEXITCODE -ne 0) { throw "git pull failed: you have local changes in $ConfigDir. Commit or stash them (git -C `"$ConfigDir`" stash), then run again." }
}

# 4. Choose plugins
$Groups = @(Get-PluginGroups)
$Conf = Read-PluginConf
$HadConf = Test-Path $ConfFile
foreach ($g in $Groups) {
	if ($HadConf) { if ($Conf.ContainsKey($g.Name)) { $g.State = $Conf[$g.Name] } }
	elseif (-not $Fresh) { $g.State = "on" } # installed before plugin selection existed: everything is loaded
}

$Ask = @() # groups to offer in the checklist
if (-not $HadConf -and $Fresh) { $Ask = $Groups }
elseif ($Update) { $Ask = @($Groups | Where-Object { $_.State -ne "on" }) }
foreach ($g in $Ask) { $g.Checked = $g.State -ne "off" } # new: checked, turned off before: unchecked

if ($Ask.Count -gt 0) {
	$title = if ($Update) { "Which plugins do you want to add?" } else { "Which plugins do you want?" }
	if ($env:NVIM_PLUGINS) {
		$want = $env:NVIM_PLUGINS -split '[,\s]+'
		foreach ($g in $Ask) { $g.Checked = ($want -contains "all") -or ($want -contains $g.Name) }
	} elseif (Test-Interactive) {
		if (-not (Select-Many $title $Ask)) {
			if ($Fresh) { Write-Note "Cancelled. Keeping every plugin; run with -Update later to change."; foreach ($g in $Ask) { $g.Checked = $true } }
			else { Write-Outro "Nothing changed."; return }
		}
	} else {
		Write-Note "No terminal to ask: $(if ($Update) { 'adding new plugins' } else { 'installing every plugin' }). Set `$env:NVIM_PLUGINS to choose."
	}
	foreach ($g in $Ask) { $g.State = if ($g.Checked) { "on" } else { "off" } }
} elseif ($Update) {
	Step "Every plugin is already installed, nothing to add"
}
# Not asked: new groups stay off; say how to get them
$New = @($Groups | Where-Object { $_.State -eq "new" })
if ($New.Count -gt 0) {
	Write-Note "New plugins available: $(@($New | ForEach-Object Label) -join ', '). Run with -Update to add them."
	foreach ($g in $New) { $g.State = "off" }
}
Write-PluginConf $Groups
function On($name) { @($Groups | Where-Object { $_.Name -eq $name -and $_.State -eq "on" }).Count -gt 0 }

# 5. Tools for the chosen plugins (global, so Neovim finds them from any folder)
$Tools = @("neovim@0.12")
if (On "telescope") { $Tools += "ripgrep@latest", "fd@latest" }                  # grep, file finder
if (On "lsp") { $Tools += "node@lts", "java@temurin-25" }                        # pyright/ts_ls, jdtls
if (On "image") { $Tools += "imagemagick@latest" }                               # non-PNG images
if (On "latex") { $Tools += "github:tectonic-typesetting/tectonic@latest" }      # LaTeX compiler
Step "Installing tools with mise: $(($Tools | ForEach-Object { ($_ -split '@')[0] -replace '^.*/', '' }) -join ', ')"
mise use -g -y @Tools
if (On "latex") {
	Step "Installing SumatraPDF (LaTeX viewer) with winget"
	winget install --id SumatraPDF.SumatraPDF -e --silent --accept-source-agreements --accept-package-agreements | Out-Null
}

# 6. mise shims on the user PATH, so Neovim started from anywhere sees node/java/etc.
$Shims = Join-Path $env:LOCALAPPDATA "mise\shims"
$UserPath = [Environment]::GetEnvironmentVariable("Path", "User")
if (($UserPath -split ";") -notcontains $Shims) {
	Step "Adding mise shims to user PATH"
	[Environment]::SetEnvironmentVariable("Path", "$Shims;$UserPath", "User")
}
Refresh-Path

# 7. Plugins (pinned by lazy-lock.json) and language servers
Step "Installing Neovim plugins"
nvim --headless "+Lazy! restore" +qa
if (On "lsp") {
	Step "Installing language servers"
	nvim --headless "+MasonInstall clangd pyright jdtls typescript-language-server texlab" +qa
}

# 8. The stanler-nvim command, and a reminder about old backups
Install-Launcher
$backups = @(Get-Backups)
if ($backups.Count -gt 0) { Write-Note "$($backups.Count) old backup(s) kept. Delete them with: stanler-nvim --clean" }

if ((On "claude") -and -not (Get-Command claude -ErrorAction SilentlyContinue)) {
	Write-Note "Claude Code needs the claude CLI: irm https://claude.ai/install.ps1 | iex"
}
Write-Note "Update later: stanler-nvim --update (or edit $ConfFile)"
Write-Note "Tip: use a Nerd Font in your terminal for icons, and WezTerm for image preview."
Write-Outro "Done. Open a new terminal and run: nvim"
