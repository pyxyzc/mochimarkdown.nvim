-- SPDX-License-Identifier: GPL-3.0-only

require("mochimarkdown").setup()

local function keys(input)
	vim.api.nvim_feedkeys(vim.keycode(input), "mtx", false)
	return vim.api.nvim_buf_get_lines(0, 0, -1, false)
end

describe("Markdown tables", function()
	local buf
	before_each(function()
		buf = vim.api.nvim_create_buf(false, true)
		vim.api.nvim_set_current_buf(buf)
		vim.bo.filetype = "markdown"
		vim.bo.autoindent = true
	end)

	after_each(function()
		vim.api.nvim_buf_delete(buf, { force = true })
	end)

	it("edits Chinese cells with escaped pipes, adds a row and moves back", function()
		assert.are.same(
			{
				"| 标签 | 备注 |",
				"| --- | --- |",
				"| 甲\\|乙 | 完整！ |",
				"| 下一项 |  |",
			},
			keys(
				"<leader>mt标签<Tab>备注<Tab>甲\\|乙<Tab>完整<Tab>下一项<S-Tab>！<Esc>"
			)
		)
	end)

	it("skips the delimiter when moving back to the header", function()
		assert.are.same({
			"| A | B2 |",
			"| --- | --- |",
			"| C |  |",
		}, keys("<leader>mtA<Tab>B<Tab>C<S-Tab>2<Esc>"))
	end)

	it("uses the count for every row and keeps surrounding prose separate", function()
		vim.api.nvim_buf_set_lines(buf, 0, -1, false, { "before", "", "after" })
		assert.are.same({
			"before",
			"",
			"| A | B | C |",
			"| --- | --- | --- |",
			"| D | E | F |",
			"| G |  |  |",
			"",
			"after",
		}, keys("2G3<leader>mtA<Tab>B<Tab>C<Tab>D<Tab>E<Tab>F<Tab>G<Esc>"))
	end)

	it("appends the first data row after a header-only table", function()
		local header = { "| A | B |", "| --- | --- |" }
		vim.api.nvim_buf_set_lines(buf, 0, -1, false, header)
		assert.are.same({ header[1], header[2], "| C |  |" }, keys("A<Tab>C<Esc>"))
	end)

	it("keeps indentation and blockquotes when appending a new row", function()
		for _, prefix in ipairs({ "  ", "> " }) do
			local lines = {
				prefix .. "| A | B |",
				prefix .. "| --- | --- |",
				prefix .. "| C | D |",
			}
			vim.api.nvim_buf_set_lines(buf, 0, -1, false, lines)
			lines[4] = prefix .. "| E |  |"
			assert.are.same(lines, keys("GA<Tab>E<Esc>"))
		end
	end)

	it("passes Tab through in prose and fenced examples", function()
		vim.bo.expandtab = false
		vim.bo.softtabstop = 0
		local lines = { "plain | text", "~~~", "| A | B |", "| --- | --- |", "~~~" }
		vim.api.nvim_buf_set_lines(buf, 0, -1, false, lines)
		lines[1], lines[3] = "plain | text\t", "| \tA | B |"
		assert.are.same(lines, keys("A<Tab><Esc>3G02li<S-Tab><Esc>"))
	end)
end)
