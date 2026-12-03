return {
	-- Active colorscheme
	{
		"navarasu/onedark.nvim",
		priority = 1000, -- load before everything else
		config = function()
			require("onedark").setup({ style = "darker" })
			vim.cmd.colorscheme("onedark")
		end,
	},

	-- Alternative colorscheme, switch with :colorscheme rose-pine
	{ "rose-pine/neovim", name = "rose-pine", lazy = true, opts = {} },

	-- Statusline: onedark theme + Nerd Font glyphs
	{
		"vim-airline/vim-airline",
		dependencies = { "vim-airline/vim-airline-themes" },
		init = function()
			vim.g.airline_theme = "onedark"
			vim.g.airline_powerline_fonts = 1
		end,
	},

	-- Icon provider. Pretends to be nvim-web-devicons, so plugins that expect
	-- devicons (nvim-tree, telescope, dashboard) use mini.icons instead.
	{
		"nvim-mini/mini.icons",
		lazy = false,
		config = function()
			require("mini.icons").setup()
			MiniIcons.mock_nvim_web_devicons()
		end,
	},

	-- Start screen
	{
		"nvimdev/dashboard-nvim",
		event = "VimEnter",
		dependencies = { "nvim-mini/mini.icons" },
		opts = {
			theme = "hyper",
			config = {
				week_header = { enable = false },
				header = {
					"",
					" ███╗   ██╗███████╗ ██████╗ ██╗   ██╗██╗███╗   ███╗",
					" ████╗  ██║██╔════╝██╔═══██╗██║   ██║██║████╗ ████║",
					" ██╔██╗ ██║█████╗  ██║   ██║██║   ██║██║██╔████╔██║",
					" ██║╚██╗██║██╔══╝  ██║   ██║╚██╗ ██╔╝██║██║╚██╔╝██║",
					" ██║ ╚████║███████╗╚██████╔╝ ╚████╔╝ ██║██║ ╚═╝ ██║",
					" ╚═╝  ╚═══╝╚══════╝ ╚═════╝   ╚═══╝  ╚═╝╚═╝     ╚═╝",
					"",
				},
				shortcut = {
					{ desc = "󰊳 Update", group = "@property", action = "Lazy update", key = "u" },
					{ desc = " Files", group = "Label", action = "Telescope find_files", key = "f" },
					{ desc = " Grep", group = "Number", action = "Telescope live_grep", key = "g" },
					{ desc = " Mason", group = "DiagnosticHint", action = "Mason", key = "m" },
					{ desc = " Config", group = "String",
						action = "Telescope find_files cwd=" .. vim.fn.stdpath("config"), key = "c" },
				},
				packages = { enable = true },
				project = { enable = true, limit = 8, label = "Recent projects:", action = "Telescope find_files cwd=" },
				mru = { enable = true, limit = 10, label = "Recent files:", cwd_only = false },
				footer = {},
			},
		},
	},

	-- File explorer (<C-n> toggle, <leader>e reveal current file)
	{
		"nvim-tree/nvim-tree.lua",
		dependencies = { "nvim-mini/mini.icons" },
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
