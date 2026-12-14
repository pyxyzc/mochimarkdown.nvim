-- SPDX-License-Identifier: GPL-3.0-only

local M = {}
local block = require("mochimarkdown.block")

local function empty_row(columns)
	return "|" .. ("  |"):rep(columns)
end

function M.insert()
	if not vim.bo.modifiable then
		return
	end
	local columns = vim.v.count > 0 and vim.v.count or 2
	if columns > 64 then
		vim.notify("Markdown: use 1–64 columns", vim.log.levels.WARN)
		return
	end
	local row = vim.fn.line(".")
	local first = vim.api.nvim_get_current_line():find("%S") and row or row - 1
	local lines = {
		empty_row(columns),
		"|" .. (" --- |"):rep(columns),
		empty_row(columns),
	}
	-- Separate the header from preceding paragraphs and lists.
	if first > 0 and vim.fn.getline(first):find("%S") then
		table.insert(lines, 1, "")
	end
	local header = first + #lines - 2
	if vim.fn.getline(row + 1):find("%S") then
		table.insert(lines, "")
	end
	vim.api.nvim_buf_set_lines(0, first, row, true, lines)
	vim.api.nvim_win_set_cursor(0, { header, 2 })
	vim.cmd.startinsert()
end

local function adjacent_row(row, step)
	local sibling = step > 0 and row.next_named_sibling or row.prev_named_sibling
	local node = sibling(row)
	while
		node
		and (
			node:type() == "pipe_table_delimiter_row"
			or node:type() == "block_continuation"
		)
	do
		node = sibling(node)
	end
	-- The grammar can absorb an unseparated paragraph as a one-cell row.
	if node and vim.fn.getline(node:start() + 1):find("|", 1, true) then
		return node
	end
end

local function cursor(row, col)
	return ("<Cmd>call cursor(%d, %d)<CR>"):format(row, col)
end

local function append_row(row)
	local header = row:parent():named_child(0)
	local after = row:start() + (row == header and 2 or 1)
	local prefix = vim.fn.getline(after):match("^[ \t>]*")
	local lines = { prefix .. empty_row(header:named_child_count()) }
	if vim.fn.getline(after + 1):find("%S") then
		table.insert(lines, "")
	end
	return ("<Cmd>call append(%d, %s)<CR>"):format(after, vim.fn.string(lines))
		.. cursor(after + 1, #prefix + 3)
end

local function current_row()
	local pipe = vim.api.nvim_get_current_line():find("|", 1, true)
	if not pipe then
		return
	end
	local row = vim.fn.line(".") - 1
	local node = block.at(row, pipe - 1)
	while node do
		if node:type() == "pipe_table_header" or node:type() == "pipe_table_row" then
			return node
		end
		node = node:parent()
	end
end

-- Use the parser's cells so escaped pipes and multibyte text keep their positions.
-- Return keys instead of changing the buffer during expression evaluation.
function M.tab(step)
	local row = current_row()
	if not row or row:has_error() then
		return
	end
	local col = vim.fn.col(".") - 1
	local index = 0
	while index + 1 < row:named_child_count() do
		local _, boundary = row:named_child(index):end_()
		if col <= boundary then
			break
		end
		index = index + 1
	end
	local target = index + step >= 0 and row:named_child(index + step)
	if not target then
		local other = adjacent_row(row, step)
		if not other then
			return step > 0 and append_row(row) or ""
		end
		target = other:named_child(step > 0 and 0 or other:named_child_count() - 1)
	end
	if target and target:type() == "pipe_table_cell" then
		local line, start = target:start()
		local text = vim.treesitter.get_node_text(target, 0)
		local offset = text:match("^.*%S()") or math.floor(#text / 2) + 1
		return cursor(line + 1, start + offset)
	end
end

return M
