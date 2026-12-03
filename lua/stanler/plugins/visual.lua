-- Visual feedback: edit highlights, animated cursor, git change markers

return {
	-- Flash a highlight over whatever undo / redo / paste / yank / search touched
	{
		"y3owk1n/undo-glow.nvim",
		event = "VeryLazy",
		opts = {
			animation = { enabled = true, duration = 300, animation_type = "zoom", window_scoped = true },
			highlights = {
				undo = { hl_color = { bg = "#693232" } },   -- red
				redo = { hl_color = { bg = "#2F4640" } },   -- green
				yank = { hl_color = { bg = "#7A683A" } },   -- yellow
				paste = { hl_color = { bg = "#325B5B" } },  -- cyan
				search = { hl_color = { bg = "#5C475C" } }, -- purple
			},
			priority = 2048 * 3,
		},
		keys = {
			{ "u", function() require("undo-glow").undo() end, desc = "Undo (glow)" },
			{ "<C-r>", function() require("undo-glow").redo() end, desc = "Redo (glow)" },
			{ "p", function() require("undo-glow").paste_below() end, desc = "Paste below (glow)" },
			{ "P", function() require("undo-glow").paste_above() end, desc = "Paste above (glow)" },
			{ "N", function() require("undo-glow").search_prev({ animation = { animation_type = "strobe" } }) end, desc = "Search prev (glow)" },
			{ "*", function() require("undo-glow").search_star({ animation = { animation_type = "strobe" } }) end, desc = "Search word (glow)" },
			{ "#", function() require("undo-glow").search_hash({ animation = { animation_type = "strobe" } }) end, desc = "Search word back (glow)" },
			-- "n" keeps your own mapping (nzzv) from remap.lua
		},
		init = function()
			vim.api.nvim_create_autocmd("TextYankPost", {
				callback = function() require("undo-glow").yank() end,
			})
			vim.api.nvim_create_autocmd("CmdlineLeave", {
				callback = function()
					require("undo-glow").search_cmd({ animation = { animation_type = "fade" } })
				end,
			})
		end,
	},

	-- Smooth "smear" animation when the cursor jumps (works in any terminal)
	{
		"sphamba/smear-cursor.nvim",
		event = "VeryLazy",
		opts = {},
	},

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
