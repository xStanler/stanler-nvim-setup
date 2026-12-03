-- Plugin: Start screen | dashboard with recent files and projects
return {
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
}
