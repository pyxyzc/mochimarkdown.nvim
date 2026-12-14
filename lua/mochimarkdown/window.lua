-- SPDX-License-Identifier: GPL-3.0-only

local M = {}

local function set_window(markdown)
	if markdown then
		vim.cmd("setlocal wrap linebreak breakindent foldcolumn=0")
	else
		vim.cmd("setlocal wrap< linebreak< breakindent< foldcolumn<")
	end
end

function M.apply()
	set_window(true)
end

local function restore()
	set_window(false)
end

-- Reset every split before the next ftplugin sets its own window options.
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

function M.setup()
	local group = vim.api.nvim_create_augroup("MochiMarkdownWindows", { clear = true })
	vim.api.nvim_create_autocmd("BufWinEnter", {
		group = group,
		callback = function()
			if vim.bo.filetype == "markdown" then
				M.apply()
			end
		end,
	})
end

return M
