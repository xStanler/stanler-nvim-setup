-- Always loaded: colorschemes and icons (other plugins depend on them)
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
}
