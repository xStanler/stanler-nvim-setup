-- Plugin: Image preview | show images and PDFs in Neovim (snacks.nvim, kitty graphics terminals)
return {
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
