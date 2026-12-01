local wezterm = require("wezterm")
local utils = require("utils")

local M = {}

---@param root string
---@param max_depth integer
---@return string[]
local function find_repos(root, max_depth)
	local repos = {}
	local function walk(dir, rel, depth)
		if rel and #wezterm.glob(".git", dir) > 0 then
			return table.insert(repos, rel)
		elseif depth == max_depth then
			return
		end
		local ok, entries = pcall(wezterm.read_dir, dir)
		for _, entry in ipairs(ok and entries or {}) do
			local name = entry:match("[^/\\]+$")
			if not name:find("^%.") then
				walk(entry, rel and rel .. "/" .. name or name, depth + 1)
			end
		end
	end
	walk(root, nil, 0)
	table.sort(repos)
	return repos
end

---@param window table
---@param pane table
---@param root string
---@param rel string
local function open(window, pane, root, rel)
	local repo = root:gsub("/$", "") .. "/" .. rel
	local process = (pane:get_foreground_process_name() or ""):match("[^/\\]*$")
	local cmd = ({ bash = "cd '%s' && nvim\r", ["pwsh.exe"] = "cd '%s'; nvim\r" })[process]
	local tab = pane:tab()
	if cmd then
		pane:send_text(cmd:format(repo))
	else
		local new_pane
		tab, new_pane = window:mux_window():spawn_tab({ domain = "CurrentPaneDomain", cwd = repo })
		new_pane:send_text("nvim\r")
	end
	local max = window:effective_config().tab_max_width - 6
	tab:set_title(#rel > max and "…" .. rel:sub(#rel - max + 2) or rel)
	wezterm.GLOBAL["repo_tab_" .. tab:tab_id()] = root
end

---@param opts? {max_depth?: integer}
function M.open_action(opts)
	local max_depth = (opts or {}).max_depth or 2
	return wezterm.action_callback(function(window, pane)
		local root = wezterm.GLOBAL["repo_tab_" .. pane:tab():tab_id()] or utils.pane_cwd(pane)
		if not root then
			return
		end
		local choices = {}
		for _, rel in ipairs(find_repos(root, max_depth)) do
			table.insert(choices, { id = rel, label = rel })
		end
		window:perform_action(
			wezterm.action.InputSelector({
				title = "Open repo in " .. root,
				choices = choices,
				fuzzy = true,
				action = wezterm.action_callback(function(win, p, rel)
					if rel then
						open(win, p, root, rel)
					end
				end),
			}),
			pane
		)
	end)
end

return M
