-- SPDX-License-Identifier: GPL-3.0-only

local M = {}

local WINDOW_GROUPS = {
	Visual = "MarkdownVisual",
	WinSeparator = "MarkdownWinSeparator",
}

local function set_window(markdown)
	local groups = vim.opt_local.winhighlight:get()
	if markdown then
		vim.cmd("setlocal wrap linebreak breakindent foldcolumn=0")
	else
		vim.cmd("setlocal wrap< linebreak< breakindent< foldcolumn<")
	end
	local changed = false
	for group, name in pairs(WINDOW_GROUPS) do
		if markdown and not groups[group] then
			groups[group] = name
			changed = true
		elseif not markdown and groups[group] == name then
			groups[group] = nil
			changed = true
		end
	end
	if changed then
		vim.opt_local.winhighlight = groups
	end
end

function M.apply()
	set_window(true)
end

local function restore()
	set_window(false)
end

-- Reset every split before the next ftplugin sets its own window options.
-- The user may have provided both highlight groups, so do not rely on them here.
function M.reset()
	for _, win in ipairs(vim.fn.win_findbuf(vim.api.nvim_get_current_buf())) do
		vim.api.nvim_win_call(win, restore)
	end
end

function M.update(buf)
	for _, win in ipairs(vim.fn.win_findbuf(buf)) do
		vim.api.nvim_win_call(win, M.apply)
	end
end

local function defaults()
	for group, name in pairs(WINDOW_GROUPS) do
		vim.api.nvim_set_hl(0, name, { default = true, link = group })
	end
end

function M.setup()
	local group = vim.api.nvim_create_augroup("MochiMarkdownWindows", { clear = true })
	-- Keep selections visible if another colorscheme is loaded while reading a note.
	defaults()
	vim.api.nvim_create_autocmd("ColorScheme", { group = group, callback = defaults })
	vim.api.nvim_create_autocmd("BufWinEnter", {
		group = group,
		callback = function()
			-- A hidden buffer may have changed filetype in a different split.
			if vim.bo.filetype == "markdown" then
				M.apply()
			elseif vim.wo.winhighlight ~= "" then
				local groups = vim.opt_local.winhighlight:get()
				if
					groups.Visual == WINDOW_GROUPS.Visual
					or groups.WinSeparator == WINDOW_GROUPS.WinSeparator
				then
					restore()
				end
			end
		end,
	})
end

return M
