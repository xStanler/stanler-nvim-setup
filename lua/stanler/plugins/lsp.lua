-- Plugin: Language servers | LSP (C/C++, Python, Java, JS/TS, LaTeX) via Mason, plus autocomplete
-- Language servers: Mason downloads them, Neovim's built-in LSP runs them.
-- Same keymaps as the old coc.nvim setup.

-- Runs only when this plugin group is enabled (from mason-lspconfig's init)
local function setup()
	-- Neovim 0.11+ ships default gr* maps (grr, grn, gra, gri, grt, grx); they make
	-- our plain "gr" wait for a second key, so remove them.
	for _, lhs in ipairs({ "grr", "grn", "gri", "grt", "grx" }) do
		pcall(vim.keymap.del, "n", lhs)
	end
	pcall(vim.keymap.del, { "n", "x" }, "gra")

	-- jdtls needs Java 25+. Use mise's Java even if an older one comes first on PATH.
	if vim.fn.executable("mise") == 1 then
		local java_home = vim.trim(vim.fn.system({ "mise", "where", "java" }))
		if vim.v.shell_error == 0 and java_home ~= "" then
			vim.lsp.config("jdtls", { cmd_env = { JAVA_HOME = java_home } })
		end
	end

	vim.api.nvim_create_autocmd("LspAttach", {
		callback = function(ev)
			local map = function(mode, lhs, rhs, desc)
				vim.keymap.set(mode, lhs, rhs, { buffer = ev.buf, silent = true, desc = desc })
			end
			local buf = vim.lsp.buf

			-- Diagnostics
			map("n", "[g", function() vim.diagnostic.jump({ count = -1, float = true }) end, "Prev diagnostic")
			map("n", "]g", function() vim.diagnostic.jump({ count = 1, float = true }) end, "Next diagnostic")

			-- Navigation
			map("n", "gd", buf.definition, "Go to definition")
			map("n", "gy", buf.type_definition, "Go to type definition")
			map("n", "gi", buf.implementation, "Go to implementation")
			map("n", "gr", buf.references, "References")
			map("n", "K", buf.hover, "Hover docs")

			-- Rename, code actions, format (whole file in normal mode, selection in visual)
			map("n", "<leader>rn", buf.rename, "Rename")
			map("n", "<leader>ca", buf.code_action, "Code action")
			map({ "n", "x" }, "<leader>f", function() buf.format({ async = true }) end, "Format")
		end,
	})
end

return {
	{ "mason-org/mason.nvim", opts = {} },

	-- Installs the servers below on first start and enables them automatically
	{
		"mason-org/mason-lspconfig.nvim",
		dependencies = { "mason-org/mason.nvim", "neovim/nvim-lspconfig" },
		init = setup,
		opts = {
			ensure_installed = {
				"clangd",  -- C / C++
				"pyright", -- Python (needs Node.js)
				"jdtls",   -- Java (needs JDK 25+)
				"ts_ls",   -- JavaScript / TypeScript (needs Node.js)
				"texlab",  -- LaTeX
			},
		},
	},

	-- Completion menu. <Tab>/<S-Tab> navigate, <CR> confirms, <C-space> opens.
	{
		"saghen/blink.cmp",
		version = "1.*", -- release tag ships a prebuilt binary, no Rust needed
		dependencies = { "rafamadriz/friendly-snippets" }, -- ready-made snippets for many languages
		opts = {
			-- sources: lsp (code), path (file names), snippets, buffer (words in open files)
			sources = { default = { "lsp", "path", "snippets", "buffer" } },
			keymap = {
				preset = "none",
				["<C-space>"] = { "show", "show_documentation", "hide_documentation" },
				["<Tab>"] = { "select_next", "snippet_forward", "fallback" },
				["<S-Tab>"] = { "select_prev", "snippet_backward", "fallback" },
				["<CR>"] = { "accept", "fallback" },
				["<C-e>"] = { "hide", "fallback" },
			},
			completion = {
				list = { selection = { preselect = false, auto_insert = true } },
				documentation = { auto_show = true },
			},
			signature = { enabled = true },
		},
	},
}
