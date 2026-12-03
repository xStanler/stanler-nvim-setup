return {
	{
		"nvim-telescope/telescope.nvim",
		dependencies = { "nvim-lua/plenary.nvim" },
		config = function()
			local builtin = require("telescope.builtin")
			vim.keymap.set("n", "<leader>pf", builtin.find_files, { desc = "Find files" })
			vim.keymap.set("n", "<C-p>", builtin.git_files, { desc = "Git files" })
			vim.keymap.set("n", "<leader>ps", function()
				builtin.grep_string({ search = vim.fn.input("Grep > ") })
			end, { desc = "Grep" })
		end,
	},

	-- Auto-close brackets/quotes (Lua replacement for auto-pairs; works with blink.cmp's <CR>)
	{ "windwp/nvim-autopairs", event = "InsertEnter", opts = {} },

	-- gcc / gc{motion} to comment
	{ "terrortylor/nvim-comment", main = "nvim_comment", opts = {} },

	{ "ThePrimeagen/vim-be-good", cmd = "VimBeGood" },

	-- Image preview: open a .png/.jpg/.gif/.webp/.pdf… file to see it, and images
	-- inside Markdown render inline. Needs a terminal that speaks the kitty graphics
	-- protocol (WezTerm, kitty, Ghostty); ImageMagick for formats other than PNG.
	-- Check with :checkhealth snacks
	{
		"folke/snacks.nvim",
		priority = 900,
		lazy = false,
		opts = {
			image = { enabled = true },
		},
	},
}
