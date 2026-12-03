-- Plugin: Undo glow | flash what undo, redo, paste, yank and search changed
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
}
