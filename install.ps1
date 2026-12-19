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
		New-Item -ItemType Directory -Force $bin | Out-Null
		[IO.File]::WriteAllText($launcher, $body)
	}
	$userPath = [Environment]::GetEnvironmentVariable("Path", "User")
	if (($userPath -split ";") -notcontains $bin) {
		Add-Note "Added $bin to your PATH"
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

# ---------------------------------------------------------------- progress screen
# Every step clears the screen and shows a progress bar, the steps done so far and the
# current one with a spinner. Command output goes to $LogFile; it's shown only if a step fails.
$LogFile = Join-Path $env:TEMP "stanler-nvim-install.log"
$Fancy = (Test-Interactive) -and -not [Console]::IsOutputRedirected
$Spin = @(0x280B, 0x2819, 0x2839, 0x2838, 0x283C, 0x2834, 0x2826, 0x2827, 0x2807, 0x280F | ForEach-Object { [string][char]$_ })
$Check = [string][char]0x2714; $Cross = [string][char]0x2718
$Script:Done = @(); $Script:Notes = @(); $Script:Current = $null; $Script:Total = 1
$Script:StatusRow = 0; $Script:StepStart = Get-Date; $Script:ExitCode = 0

function Add-Note($msg) { $Script:Notes += $msg }

function Show-Screen {
	if (-not $Fancy) { return }
	Clear-Host
	Write-Intro $Script:Title
	$n = $Script:Done.Count
	$total = [Math]::Max($Script:Total, $n + [int][bool]$Script:Current)
	$width = 30
	$fill = [int][Math]::Floor($width * $n / [Math]::Max(1, $total))
	Write-Host "$($G.Bar)  " -ForegroundColor DarkGray -NoNewline
	Write-Host (([string][char]0x2588) * $fill) -ForegroundColor Cyan -NoNewline
	Write-Host (([string][char]0x2591) * ($width - $fill)) -ForegroundColor DarkGray -NoNewline
	Write-Host "  $n/$total" -ForegroundColor DarkGray
	Write-Gap
	foreach ($d in $Script:Done) { Write-Host "$Check  " -ForegroundColor Green -NoNewline; Write-Host $d }
	$Script:StatusRow = [Console]::CursorTop
}

# The current step's line: spinner, title, seconds so far
function Show-Status($frame) {
	if (-not $Fancy -or -not $Script:Current) { return }
	[Console]::SetCursorPosition(0, $Script:StatusRow)
	$secs = [int]((Get-Date) - $Script:StepStart).TotalSeconds
	Write-Row "$($Spin[$frame % $Spin.Count])  " Cyan $Script:Current White "  ${secs}s" DarkGray
}

function Start-Step($title) {
	$Script:Current = $title; $Script:StepStart = Get-Date
	Add-Content $LogFile "`r`n==== $title"
	if ($Fancy) { [Console]::CursorVisible = $false; Show-Screen; Show-Status 0 } else { Step $title }
}
function Complete-Step { $Script:Done += $Script:Current; $Script:Current = $null }

function Stop-Failed($msg) {
	if ($Fancy) { [Console]::CursorVisible = $true; [Console]::SetCursorPosition(0, $Script:StatusRow); Write-Row "$Cross  " Red "$($Script:Current) failed" White }
	else { Write-Host "$Cross  $($Script:Current) failed" -ForegroundColor Red }
	Write-Gap
	Get-Content $LogFile -Tail 15 | ForEach-Object { Write-Note $_ }
	Write-Gap
	throw "$msg. Full log: $LogFile"
}

# Invoke-Native exe args [-AllowFail]: run a program with its output in the log, spinner meanwhile.
# Sets $Script:ExitCode; stops the install on failure unless -AllowFail.
function Invoke-Native {
	param([string]$Exe, [string[]]$ArgList, [switch]$AllowFail)
	Add-Content $LogFile "> $Exe $($ArgList -join ' ')"
	$cmd = Get-Command $Exe -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
	if (-not $cmd) { Stop-Failed "$Exe not found" }
	$quoted = @($ArgList | ForEach-Object { if ($_ -match '[\s"]') { '"' + ($_ -replace '"', '\"') + '"' } else { $_ } }) -join ' '
	$out = "$LogFile.out"; $err = "$LogFile.err"
	$p = Start-Process -FilePath $cmd.Source -ArgumentList $quoted -NoNewWindow -PassThru -RedirectStandardOutput $out -RedirectStandardError $err
	$null = $p.Handle # keeps ExitCode readable after the process ends
	$frame = 0
	while (-not $p.WaitForExit(100)) { Show-Status $frame; $frame++ }
	$p.WaitForExit()
	Get-Content $out, $err -ErrorAction SilentlyContinue | Add-Content $LogFile
	Remove-Item $out, $err -ErrorAction SilentlyContinue
	$Script:ExitCode = $p.ExitCode
	if ($Script:ExitCode -ne 0 -and -not $AllowFail) { Stop-Failed "$Exe exited with code $($Script:ExitCode)" }
}

# ================================================================ install / update
$Script:Title = if ($Update) { "stanler nvim setup: update" } else { "stanler nvim setup" }
Set-Content $LogFile "stanler-nvim $(Get-Date -Format s)"
if (-not $Fancy) { Write-Intro $Script:Title }
$OldSetup = (Test-Path $ConfigDir) -and -not (Test-OwnClone)
$Script:Total = 5 + [int]$OldSetup # set again once the plugins are chosen

try {
	# 1. Existing Neovim setup (anything in the config folder that isn't this repo)
	if ($OldSetup) {
		if (Get-Process nvim -ErrorAction SilentlyContinue) {
			throw "Neovim is running. Close every nvim window and run the script again."
		}
		$Old = @($ConfigDir, $DataDir) | Where-Object { Test-Path $_ }
		Show-Screen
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

		Start-Step $(if ($Choice -eq "delete") { "Deleting the old setup" } else { "Backing up the old setup" })
		foreach ($dir in $Old) {
			if ($Choice -eq "delete") {
				Remove-Item -LiteralPath $dir -Recurse -Force
			} else {
				$target = Get-BackupPath $dir
				Move-Item -LiteralPath $dir -Destination $target
				Add-Note "Old setup backed up: $target"
			}
		}
		Complete-Step
	}

	# 2. git and mise (mise can't install these itself). winget fails when a package is already installed.
	Start-Step "Installing git and mise"
	foreach ($id in "Git.Git", "jdx.mise") {
		Invoke-Native winget @("install", "--id", $id, "-e", "--silent", "--accept-source-agreements", "--accept-package-agreements") -AllowFail
	}
	Refresh-Path
	Complete-Step

	# 3. Config
	$Fresh = -not (Test-Path $ConfigDir)
	if ($Fresh) {
		Start-Step "Downloading the config"
		Invoke-Native git @("clone", "--single-branch", $Repo, $ConfigDir)
	} else {
		Start-Step "Updating the config"
		# lazy.nvim rewrites lazy-lock.json; the repo's copy wins (the plugins step installs from it)
		git -C $ConfigDir diff --quiet -- lazy-lock.json
		if ($LASTEXITCODE -ne 0) {
			Add-Note "Reset local changes to lazy-lock.json (to bump plugins: :Lazy update, then commit)"
			Invoke-Native git @("-C", $ConfigDir, "checkout", "--", "lazy-lock.json")
		}
		Invoke-Native git @("-C", $ConfigDir, "pull", "--ff-only") -AllowFail
		if ($Script:ExitCode -ne 0) { Stop-Failed "git pull failed. Commit or stash your changes in $ConfigDir (git -C `"$ConfigDir`" stash)" }
	}
	Complete-Step

	# 4. Choose plugins: on a fresh install, when there's no plugins.conf yet, and with -Update
	$Groups = @(Get-PluginGroups)
	$Conf = Read-PluginConf
	$HadConf = Test-Path $ConfFile
	foreach ($g in $Groups) {
		if ($HadConf) { if ($Conf.ContainsKey($g.Name)) { $g.State = $Conf[$g.Name] } }
		elseif (-not $Fresh) { $g.State = "on" } # installed before plugin selection existed: everything is loaded
	}

	$Ask = @()
	if (-not $HadConf -or $Update) { $Ask = $Groups }
	foreach ($g in $Ask) { $g.Checked = $g.State -ne "off" } # on and new: checked, off: unchecked
	if ($Ask.Count -gt 0) {
		$apply = $true
		if ($env:NVIM_PLUGINS) {
			$want = $env:NVIM_PLUGINS -split '[,\s]+'
			foreach ($g in $Ask) { $g.Checked = ($want -contains "all") -or ($want -contains $g.Name) }
		} elseif (Test-Interactive) {
			Show-Screen
			if (-not (Select-Many "Which plugins do you want?" $Ask)) {
				Add-Note "Plugin choice cancelled: kept as it was."
				$apply = -not $HadConf # nothing chosen before: keep every plugin
				foreach ($g in $Ask) { $g.Checked = $true }
			}
		} else {
			Add-Note "No terminal to ask which plugins: $(if ($HadConf) { 'adding new ones' } else { 'installing every one' }). Set `$env:NVIM_PLUGINS to choose."
		}
		if ($apply) { foreach ($g in $Ask) { $g.State = if ($g.Checked) { "on" } else { "off" } } }
	}
	# Not asked: new groups stay off; say how to get them
	$New = @($Groups | Where-Object { $_.State -eq "new" })
	if ($New.Count -gt 0) {
		Add-Note "New plugins available: $(@($New | ForEach-Object Label) -join ', '). Add them with: stanler-nvim --update"
		foreach ($g in $New) { $g.State = "off" }
	}
	Write-PluginConf $Groups
	function On($name) { @($Groups | Where-Object { $_.Name -eq $name -and $_.State -eq "on" }).Count -gt 0 }
	$Script:Total = $Script:Done.Count + 3 + [int](On "latex") + [int](On "lsp")

	# 5. Tools for the chosen plugins (global, so Neovim finds them from any folder)
	$Tools = @("neovim@0.12")
	if (On "telescope") { $Tools += "ripgrep@latest", "fd@latest" }                  # grep, file finder
	if (On "lsp") { $Tools += "node@lts", "java@temurin-25" }                        # pyright/ts_ls, jdtls
	if (On "image") { $Tools += "imagemagick@latest" }                               # non-PNG images
	if (On "latex") { $Tools += "github:tectonic-typesetting/tectonic@latest" }      # LaTeX compiler
	Start-Step "Installing $(($Tools | ForEach-Object { ($_ -split '@')[0] -replace '^.*/', '' }) -join ', ')"
	Invoke-Native mise (@("use", "-g", "-y") + $Tools)
	# mise shims on the user PATH, so Neovim started from anywhere sees node/java/etc.
	$Shims = Join-Path $env:LOCALAPPDATA "mise\shims"
	$UserPath = [Environment]::GetEnvironmentVariable("Path", "User")
	if (($UserPath -split ";") -notcontains $Shims) {
		[Environment]::SetEnvironmentVariable("Path", "$Shims;$UserPath", "User")
		Add-Note "Added mise shims to your PATH"
	}
	Refresh-Path
	Complete-Step

	if (On "latex") {
		Start-Step "Installing SumatraPDF (PDF viewer for LaTeX)"
		Invoke-Native winget @("install", "--id", "SumatraPDF.SumatraPDF", "-e", "--silent", "--accept-source-agreements", "--accept-package-agreements") -AllowFail
		Complete-Step
	}

	# 6. Plugins (pinned by lazy-lock.json; clean removes the ones turned off) and language servers
	Start-Step "Installing Neovim plugins"
	Invoke-Native nvim @("--headless", "+Lazy! restore", "+Lazy! clean", "+qa")
	Complete-Step
	if (On "lsp") {
		Start-Step "Installing language servers"
		Invoke-Native nvim @("--headless", "+MasonInstall clangd pyright jdtls typescript-language-server texlab", "+qa")
		Complete-Step
	}

	# 7. The stanler-nvim command
	Start-Step "Adding the stanler-nvim command"
	Install-Launcher
	Complete-Step
} finally {
	if ($Fancy) { [Console]::CursorVisible = $true }
}

$backups = @(Get-Backups)
if ($backups.Count -gt 0) { Add-Note "$($backups.Count) old backup(s) kept. Delete them with: stanler-nvim --clean" }
if ((On "claude") -and -not (Get-Command claude -ErrorAction SilentlyContinue)) {
	Add-Note "Claude Code needs the claude CLI: irm https://claude.ai/install.ps1 | iex"
}
Add-Note "Update or change plugins later: stanler-nvim --update"
Add-Note "Tip: use a Nerd Font in your terminal for icons, and WezTerm for image preview."
Show-Screen
Write-Gap
foreach ($n in $Script:Notes) { Write-Note $n }
Write-Outro "Done. Open a new terminal and run: nvim"
