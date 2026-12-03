-- Plugin: Claude Code | Claude Code in a side panel, edits shown as diffs (needs the claude CLI)
return {
	-- Claude Code inside Neovim, in a side panel on the right.
	-- Connects as an IDE: sees your selection/buffers, proposes edits as diffs.
	{
		"coder/claudecode.nvim",
		dependencies = { "folke/snacks.nvim" },
		opts = {
			terminal = {
				provider = "snacks",
				split_side = "right", -- or "left"
				split_width_percentage = 0.35,
				snacks_win_opts = {
					-- Close the panel straight from inside it, no need to leave terminal mode first.
					-- These only apply in Claude's window. <leader>ac / <C-,> reopen it.
					keys = {
						claude_hide = { "<C-,>", function(self) self:hide() end, mode = "t", desc = "Hide Claude" },
						claude_hide_q = { "<C-q>", function(self) self:hide() end, mode = { "t", "n" }, desc = "Hide Claude" },
					},
				},
			},
			diff_opts = {
				layout = "vertical", -- or "unified" for a VS Code-style inline diff
				open_in_new_tab = false,
			},
		},
		keys = {
			{ "<leader>a", nil, desc = "AI/Claude" },
			{ "<leader>ac", "<cmd>ClaudeCode<cr>", desc = "Toggle Claude" },
			{ "<C-,>", "<cmd>ClaudeCode<cr>", desc = "Toggle Claude" },
			{ "<leader>af", "<cmd>ClaudeCodeFocus<cr>", desc = "Focus Claude" },
			{ "<leader>ar", "<cmd>ClaudeCode --resume<cr>", desc = "Resume Claude session" },
			{ "<leader>aC", "<cmd>ClaudeCode --continue<cr>", desc = "Continue last Claude session" },
			{ "<leader>ab", "<cmd>ClaudeCodeAdd %<cr>", desc = "Add current buffer" },
			{ "<leader>as", "<cmd>ClaudeCodeSend<cr>", mode = "v", desc = "Send selection" },
			{ "<leader>aa", "<cmd>ClaudeCodeDiffAccept<cr>", desc = "Accept diff" },
			{ "<leader>ad", "<cmd>ClaudeCodeDiffDeny<cr>", desc = "Deny diff" },
		},
	},
}
