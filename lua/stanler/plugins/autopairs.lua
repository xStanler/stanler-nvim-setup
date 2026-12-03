-- Plugin: Autopairs | close brackets and quotes automatically
return {
	-- Auto-close brackets/quotes (Lua replacement for auto-pairs; works with blink.cmp's <CR>)
	{ "windwp/nvim-autopairs", event = "InsertEnter", opts = {} },
}
