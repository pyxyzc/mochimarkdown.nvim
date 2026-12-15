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

	it("leaves a reversed UTF-8 selection available to gv without yanking", function()
		local saved = vim.fn.getreg('"')
		vim.api.nvim_set_current_line("开头 中 文🎈 结尾")
		keys("6lv3h,s")
		assert.equals("开头 ~~中 文🎈~~ 结尾", vim.api.nvim_get_current_line())
		assert.equals("n", vim.fn.mode())
		assert.equals(#"开头 ~~" + 1, vim.fn.col("."))
		keys("gv,s")
		assert.equals("开头 中 文🎈 结尾", vim.api.nvim_get_current_line())
		assert.equals("n", vim.fn.mode())
		keys("gv,c")
		assert.equals("开头 `中 文🎈` 结尾", vim.api.nvim_get_current_line())
		assert.equals("n", vim.fn.mode())
		assert.equals(saved, vim.fn.getreg('"'))
		keys("u")
		assert.equals("开头 中 文🎈 结尾", vim.api.nvim_get_current_line())
	end)

	it("limits reversed selections to the selected text across lines", function()
		local saved = vim.fn.getreg('"')
		local lines =
			{ "before", "a 中🎈", "", "- [ ] task", "末尾 rest", "after" }
		vim.api.nvim_buf_set_lines(buf, 0, -1, false, lines)
		keys("5G0lv3k02l,b")
		assert.same({
			"before",
			"a **中🎈**",
			"",
			"- [ ] **task**",
			"**末尾** rest",
			"after",
		}, vim.api.nvim_buf_get_lines(buf, 0, -1, false))
		assert.equals("n", vim.fn.mode())
		assert.same({ 2, #"a **" }, vim.api.nvim_win_get_cursor(0))
		assert.equals("v", vim.fn.visualmode())
		assert.equals(saved, vim.fn.getreg('"'))
		keys("gv,b")
		assert.same(lines, vim.api.nvim_buf_get_lines(buf, 0, -1, false))
		keys("5G0lv3k02l,b")
		keys("u")
		assert.same(lines, vim.api.nvim_buf_get_lines(buf, 0, -1, false))
	end)

	it("recognizes markers just outside the first and last selected words", function()
		local lines = { "前**甲乙**", "中间", "**丙丁**后" }
		vim.api.nvim_buf_set_lines(buf, 0, -1, false, lines)
		keys("gg03lv2j03l,b")
		assert.same(
			{ "前**甲乙**", "**中间**", "**丙丁**后" },
			vim.api.nvim_buf_get_lines(buf, 0, -1, false)
		)
		keys("gv,b")
		assert.same(
			{ "前甲乙", "中间", "丙丁后" },
			vim.api.nvim_buf_get_lines(buf, 0, -1, false)
		)
	end)

	it("respects exclusive endpoints across lines and after gv", function()
		vim.o.selection = "exclusive"
		local lines = { "head 中文", "**already**", "🎈后面" }
		vim.api.nvim_buf_set_lines(buf, 0, -1, false, lines)
		keys("gg05lv2j0l,b")
		assert.same(
			{ "head **中文**", "**already**", "**🎈**后面" },
			vim.api.nvim_buf_get_lines(buf, 0, -1, false)
		)
		assert.same({ 3, 2 }, vim.api.nvim_win_get_cursor(0))
		keys("gv,b")
		assert.same(
			{ "head 中文", "already", "🎈后面" },
			vim.api.nvim_buf_get_lines(buf, 0, -1, false)
		)
		keys("gv,s")
		assert.same(
			{ "head ~~中文~~", "~~already~~", "~~🎈~~后面" },
			vim.api.nvim_buf_get_lines(buf, 0, -1, false)
		)
	end)

	it("excludes an unselected final line at column zero", function()
		vim.o.selection = "exclusive"
		vim.api.nvim_buf_set_lines(buf, 0, -1, false, { "a one", "two", "three" })
		keys("gg02lv2j0,i")
		assert.same(
			{ "a *one*", "*two*", "three" },
			vim.api.nvim_buf_get_lines(buf, 0, -1, false)
		)
		keys("gv,i")
		assert.same(
			{ "a one", "two", "three" },
			vim.api.nvim_buf_get_lines(buf, 0, -1, false)
		)
	end)

	it("keeps the cursor on the same letter when toggling a whole line", function()
		vim.api.nvim_set_current_line("  **two words** ")
		keys("6lV,b")
		assert.equals("  two words ", vim.api.nvim_get_current_line())
		assert.equals("n", vim.fn.mode())
		assert.equals(5, vim.fn.col("."))
		keys("V,b")
		assert.equals("  **two words** ", vim.api.nvim_get_current_line())
		assert.equals("n", vim.fn.mode())
		assert.equals(7, vim.fn.col("."))
		assert.equals("V", vim.fn.visualmode())
	end)

	it("completes a mixed selection and clears its style with gv", function()
		local saved = vim.fn.getreg('"')
		local lines = { "before", "中文🎈", " \t", "**already**", "last", "after" }
		vim.api.nvim_buf_set_lines(buf, 0, -1, false, lines)
		keys("5G$V3k,b")
		assert.same(
			{ "before", "**中文🎈**", " \t", "**already**", "**last**", "after" },
			vim.api.nvim_buf_get_lines(buf, 0, -1, false)
		)
		assert.equals("n", vim.fn.mode())
		assert.same({ 2, #"**中文" }, vim.api.nvim_win_get_cursor(0))
		keys("gv,b")
		assert.same(
			{ "before", "中文🎈", " \t", "already", "last", "after" },
			vim.api.nvim_buf_get_lines(buf, 0, -1, false)
		)
		assert.equals("n", vim.fn.mode())
		assert.equals(saved, vim.fn.getreg('"'))
	end)

	it("styles only the prose in headings, tasks and quoted paragraphs", function()
		local lines =
			{ "## 标题", "- [ ] item", "> first", "> next", "```", "a", "```" }
		vim.api.nvim_buf_set_lines(buf, 0, -1, false, lines)
		keys("ggVG,b")
		assert.same({
			"## **标题**",
			"- [ ] **item**",
			"> **first**",
			"> **next**",
			"```",
			"a",
			"```",
		}, vim.api.nvim_buf_get_lines(buf, 0, -1, false))
		keys("gv,b")
		assert.same(lines, vim.api.nvim_buf_get_lines(buf, 0, -1, false))
	end)

	it("keeps separate bold spans and empty task markers intact", function()
		local lines = { "- **one** and **two**", "- [ ] ", "- **three**" }
		vim.api.nvim_buf_set_lines(buf, 0, -1, false, lines)
		keys("ggVG,b")
		assert.same(
			{ "- ****one** and **two****", "- [ ] ", "- **three**" },
			vim.api.nvim_buf_get_lines(buf, 0, -1, false)
		)
		keys("gv,b")
		assert.same(
			{ "- **one** and **two**", "- [ ] ", "- three" },
			vim.api.nvim_buf_get_lines(buf, 0, -1, false)
		)
	end)

	it("applies each inline style per line and preserves nested emphasis", function()
		vim.api.nvim_buf_set_lines(buf, 0, -1, false, { "**one**", "two" })
		keys("ggVj,i")
		assert.same(
			{ "***one***", "*two*" },
			vim.api.nvim_buf_get_lines(buf, 0, -1, false)
		)
		keys("gv,igv,sgv,c")
		assert.same(
			{ "`~~**one**~~`", "`~~two~~`" },
			vim.api.nvim_buf_get_lines(buf, 0, -1, false)
		)
		assert.equals("n", vim.fn.mode())
	end)

	it("leaves blank selections unchanged and returns to normal mode", function()
		vim.api.nvim_buf_set_lines(buf, 0, -1, false, { " ", "", "\t" })
		local tick = vim.api.nvim_buf_get_changedtick(buf)
		keys("ggVG,b")
		assert.equals("n", vim.fn.mode())
		assert.equals(tick, vim.api.nvim_buf_get_changedtick(buf))
	end)

	it("respects exclusive selection at a multibyte boundary", function()
		vim.o.selection = "exclusive"
		vim.api.nvim_set_current_line("文字内容")
		keys("v2l,b")
		assert.equals("**文字**内容", vim.api.nvim_get_current_line())
		assert.equals("n", vim.fn.mode())
		keys("gv,b")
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
