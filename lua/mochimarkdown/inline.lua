-- SPDX-License-Identifier: GPL-3.0-only

local M = {}

local STYLE = {
	["**"] = "strong_emphasis",
	["*"] = "emphasis",
	["~~"] = "strikethrough",
	["`"] = "code_span",
}

-- In normal mode a formatted phrase is one target, even on a hidden delimiter.
local function styled_text(marker, line)
	local parser = vim.treesitter.get_parser(0, "markdown")
	if not parser then
		return
	end
	local row, col = unpack(vim.api.nvim_win_get_cursor(0))
	parser:parse({ row - 1, 0, row, 0 })
	local node = parser:node_for_range(
		{ row - 1, col, row - 1, col + 1 },
		{ ignore_injections = false }
	)
	while node do
		if node:type() == STYLE[marker] then
			local top, first, bottom, last = node:range()
			if top == bottom and line:sub(first + 1, first + #marker) == marker then
				return first + #marker, line:sub(first + #marker + 1, last - #marker)
			end
		end
		node = node:parent()
	end
end

local function can_edit()
	if not vim.bo.modifiable then
		vim.notify("Markdown: buffer is not modifiable", vim.log.levels.WARN)
		return false
	end
	return true
end

-- getregionpos sorts reversed selections and includes the last UTF-8 byte.
local function selected_text(line, region, first, last)
	local left = math.max(first or 1, region[1][3])
	local right = math.min(last or #line, region[2][3])
	local raw = line:sub(left, right)
	local start = raw:find("%S")
	if start then
		return left + start - 2, vim.trim(raw)
	end
end

local function single_target(marker)
	local mode = vim.fn.mode()
	if mode == "\22" or vim.fn.line("v") ~= vim.fn.line(".") then
		vim.notify("Markdown: select text on one line", vim.log.levels.WARN)
		return
	end
	local line = vim.api.nvim_get_current_line()
	if mode == "n" then
		if marker and line:find(marker, 1, true) then
			local first, text = styled_text(marker, line)
			if first then
				return first, text
			end
		end
		local col = vim.fn.col(".")
		if not line:sub(col, col):find("[^%s*`~]") then
			return
		end
		-- Use Vim's word boundaries, including script changes in CJK prose.
		vim.cmd.normal({ args = { "viw" }, bang = true })
	end
	local region = vim.fn.getregionpos(vim.fn.getpos("v"), vim.fn.getpos("."), {
		type = vim.fn.mode(),
	})[1]
	vim.cmd.normal({ args = { "\27" }, bang = true })
	return selected_text(line, region)
end

local function marked(left, right, marker)
	if marker == "*" then
		-- Italic toggles independently of bold in **text** and ***text***.
		return #left:match("%**$") % 2 == 1 and #right:match("^%**") % 2 == 1
	end
	return vim.endswith(left, marker) and vim.startswith(right, marker)
end

local function wrapped(row, first, text, marker)
	if #text <= 2 * #marker or not marked(text, text, marker) then
		return false
	end
	-- In "**one** and **two**" the outer delimiters belong to separate spans.
	if text:sub(#marker + 1, -#marker - 1):find(marker, 1, true) then
		local parser = vim.treesitter.get_parser(0, "markdown")
		if parser then
			local range = { row, first, row, first + #text }
			parser:parse(range)
			local node = parser:node_for_range(range, { ignore_injections = false })
			return node and node:type() ~= "inline"
		end
	end
	return true
end

local function style_edit(row, line, first, text, marker)
	local last = first + #text
	local wrap = ""
	if marked(line:sub(1, first), line:sub(last + 1), marker) then
		first, last = first - #marker, last + #marker
	elseif wrapped(row, first, text, marker) then
		text = text:sub(#marker + 1, -#marker - 1)
	else
		wrap = marker
	end
	return {
		first = first,
		last = last,
		replacement = wrap .. text .. wrap,
		start = first + #wrap,
		text = text,
		remove = wrap == "",
	}
end

local function line_edit(node, row, line, region, marker)
	local top, left = node:start()
	local prefix = row == top and left or #line:match("^[%s>]*")
	local start = line:find("%S", prefix + 1)
	if not start then
		return
	end
	local text = vim.trim(line:sub(start))
	-- A task without a label is parsed as a paragraph containing just the checkbox.
	if
		row == top
		and text:match("^%[[ xX]%]$")
		and node:parent():parent():type() == "list_item"
	then
		return
	end
	if node:parent():type() == "atx_heading" then
		text = text:gsub("%s+#+$", "")
	end
	local first, selected = selected_text(line, region, start, start + #text - 1)
	if not first then
		return
	end

	-- A characterwise selection may start just after an opening delimiter or
	-- end just before a closing one. Only extend to a matching pair.
	local last = first + #selected
	if
		vim.endswith(line:sub(1, first), marker)
		and wrapped(row, first - #marker, marker .. selected, marker)
	then
		first, selected = first - #marker, marker .. selected
	elseif
		vim.startswith(line:sub(last + 1), marker)
		and wrapped(row, first, selected .. marker, marker)
	then
		selected = selected .. marker
	end
	return style_edit(row, line, first, selected, marker)
end

local function last_char(text)
	return vim.fn.byteidx(text, vim.fn.strchars(text, 1) - 1)
end

local function selection_end(start, text)
	local offset = vim.o.selection == "exclusive" and #text or last_char(text)
	return start + offset
end

local function set_selection(left, right)
	-- Neovim can store the two Visual marks in reverse order. Always set both.
	vim.api.nvim_buf_set_mark(0, "<", left[1], left[2], {})
	vim.api.nvim_buf_set_mark(0, ">", right[1], right[2], {})
end

local function toggle_lines(marker, cursor, mode)
	local regions = vim.fn.getregionpos(vim.fn.getpos("v"), vim.fn.getpos("."), {
		type = mode,
	})
	local first = regions[1][1][2] - 1
	local last = regions[#regions][2][2]
	local lines = vim.api.nvim_buf_get_lines(0, first, last, true)
	local parser = vim.treesitter.get_parser(0, "markdown")
	if not parser then
		return
	end
	local root = parser:parse({ first, 0, last, 0 })[1]:root()
	local query = vim.treesitter.query.parse("markdown", "(inline) @text")
	local edits, remove = {}, true
	-- Inline nodes exclude code blocks and the markers of headings, lists and quotes.
	for _, node in query:iter_captures(root, 0, first, last) do
		local top, _, bottom = node:range()
		for row = math.max(first, top), math.min(last - 1, bottom) do
			local index = row - first + 1
			local edit = line_edit(node, row, lines[index], regions[index], marker)
			if edit then
				edits[index] = edit
				remove = remove and edit.remove
			end
		end
	end

	-- Mixed selections gain the missing styles. Only unwrap a fully styled range.
	local cursor_edit
	for index, edit in pairs(edits) do
		if edit.remove == remove then
			local line = lines[index]
			lines[index] = line:sub(1, edit.first)
				.. edit.replacement
				.. line:sub(edit.last + 1)
			if first + index == cursor then
				cursor_edit = edit
			end
		end
	end
	if next(edits) then
		vim.api.nvim_buf_set_lines(0, first, last, true, lines)
	end
	-- Leave Visual after the replacement so gv remembers the full line range.
	vim.cmd.normal({ args = { "\27" }, bang = true })
	if mode == "v" and next(edits) then
		local left = vim.api.nvim_buf_get_mark(0, "<")
		local right = vim.api.nvim_buf_get_mark(0, ">")
		local opening, ending = edits[1], edits[#lines]
		if opening then
			left[2] = math.min(left[2], opening.first)
		end
		if ending and ending.remove == remove and right[1] == last then
			right[2] = selection_end(ending.first, ending.replacement)
		end
		set_selection(left, right)
	end
	return cursor_edit
end

function M.toggle(marker)
	if not can_edit() then
		return
	end
	local row, col = unpack(vim.api.nvim_win_get_cursor(0))
	local mode = vim.fn.mode()
	local multiline = mode == "v" and vim.fn.line("v") ~= row
	local edit
	if mode == "V" or multiline then
		edit = toggle_lines(marker, row, mode)
		if not edit then
			return
		end
	else
		local first, text = single_target(marker)
		if not first then
			return
		end
		edit = style_edit(row - 1, vim.api.nvim_get_current_line(), first, text, marker)
		vim.api.nvim_buf_set_text(
			0,
			row - 1,
			edit.first,
			row - 1,
			edit.last,
			{ edit.replacement }
		)
	end
	local start = edit.start
	local tail = last_char(edit.text)
	col = col + (edit.remove and -#marker or #marker)
	vim.api.nvim_win_set_cursor(
		0,
		{ row, math.max(start, math.min(start + tail, col)) }
	)

	if mode == "v" and not multiline then
		set_selection({ row, start }, { row, selection_end(start, edit.text) })
	end
end

function M.link()
	if not can_edit() then
		return
	end
	local first, text = single_target()
	if not first then
		return
	end
	local row = vim.fn.line(".")
	local link = "[" .. text .. "]()"
	vim.api.nvim_buf_set_text(0, row - 1, first, row - 1, first + #text, { link })
	vim.api.nvim_win_set_cursor(0, { row, first + #link - 1 })
	vim.cmd.startinsert()
end

return M
