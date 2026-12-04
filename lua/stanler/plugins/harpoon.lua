-- Plugin: Harpoon | mark files and jump to them (<leader>m mark, <C-e> menu, <leader>1-4 jump)
return {
	{
		"ThePrimeagen/harpoon",
		branch = "harpoon2",
		dependencies = { "nvim-lua/plenary.nvim" },
		config = function()
			require("harpoon"):setup()
		end,
		-- <C-n> is the file tree and <leader>a… is Claude Code, so harpoon uses these
		keys = {
			{ "<leader>m", function() require("harpoon"):list():add() end, desc = "Harpoon: mark file" },
			{ "<C-e>", function()
				local harpoon = require("harpoon")
				harpoon.ui:toggle_quick_menu(harpoon:list())
			end, desc = "Harpoon: menu" },
			{ "<leader>1", function() require("harpoon"):list():select(1) end, desc = "Harpoon: file 1" },
			{ "<leader>2", function() require("harpoon"):list():select(2) end, desc = "Harpoon: file 2" },
			{ "<leader>3", function() require("harpoon"):list():select(3) end, desc = "Harpoon: file 3" },
			{ "<leader>4", function() require("harpoon"):list():select(4) end, desc = "Harpoon: file 4" },
		},
	},
}
