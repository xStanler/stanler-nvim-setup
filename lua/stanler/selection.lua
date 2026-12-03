-- Which plugins to load.
--
-- Every file in lua/stanler/plugins/ is one plugin group. A file whose first line is
--   -- Plugin: <Label> | <description>
-- is optional: the installer shows it in a checklist and writes your choices to
-- plugins.conf in the config folder (one "name = on" / "name = off" per line;
-- the file is yours, git ignores it). Files without that line are always loaded.
--
-- No plugins.conf (a plain git clone): everything is loaded.
-- A group that isn't in plugins.conf yet (it came with a git pull) stays off until
-- you add it: run the installer with -update, or add "name = on" to plugins.conf.
--
-- Groups that are off stay in the spec with enabled = false, so lazy.nvim keeps them
-- in lazy-lock.json and the tracked lockfile doesn't change with your selection.

local M = {}

local config = vim.fn.stdpath("config")
M.conf_path = config .. "/plugins.conf"

local function label_of(path)
	local f = io.open(path, "r")
	if not f then return nil end
	local line = f:read("*l") or ""
	f:close()
	return line:match("^%-%-%s*Plugin:%s*(.-)%s*|")
end

local function read_conf()
	local f = io.open(M.conf_path, "r")
	if not f then return nil end
	local choices = {}
	for line in f:lines() do
		local name, state = line:match("^%s*([%w_%-%.]+)%s*=%s*(%a+)")
		if name then choices[name] = state:lower() == "on" end
	end
	f:close()
	return choices
end

-- "owner/repo" or { "owner/repo", name = ... } -> lazy.nvim's plugin name
local function plugin_name(spec)
	if type(spec) == "string" then spec = { spec } end
	if spec.name then return spec.name end
	local src = spec[1] or spec.url or spec.dir
	return src and (src:gsub("%.git$", ""):match("[^/\\]+$"))
end

local function collect_names(specs, into)
	for _, spec in ipairs(specs) do
		local name = plugin_name(spec)
		if name then into[name] = true end
		if type(spec) == "table" and spec.dependencies then
			collect_names(type(spec.dependencies) == "table" and spec.dependencies or { spec.dependencies }, into)
		end
	end
end

function M.spec()
	local choices = read_conf()
	local groups, new = {}, {}

	for _, path in ipairs(vim.fn.glob(config .. "/lua/stanler/plugins/*.lua", false, true)) do
		local name = vim.fn.fnamemodify(path, ":t:r")
		local label = label_of(path)
		local on = true
		if label and choices then
			on = choices[name] == true
			if choices[name] == nil then table.insert(new, label) end
		end
		table.insert(groups, { specs = require("stanler.plugins." .. name), on = on })
	end

	-- Plugins an enabled group needs (snacks.nvim for both image preview and Claude Code)
	-- must not be switched off by another group that is off.
	local needed = {}
	for _, g in ipairs(groups) do
		if g.on then collect_names(g.specs, needed) end
	end

	local spec = {}
	for _, g in ipairs(groups) do
		for _, s in ipairs(g.specs) do
			if g.on then
				table.insert(spec, s)
			elseif not needed[plugin_name(s)] then
				s = type(s) == "string" and { s } or s
				s.enabled = false
				table.insert(spec, s)
				-- its dependencies too, or lazy.nvim drops them from lazy-lock.json
				local deps = s.dependencies
				deps = type(deps) == "string" and { deps } or deps or {}
				for _, d in ipairs(deps) do
					local src = type(d) == "string" and d or d[1]
					if src and not needed[plugin_name(d)] then
						table.insert(spec, { src, enabled = false })
					end
				end
			end
		end
	end

	if #new > 0 then
		vim.api.nvim_create_autocmd("UIEnter", {
			once = true,
			callback = function()
				vim.schedule(function()
					vim.notify(
						"New plugins available: " .. table.concat(new, ", ")
							.. ".\nRun the installer with -update to add them (or set them in plugins.conf).",
						vim.log.levels.INFO
					)
				end)
			end,
		})
	end

	return spec
end

return M
