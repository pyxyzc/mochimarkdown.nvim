-- SPDX-License-Identifier: GPL-3.0-only

local M = {}
local api = vim.api
local ns = api.nvim_create_namespace("MarkdownImages")
local encoder = require("mochimarkdown.image_encoder")
local links = require("mochimarkdown.image_links")
local current, painted
local scheduled, repaint = false, false

function M.backend()
	local ui = api.nvim_list_uis()[1]
	if not ui or vim.fn.executable("chafa") == 0 then
		return
	end
	if
		ui.stdout_tty
		and vim.env.WT_SESSION
		and not vim.env.TMUX
		and not vim.env.ALACRITTY_WINDOW_ID
		and vim.env.TERM_PROGRAM ~= "vscode"
		and vim.g.markdown_image_backend ~= "symbols"
	then
		return "sixel"
	end
	return "symbols"
end

local function erase()
	if painted then
		-- A normal redraw may leave pixels on cells that are still blank.
		painted = nil
		vim.cmd.mode()
	end
end

local function clear()
	if current and api.nvim_buf_is_valid(current.buf) then
		api.nvim_buf_clear_namespace(current.buf, ns, 0, -1)
	end
	current = nil
	erase()
end

-- Do not draw over the completion menu, a picker, or another floating window.
local function covered(win, row, col, h, w)
	if vim.fn.pumvisible() == 1 then
		return true
	end
	local z = api.nvim_win_get_config(win).zindex or 0
	for _, other in ipairs(api.nvim_tabpage_list_wins(0)) do
		local config = api.nvim_win_get_config(other)
		if other ~= win and (config.zindex or 0) >= math.max(1, z) then
			local r, c = unpack(api.nvim_win_get_position(other))
			if
				r < row + h
				and r + config.height + 2 >= row
				and c < col + w
				and c + config.width + 2 >= col
			then
				return true
			end
		end
	end
	return false
end

local function paint(win, info)
	vim.cmd.redraw()
	local col = info.wincol + info.textoff
	local bottom = math.min(info.winrow + info.height - 1, vim.o.lines - 1)
	local regions, positions = {}, {}
	for _, item in ipairs(current.items) do
		local lnum, image = item.row + 1, item.image
		local line = vim.fn.getline(lnum)
		local last = vim.fn.screenpos(win, lnum, math.max(1, #line)).row
		local row = last + 1 + item.offset
		local height = math.min(#image.lines, bottom - row + 1)
		-- The rail is part of the virtual lines. Check both ends before writing
		-- outside the Neovim grid, including when folding or wrapping changed.
		if
			last > 0
			and height > 0
			and vim.fn.screenstring(row, col) == "▏"
			and vim.fn.screenstring(row + height - 1, col) == "▏"
			and not covered(win, row, col, height, image.width + 2)
		then
			local cursor = ("\27[%d;%dH"):format(row, col + 2)
			regions[#regions + 1] = { cursor = cursor, image = image, height = height }
			positions[#positions + 1] = cursor .. tostring(image) .. ":" .. height
		end
	end
	local signature = table.concat(positions)
	if signature ~= painted then
		erase()
	elseif not repaint then
		return
	end
	local output = {}
	for _, region in ipairs(regions) do
		local data = encoder.visible_data(region.image, region.height)
		if data then
			output[#output + 1] = region.cursor
			output[#output + 1] = data
		end
	end
	if #output > 0 then
		-- Save and restore the real terminal cursor, even while typing alt text.
		api.nvim_ui_send("\0277" .. table.concat(output) .. "\0278")
		painted = signature
	end
	repaint = false
end

local function reserve(buf, items)
	if current and current.buf == buf and #items == #current.items then
		local same = true
		for i, item in ipairs(items) do
			local old = current.items[i]
			-- Editing the caption need not clear the terminal or resend its image.
			local pos =
				api.nvim_buf_get_extmark_by_id(buf, ns, current.marks[old.row], {})
			if old.image ~= item.image or old.row ~= item.row or pos[1] ~= item.row then
				same = false
				break
			end
		end
		if same then
			return
		end
	end
	clear()
	local rows, marks = {}, {}
	for _, item in ipairs(items) do
		local lines = rows[item.row] or {}
		item.offset = #lines
		vim.list_extend(lines, item.image.lines)
		rows[item.row] = lines
	end
	for row, lines in pairs(rows) do
		marks[row] = api.nvim_buf_set_extmark(buf, ns, row, 0, {
			virt_lines = lines,
			right_gravity = false,
		})
	end
	current = { buf = buf, items = items, marks = marks }
end

local function update()
	scheduled = false
	local buf, win = api.nvim_get_current_buf(), api.nvim_get_current_win()
	if
		vim.bo.filetype ~= "markdown"
		or vim.bo.buftype ~= ""
		or not vim.b.markdown_rendered
		or vim.b.markdown_images_disabled
		or vim.wo.diff
		or #api.nvim_list_uis() == 0
	then
		return clear()
	end
	local info = vim.fn.getwininfo(win)[1]
	local first = info.topline - 1
	local last = math.min(first + info.height, api.nvim_buf_line_count(buf))
	local images = links.find(buf, first, last)
	if #images == 0 then
		return clear()
	end
	local cols = math.min(88, info.width - info.textoff - 3)
	local rows = math.min(16, math.floor((info.height - 3) / 2))
	local kind = M.backend()
	if not kind or cols < 6 or rows < 2 then
		return clear()
	end
	local items = {}
	-- Limit attempts too. Many broken images must not churn the thumbnail cache.
	for index, link in ipairs(images) do
		if index > 6 then
			break
		end
		if vim.fn.foldclosed(link.row + 1) == -1 then
			local image = encoder.get(link.path, kind, cols, rows, M.request)
			if image then
				items[#items + 1] = { row = link.row, image = image }
			end
		end
	end
	if #items == 0 then
		return clear()
	end
	reserve(buf, items)
	-- Make room only on first entering an image line (including after paste).
	-- Respect subsequent manual scrolling and leave visual selections alone.
	local row = vim.fn.line(".") - 1
	local mode = vim.fn.mode()
	if current.focus ~= row and (mode == "i" or mode == "n") then
		current.focus = row
		for _, item in ipairs(current.items) do
			if item.row == row then
				local last =
					vim.fn.screenpos(win, row + 1, #vim.fn.getline(row + 1)).row
				if
					math.max(last - info.winrow + 1, vim.fn.winline())
						+ #item.image.lines
					> info.height
				then
					vim.cmd.normal({ args = { "zz" }, bang = true })
				end
				break
			end
		end
	end
	if kind == "sixel" then
		paint(win, info)
	end
end

function M.request()
	if not scheduled then
		scheduled = true
		vim.defer_fn(update, 65)
	end
end

function M.render(buf, enabled)
	vim.b[buf].markdown_rendered = enabled
	if buf == api.nvim_get_current_buf() then
		M.request()
	end
end

function M.toggle()
	vim.b.markdown_images_disabled = not vim.b.markdown_images_disabled
	local kind = M.backend()
	local message = vim.b.markdown_images_disabled and "hidden"
		or kind
		or "Chafa unavailable"
	vim.notify("Markdown images: " .. message, vim.log.levels.INFO)
	M.request()
end

api.nvim_create_autocmd({
	"BufEnter",
	"WinEnter",
	"WinClosed",
	"FocusGained",
	"VimResized",
	"FileType",
	"ColorScheme",
}, {
	group = api.nvim_create_augroup("MarkdownImages", { clear = true }),
	callback = function()
		if current or vim.b.markdown_rendered then
			repaint = true
			M.request()
		end
	end,
})

return M
