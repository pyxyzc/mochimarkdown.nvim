-- SPDX-License-Identifier: GPL-3.0-only

local M = {}

local block = require("mochimarkdown.block")

local function prefixes(line)
	local indent = line:match("^[%s>]*")
	local start = #indent + 1
	local marker = line:match("^[*+%-]%s+", start) or ""
	local digits = line:match("^%d+", start)
	-- CommonMark allows up to nine digits in an ordered list marker.
	if digits and #digits <= 9 then
		marker = line:match("^%d+[.)]%s+", start) or ""
	end
	local task
	if marker ~= "" then
		start = start + #marker
		task = line:match("^%[[ xX]%]%s+", start) or line:match("^%[[ xX]%]$", start)
	end
	return indent, marker, task or ""
end

-- Return key notation for an insert-mode expression mapping, or defer to normal CR.
function M.enter()
	local line = vim.api.nvim_get_current_line()
	local indent, marker, task = prefixes(line)
	if marker == "" and not indent:find(">") then
		return
	end

	local row, col = unpack(vim.api.nvim_win_get_cursor(0))
	local content = #indent + #marker + #task
	if col < content or block.is_literal(row - 1, #indent) then
		return
	end

	if content == #line then
		-- Leave one level at a time: a quoted list becomes an empty quote.
		local outer = marker ~= "" and indent or indent:gsub(">%s*$", "")
		local quote = outer:match("^[%s>]*> ?") or ""
		-- Run after expression evaluation, keeping one insertion and its undo entry.
		return '<Cmd>call setline(".", "")<CR>' .. quote:gsub("\t", "<C-V><Tab>")
	end

	marker = marker:gsub("^%d+", function(number)
		return ("%0" .. #number .. "d"):format(tonumber(number) + 1)
	end)
	local prefix = indent .. marker .. task:gsub("[xX]", " ")
	-- 0 CTRL-D removes autoindent even when it is zero, without joining lines.
	return "<CR>0<C-D>" .. prefix:gsub("\t", "<C-V><Tab>")
end

-- At the start of an item, Tab changes its nesting instead of padding its text.
function M.tab(step)
	local indent, marker, task = prefixes(vim.api.nvim_get_current_line())
	local row, col = unpack(vim.api.nvim_win_get_cursor(0))
	if marker == "" or col ~= #indent + #marker + #task or indent:find(">") then
		return
	end
	local node = block.at(row - 1, #indent)
	while node and node:type() ~= "list_item" do
		node = node:parent()
	end
	if node then
		-- Indenting the first item without a parent would create a code block.
		if step > 0 then
			return node:prev_named_sibling() and "<C-T>" or ""
		end
		return "<C-D>"
	end
end

function M.toggle_task()
	if not vim.bo.modifiable then
		vim.notify("Markdown: buffer is not modifiable", vim.log.levels.WARN)
		return
	end

	local row = vim.api.nvim_win_get_cursor(0)[1] - 1
	local indent, marker, task = prefixes(vim.api.nvim_get_current_line())
	if block.is_literal(row, #indent) then
		return
	end

	local col = #indent + #marker
	if task ~= "" then
		local state = task:sub(2, 2) == " " and "x" or " "
		vim.api.nvim_buf_set_text(0, row, col + 1, row, col + 2, { state })
	else
		local prefix = marker == "" and "- [ ] " or "[ ] "
		vim.api.nvim_buf_set_text(0, row, col, row, col, { prefix })
	end
end

return M
