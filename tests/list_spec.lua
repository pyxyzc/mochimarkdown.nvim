-- SPDX-License-Identifier: GPL-3.0-only

local list = require("mochimarkdown.list")

local function keys(input)
	vim.api.nvim_feedkeys(vim.keycode(input), "mtx", false)
	return vim.api.nvim_buf_get_lines(0, 0, -1, false)
end

describe("Markdown lists", function()
	local buf
	before_each(function()
		buf = vim.api.nvim_create_buf(false, true)
		vim.api.nvim_set_current_buf(buf)
		vim.bo.filetype = "markdown"
		vim.bo.autoindent = true
		vim.keymap.set("i", "<CR>", "<Ignore><Plug>(test-enter)", { buffer = buf })
		vim.keymap.set("i", "<Plug>(test-enter)", function()
			return list.enter() or "<CR>"
		end, { buffer = buf, expr = true })
		vim.keymap.set("n", ",t", list.toggle_task, { buffer = buf })
	end)

	after_each(function()
		vim.api.nvim_buf_delete(buf, { force = true })
	end)

	it("continues nested ordered tasks and resets completed items", function()
		local original = { "- parent", "    08) [X] 已完成" }
		vim.api.nvim_buf_set_lines(buf, 0, -1, false, original)
		assert.are.same({
			"- parent",
			"    08) [X] 已完成",
			"    09) [ ] next",
			"    10) [ ] last",
		}, keys("GA<CR>next<CR>last<Esc>"))
		assert.are.same(original, keys("u"))
	end)

	it("leaves an empty task, then each quote, in one undo entry", function()
		local saved = vim.fn.getreg('"')
		vim.api.nvim_set_current_line("> > * [ ] todo")
		assert.are.same(
			{ "> > * [ ] todo", "> > text", "> outer", "end" },
			keys("A<CR><CR>text<CR><CR>outer<CR><CR>end<Esc>")
		)
		assert.equals(saved, vim.fn.getreg('"'))
		assert.are.same({ "> > * [ ] todo" }, keys("u"))
	end)

	it("splits at the cursor and preserves the rest of the item", function()
		vim.api.nvim_set_current_line("1. 甲乙")
		assert.are.same({ "1. 甲", "2. 乙" }, keys("$i<CR><Esc>"))
	end)

	it("handles uninterrupted input from an empty buffer", function()
		assert.are.same(
			{ "+ first", "+ second", "paragraph" },
			keys("i+ first<CR>second<CR><CR>paragraph<Esc>")
		)
	end)

	it("keeps plain text, rules and code blocks out of list continuation", function()
		for _, line in ipairs({ "text", "- - -", "1234567890. text" }) do
			vim.api.nvim_set_current_line(line)
			vim.api.nvim_win_set_cursor(0, { 1, #line - 1 })
			assert.is_nil(list.enter())
		end
		for _, lines in ipairs({
			{ "    - code" },
			{ "> ~~~lua", "> - code", "> ~~~" },
			{ "```", "- [x] code", "```" },
		}) do
			vim.api.nvim_buf_set_lines(buf, 0, -1, false, lines)
			local row = math.min(2, #lines)
			vim.api.nvim_win_set_cursor(0, { row, #lines[row] - 1 })
			assert.is_nil(list.enter())
			assert.are.same(lines, keys(",t"))
		end
	end)

	it("converts paragraphs and list items, keeping links and the cursor", function()
		vim.api.nvim_set_current_line("> 中文")
		assert.are.same({ "> - [ ] 中文" }, keys("$,t"))
		assert.equals(#"> - [ ] 中", vim.api.nvim_win_get_cursor(0)[2])
		assert.are.same({ "> - [x] 中文" }, keys(",t"))
		assert.are.same({ "> - [ ] 中文" }, keys(",t"))
		vim.api.nvim_set_current_line("2. [x](url)")
		assert.are.same({ "2. [ ] [x](url)" }, keys(",t"))
	end)
end)
