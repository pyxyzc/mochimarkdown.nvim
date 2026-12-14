-- SPDX-License-Identifier: GPL-3.0-only

local inline = require("mochimarkdown.inline")

local function keys(input)
	vim.api.nvim_feedkeys(vim.keycode(input), "mtx", false)
end

describe("Markdown inline formatting", function()
	local buf, selection
	before_each(function()
		buf = vim.api.nvim_create_buf(false, true)
		vim.api.nvim_set_current_buf(buf)
		selection = vim.o.selection
		for key, marker in pairs({ b = "**", i = "*", c = "`", s = "~~" }) do
			vim.keymap.set({ "n", "x" }, "," .. key, function()
				inline.toggle(marker)
			end, { buffer = buf })
		end
		vim.keymap.set({ "n", "x" }, ",k", inline.link, { buffer = buf })
	end)

	after_each(function()
		keys("<Esc>")
		vim.o.selection = selection
		vim.api.nvim_buf_delete(buf, { force = true })
	end)

	it("toggles stacked emphasis on the same word without moving off it", function()
		vim.api.nvim_set_current_line("a中文b")
		keys("2l,b,i")
		assert.equals("a***中文***b", vim.api.nvim_get_current_line())
		keys(",b")
		assert.equals("a*中文*b", vim.api.nvim_get_current_line())
		keys(",i")
		assert.equals("a中文b", vim.api.nvim_get_current_line())
		assert.equals(5, vim.fn.col("."))
	end)

	it("unwraps an existing phrase from its text or delimiters", function()
		vim.api.nvim_set_current_line("**two words** and ~~待 办~~")
		keys("6l,b")
		assert.equals("two words and ~~待 办~~", vim.api.nvim_get_current_line())
		keys("$,s")
		assert.equals("two words and 待 办", vim.api.nvim_get_current_line())
		assert.equals(#"two words and 待 " + 1, vim.fn.col("."))
	end)

	it("keeps a reversed UTF-8 selection active without yanking", function()
		local saved = vim.fn.getreg('"')
		vim.api.nvim_set_current_line("开头 中 文🎈 结尾")
		keys("6lv3h,s")
		assert.equals("开头 ~~中 文🎈~~ 结尾", vim.api.nvim_get_current_line())
		keys(",s,c")
		assert.equals("开头 `中 文🎈` 结尾", vim.api.nvim_get_current_line())
		assert.equals(saved, vim.fn.getreg('"'))
		keys("<Esc>u")
		assert.equals("开头 中 文🎈 结尾", vim.api.nvim_get_current_line())
	end)

	it("recognizes selected delimiters and preserves surrounding spaces", function()
		vim.api.nvim_set_current_line("  **two words** ")
		keys("V,b")
		assert.equals("  two words ", vim.api.nvim_get_current_line())
		keys(",b")
		assert.equals("  **two words** ", vim.api.nvim_get_current_line())
	end)

	it("respects exclusive selection at a multibyte boundary", function()
		vim.o.selection = "exclusive"
		vim.api.nvim_set_current_line("文字内容")
		keys("v2l,b")
		assert.equals("**文字**内容", vim.api.nvim_get_current_line())
		keys(",b")
		assert.equals("文字内容", vim.api.nvim_get_current_line())
	end)

	it("opens the link destination for insert in both modes", function()
		vim.api.nvim_set_current_line("guide 参考详情")
		keys(",kguide.md<Esc>$v3h,k#章节<Esc>")
		assert.equals(
			"[guide](guide.md) [参考详情](#章节)",
			vim.api.nvim_get_current_line()
		)
	end)
end)
