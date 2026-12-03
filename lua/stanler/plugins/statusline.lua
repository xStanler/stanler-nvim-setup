-- Plugin: Statusline | vim-airline status bar with the onedark theme
return {
	-- Statusline: onedark theme + Nerd Font glyphs
	{
		"vim-airline/vim-airline",
		dependencies = { "vim-airline/vim-airline-themes" },
		init = function()
			vim.g.airline_theme = "onedark"
			vim.g.airline_powerline_fonts = 1
		end,
	},
}
