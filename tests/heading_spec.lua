-- SPDX-License-Identifier: GPL-3.0-only

require("mochimarkdown").setup()

local function keys(input)
	vim.api.nvim_feedkeys(vim.keycode(input), "mtx", false)
end

describe("Markdown headings", function()
	local buf, select
	before_each(function()
		buf = vim.api.nvim_create_buf(false, true)
		vim.api.nvim_set_current_buf(buf)
		vim.bo.filetype = "markdown"
		select = vim.ui.select
	end)

	after_each(function()
		vim.ui.select = select
		vim.api.nvim_buf_delete(buf, { force = true })
	end)

	it("shares real headings with the outline and duplicate fragment links", function()
		vim.api.nvim_buf_set_lines(buf, 0, -1, false, {
			"[jump](#章节-1)",
			"",
			"Title",
			"=====",
			"",
			"## 章节",
			"```",
			"### 章节",
			"```",
			"## 章节 ##",
		})
		local choices
		vim.ui.select = function(items, opts, callback)
			choices = items
			assert.matches("章节", opts.format_item(items[2]))
			callback(items[2])
		end
		keys("<leader>mo")
		assert.are.same({
			{ level = 1, row = 3, text = "Title" },
			{ level = 2, row = 6, text = "章节" },
			{ level = 2, row = 10, text = "章节" },
		}, choices)
		assert.equals(6, vim.fn.line("."))
		keys("gg0gx")
		assert.equals(10, vim.fn.line("."))
	end)

	it("changes an ATX level without rewriting the text or a fenced example", function()
		vim.api.nvim_buf_set_lines(
			buf,
			0,
			-1,
			false,
			{ "  ## 标题", "~~~", "# example", "~~~" }
		)
		keys("<leader>m5")
		assert.equals("  ##### 标题", vim.api.nvim_get_current_line())
		keys("<leader>m0")
		assert.equals("  标题", vim.api.nvim_get_current_line())
		keys("3G<leader>m3")
		assert.equals("# example", vim.api.nvim_get_current_line())
	end)
end)
