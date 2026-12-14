-- SPDX-License-Identifier: GPL-3.0-only

local M = {}

local LITERAL_BLOCKS = {
	fenced_code_block = true,
	indented_code_block = true,
	html_block = true,
	minus_metadata = true,
	plus_metadata = true,
	thematic_break = true,
}

function M.at(row, col)
	-- Parse the Markdown tree, ignoring injected languages inside fences.
	local parser = vim.treesitter.get_parser(0, "markdown")
	if parser then
		local root = parser:parse()[1]:root()
		-- A zero-width range at column zero may match the preceding block.
		return root:named_descendant_for_range(row, col, row, col + 1)
	end
end

function M.is_literal(row, col)
	local node = M.at(row, col)
	if not node then
		return true
	end
	while node do
		if LITERAL_BLOCKS[node:type()] then
			return true
		end
		node = node:parent()
	end
	return false
end

return M
