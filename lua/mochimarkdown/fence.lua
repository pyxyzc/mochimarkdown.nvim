-- SPDX-License-Identifier: GPL-3.0-only

local M = {}

function M.insert()
	if not vim.bo.modifiable then
		vim.notify("Markdown: buffer is not modifiable", vim.log.levels.WARN)
		return
	end

	local row = vim.api.nvim_win_get_cursor(0)[1]
	local line = vim.api.nvim_get_current_line()
	local indent = line:match("^[ \t]*")
	-- A top-level fence may be preceded by up to three spaces.
	if #indent > 3 or indent:find("\t", 1, true) then
		indent = ""
	end

	local start_row = line:find("%S") and row or row - 1
	local fence = indent .. "```"
	vim.api.nvim_buf_set_lines(0, start_row, row, true, { fence, indent, fence })
	vim.api.nvim_win_set_cursor(0, { start_row + 2, 0 })
	vim.cmd.startinsert({ bang = true })
end

return M
