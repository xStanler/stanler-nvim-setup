-- Plugin: Smear cursor | smooth animation when the cursor jumps
return {
	-- Smooth "smear" animation when the cursor jumps (works in any terminal)
	{
		"sphamba/smear-cursor.nvim",
		event = "VeryLazy",
		opts = {},
	},
}
