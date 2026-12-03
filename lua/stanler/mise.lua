-- Make mise's tools (node, java, tectonic, rg, fd, magick…) visible to Neovim
-- even when it was started from a terminal or shortcut whose PATH predates the
-- install, or from a shell without `mise activate`.

local is_win = vim.fn.has("win32") == 1
local sep = is_win and ";" or ":"

local dirs
if is_win then
	local localappdata = vim.env.LOCALAPPDATA or ""
	dirs = {
		(vim.env.MISE_DATA_DIR or (localappdata .. "/mise")) .. "/shims",
		localappdata .. "/Microsoft/WinGet/Links", -- mise.exe itself (winget), needed by the shims
	}
else
	local data = vim.env.MISE_DATA_DIR or ((vim.env.XDG_DATA_HOME or (vim.env.HOME .. "/.local/share")) .. "/mise")
	dirs = {
		data .. "/shims",
		vim.env.HOME .. "/.local/bin", -- mise itself (mise.run installer)
	}
end

local path = vim.env.PATH or ""
local norm = function(p) return vim.fs.normalize(p):lower() end
local present = {}
for entry in path:gmatch("[^" .. sep .. "]+") do present[norm(entry)] = true end

for i = #dirs, 1, -1 do -- prepend, keeping the order above
	local dir = dirs[i]
	if vim.fn.isdirectory(dir) == 1 and not present[norm(dir)] then
		path = vim.fs.normalize(dir) .. sep .. path
	end
end
vim.env.PATH = path
