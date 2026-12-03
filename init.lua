-- cache compiled Lua modules (faster startup)
vim.loader.enable()

-- disable netrw (nvim-tree replaces it); must happen before plugins load
vim.g.loaded_netrw = 1
vim.g.loaded_netrwPlugin = 1

vim.opt.termguicolors = true
vim.wo.number = true
vim.wo.relativenumber = true

require("stanler")
