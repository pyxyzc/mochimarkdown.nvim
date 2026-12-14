-- SPDX-License-Identifier: GPL-3.0-only

local M = {}

function M.wrap_selection()
	if not vim.bo.modifiable then
		vim.notify("Markdown: buffer is not modifiable", vim.log.levels.WARN)
		return
	end
	local anchor, cursor = vim.fn.line("v"), vim.fn.line(".")
	local first, last = math.min(anchor, cursor) - 1, math.max(anchor, cursor)
	local lines = vim.api.nvim_buf_get_lines(0, first, last, true)
	-- A closing fence in the selected example must not terminate this one.
	local width = 3
	for _, line in ipairs(lines) do
		local run = line:match("^%s*(`+)")
		if run then
			width = math.max(width, #run + 1)
		end
	end
	local fence = ("`"):rep(width)
	table.insert(lines, 1, fence)
	table.insert(lines, fence)
	vim.cmd.normal({ args = { "\27" }, bang = true })
	vim.api.nvim_buf_set_lines(0, first, last, true, lines)
	vim.api.nvim_win_set_cursor(0, { first + 1, 0 })
	vim.cmd.startinsert({ bang = true })
end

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
