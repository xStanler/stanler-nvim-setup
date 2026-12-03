-- Plugin: File tree | nvim-tree explorer (<C-n> toggle, <leader>e reveal file)
return {
	-- File explorer (<C-n> toggle, <leader>e reveal current file)
	{
		"nvim-tree/nvim-tree.lua",
		dependencies = { "nvim-mini/mini.icons" },
		init = function()
			vim.keymap.set("n", "<C-n>", "<cmd>NvimTreeToggle<CR>", { silent = true, desc = "Toggle file tree" })
			vim.keymap.set("n", "<leader>e", "<cmd>NvimTreeFindFile<CR>", { silent = true, desc = "Reveal file in tree" })
		end,
		opts = {
			sort = { sorter = "case_sensitive" },
			view = { width = 30 },
			renderer = { group_empty = true },
			filters = { dotfiles = true },
			on_attach = function(bufnr)
				local api = require("nvim-tree.api")
				api.config.mappings.default_on_attach(bufnr)
				vim.keymap.set("n", "u", api.tree.change_root_to_parent,
					{ buffer = bufnr, noremap = true, silent = true, desc = "nvim-tree: Up" })
			end,
		},
	},
}
