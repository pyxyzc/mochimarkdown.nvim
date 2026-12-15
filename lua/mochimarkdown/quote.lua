-- SPDX-License-Identifier: GPL-3.0-only

local M = {}

local QUOTE_PREFIX = "^( ? ? ?)>[ \t]?"

function M.toggle_selection()
	local mode = vim.fn.mode()
	if mode ~= "v" and mode ~= "V" and mode ~= "\22" then
		return
	end
	if not vim.bo.modifiable then
		vim.notify("Markdown: buffer is not modifiable", vim.log.levels.WARN)
		return
	end

	local anchor = vim.fn.line("v")
	local cursor = vim.fn.line(".")
	local first = math.min(anchor, cursor) - 1
	local last = math.max(anchor, cursor)
	local lines = vim.api.nvim_buf_get_lines(0, first, last, true)

	-- Blank separators can stay outside quotes that are already marked.
	local remove_quote = false
	for _, line in ipairs(lines) do
		if line:match(QUOTE_PREFIX) then
			remove_quote = true
		elseif line:find("%S") then
			remove_quote = false
			break
		end
	end

	for index, line in ipairs(lines) do
		if remove_quote then
			lines[index] = line:gsub(QUOTE_PREFIX, "%1")
		else
			lines[index] = line == "" and ">" or "> " .. line
		end
	end

	vim.api.nvim_buf_set_lines(0, first, last, true, lines)
	vim.cmd.normal({ args = { "\27" }, bang = true })
end

return M
