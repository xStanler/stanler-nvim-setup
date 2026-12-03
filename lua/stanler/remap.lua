local g = vim.g

g.mapleader = " "
vim.keymap.set("n", "<leader>pv", vim.cmd.Ex)

function map(mode, lhs, rhs, opts)
	local options = { noremap = true }
	if opts then 
		options = vim.tbl_extend("force", options, opts)
	end
	vim.api.nvim_set_keymap(mode, lhs, rhs, options)
end

map("n", "<C-d>", "<C-d>zz")
map("n", "<C-u>", "<C-u>zz")
map("n", "n", "nzzv")
map("c", "W", "w")
map("n", "<C-n>", ":NvimTreeToggle<CR>", { silent = true })
map("n", "<leader>e", ":NvimTreeFindFile<CR>", { silent = true })
map("n", "q", "<c-v>")

-- Tabs: 7 columns wide (one less than Neovim's default of 8)
vim.opt.tabstop = 7
vim.opt.shiftwidth = 7
vim.opt.softtabstop = 7

-- Terminal: <leader>t / <leader>tr = right side, <leader>td = bottom
-- (plain <leader>t waits 'timeoutlen' for a possible r/d before opening)
local function open_terminal(split)
	return function() vim.cmd(split .. " | terminal") end
end
vim.keymap.set("n", "<leader>t", open_terminal("botright vsplit"), { desc = "Terminal right" })
vim.keymap.set("n", "<leader>tr", open_terminal("botright vsplit"), { desc = "Terminal right" })
vim.keymap.set("n", "<leader>td", open_terminal("botright split"), { desc = "Terminal down" })
-- typing plain :term also opens it on the side
vim.keymap.set("ca", "term", function()
	return (vim.fn.getcmdtype() == ":" and vim.fn.getcmdline() == "term") and "botright vsplit | terminal" or "term"
end, { expr = true })
-- Esc Esc leaves terminal-insert mode; Ctrl+w still switches windows from inside the terminal
vim.keymap.set("t", "<Esc><Esc>", [[<C-\><C-n>]], { desc = "Exit terminal mode" })
vim.keymap.set("t", "<C-w>", [[<C-\><C-n><C-w>]])
vim.api.nvim_create_autocmd("TermOpen", {
	callback = function()
		vim.opt_local.number = false
		vim.opt_local.relativenumber = false
		vim.cmd("startinsert")
	end,
})

function InsertCppTemplate()

	local lines = {
		"#include <iostream>",
		"",
		"int main() {",
		"	std::ios_base::sync_with_stdio(false); std::cin.tie(0);",
		"",
		"	",
		"",
		"	return 0;",
		"}"
	}

	vim.api.nvim_buf_set_lines(0, 0, -1, false, lines)
	vim.api.nvim_win_set_cursor(0, {6, 4})

end

vim.keymap.set("n", "<leader>cppt", InsertCppTemplate, {desc = "Insert C++ template"})
