-- Plugin: LaTeX | vimtex: compile on save, live PDF preview, jump between source and PDF
-- LaTeX: vimtex compiles and opens a PDF viewer that refreshes on every build.
--   \ll  start/stop compiling     \lv  jump to cursor position in PDF
--   \le  show errors              \lc  clean aux files
-- Jumping back (PDF -> Neovim) moves the cursor to that line of the .tex file:
--   SumatraPDF: double-click    zathura: Ctrl+click    Skim: Cmd+Shift+click
-- Uses latexmk (TeX Live / MiKTeX) when installed: recompiles on every save.
-- Otherwise falls back to tectonic (single binary, installed by mise): compiles on save.

local function viewer()
	if vim.fn.has("win32") == 1 then
		local sumatra = "SumatraPDF"
		if vim.fn.executable(sumatra) == 0 then
			sumatra = vim.fn.expand("$LOCALAPPDATA") .. "/SumatraPDF/SumatraPDF.exe"
		end
		vim.g.vimtex_view_method = "general"
		vim.g.vimtex_view_general_viewer = sumatra
		-- -forward-search: \lv jumps from Neovim to the PDF
		-- -inverse-search: double-click in the PDF jumps back to Neovim
		vim.g.vimtex_view_general_options = "-reuse-instance -forward-search @tex @line @pdf"
			.. [[ -inverse-search "nvim --headless -c \"VimtexInverseSearch %l '%f'\""]]
	elseif vim.fn.has("mac") == 1 then
		vim.g.vimtex_view_method = "skim"
		vim.g.vimtex_view_skim_sync = 1
		vim.g.vimtex_view_skim_activate = 1
	else
		vim.g.vimtex_view_method = "zathura"
	end
end

return {
	{
		"lervag/vimtex",
		lazy = false, -- vimtex must not be lazy-loaded
		init = function()
			viewer()

			if vim.fn.executable("latexmk") == 1 then
				vim.g.vimtex_compiler_method = "latexmk" -- continuous mode, rebuilds on save
			else
				vim.g.vimtex_compiler_method = "tectonic"
				-- tectonic has no watch mode in vimtex: rebuild on every save instead
				vim.api.nvim_create_autocmd("BufWritePost", {
					pattern = "*.tex",
					callback = function() vim.cmd("silent! VimtexCompileSS") end,
				})
			end

			vim.g.vimtex_quickfix_open_on_warning = 0
		end,
	},
}
