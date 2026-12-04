-- Plugin: Telescope | fuzzy find files and grep (<leader>pf, <C-p>, <leader>ps)
return {
	{
		"nvim-telescope/telescope.nvim",
		dependencies = { "nvim-lua/plenary.nvim" },
		config = function()
			local builtin = require("telescope.builtin")
			vim.keymap.set("n", "<leader>pf", builtin.find_files, { desc = "Find files" })
			-- Git files inside a git repo, otherwise all files (git_files errors outside one)
			vim.keymap.set("n", "<C-p>", function()
				if not pcall(builtin.git_files) then builtin.find_files() end
			end, { desc = "Git files (or all files)" })
			vim.keymap.set("n", "<leader>ps", function()
				builtin.grep_string({ search = vim.fn.input("Grep > ") })
			end, { desc = "Grep" })
		end,
	},
}
