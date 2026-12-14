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

local function target(marker)
	if not vim.bo.modifiable then
		vim.notify("Markdown: buffer is not modifiable", vim.log.levels.WARN)
		return
	end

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

	-- getregionpos sorts reversed selections and includes the last UTF-8 byte.
	local first, last = region[1][3], region[2][3]
	local raw = line:sub(first, last)
	local start = raw:find("%S")
	if start then
		return first + start - 2, vim.trim(raw), mode ~= "n"
	end
end

local function marked(left, right, marker)
	if marker == "*" then
		-- Italic toggles independently of bold in **text** and ***text***.
		return #left:match("%**$") % 2 == 1 and #right:match("^%**") % 2 == 1
	end
	return vim.endswith(left, marker) and vim.startswith(right, marker)
end

function M.toggle(marker)
	local row, col = unpack(vim.api.nvim_win_get_cursor(0))
	local first, text, visual = target(marker)
	if not first then
		return
	end
	local line = vim.api.nvim_get_current_line()
	local last = first + #text
	local wrap = ""
	if marked(line:sub(1, first), line:sub(last + 1), marker) then
		first, last = first - #marker, last + #marker
		col = col - #marker
	elseif #text > 2 * #marker and marked(text, text, marker) then
		text = text:sub(#marker + 1, -#marker - 1)
	else
		wrap = marker
		col = col + #marker
	end
	local replacement = wrap .. text .. wrap
	vim.api.nvim_buf_set_text(0, row - 1, first, row - 1, last, { replacement })
	local start = first + #wrap
	local tail = vim.fn.byteidx(text, vim.fn.strchars(text, 1) - 1)
	if not visual then
		vim.api.nvim_win_set_cursor(
			0,
			{ row, math.max(start, math.min(start + tail, col)) }
		)
		return
	end

	-- Keep the contents selected for another style or an immediate toggle.
	vim.api.nvim_win_set_cursor(0, { row, start })
	vim.cmd.normal({ args = { "v" }, bang = true })
	local offset = vim.o.selection == "exclusive" and #text or tail
	vim.api.nvim_win_set_cursor(0, { row, start + offset })
end

function M.link()
	local first, text = target()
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
