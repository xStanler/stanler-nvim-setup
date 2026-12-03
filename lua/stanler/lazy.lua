-- Bootstrap lazy.nvim: clones itself on first start, on any OS
local lazypath = vim.fn.stdpath("data") .. "/lazy/lazy.nvim"
if not vim.uv.fs_stat(lazypath) then
	local out = vim.fn.system({
		"git", "clone", "--filter=blob:none", "--branch=stable",
		"https://github.com/folke/lazy.nvim.git", lazypath,
	})
	if vim.v.shell_error ~= 0 then
		vim.api.nvim_echo({ { "Failed to clone lazy.nvim:\n" .. out, "ErrorMsg" } }, true, {})
		return
	end
end
vim.opt.rtp:prepend(lazypath)

-- Every file in lua/stanler/plugins/ is a list of plugins; plugins.conf picks
-- which optional ones load (see lua/stanler/selection.lua)
require("lazy").setup(require("stanler.selection").spec(), {
	change_detection = { enabled = false },
	rocks = { enabled = false },
	install = { colorscheme = { "onedark" } },
})
