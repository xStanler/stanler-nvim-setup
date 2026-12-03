-- Plugin: Git signs | changed lines in the sign column, hunk actions (]h, <leader>h...)
return {
	-- Git: changed lines marked in the sign column + hunk actions
	--   ]h / [h       next / previous change
	--   <leader>hp    preview change        <leader>hb  blame current line
	--   <leader>hs    stage change          <leader>hr  undo (reset) change
	--   <leader>hd    diff against index
	{
		"lewis6991/gitsigns.nvim",
		event = { "BufReadPre", "BufNewFile" },
		opts = {
			on_attach = function(bufnr)
				local gs = require("gitsigns")
				local map = function(mode, lhs, rhs, desc)
					vim.keymap.set(mode, lhs, rhs, { buffer = bufnr, desc = desc })
				end
				map("n", "]h", function() gs.nav_hunk("next") end, "Next git change")
				map("n", "[h", function() gs.nav_hunk("prev") end, "Prev git change")
				map("n", "<leader>hp", gs.preview_hunk, "Preview change")
				map("n", "<leader>hs", gs.stage_hunk, "Stage change")
				map("n", "<leader>hr", gs.reset_hunk, "Reset change")
				map("n", "<leader>hb", function() gs.blame_line({ full = true }) end, "Blame line")
				map("n", "<leader>hd", gs.diffthis, "Diff file")
			end,
		},
	},
}
