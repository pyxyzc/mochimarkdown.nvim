-- SPDX-License-Identifier: GPL-3.0-only

local function assert_equal(expected, actual, label)
	assert(
		vim.deep_equal(expected, actual),
		("%s: expected %s, got %s"):format(
			label,
			vim.inspect(expected),
			vim.inspect(actual)
		)
	)
end

local function markdown_keys(keys)
	vim.api.nvim_feedkeys(vim.keycode(keys), "mtx", false)
end

local function test_markdown_editing()
	local buf = vim.api.nvim_create_buf(false, true)
	vim.api.nvim_set_current_buf(buf)
	vim.bo.filetype = "markdown"
	-- A filetype-based loader can call setup after Markdown is already open.
	local markdown = require("mochimarkdown")
	markdown.setup()
	local preset = markdown.render_opts()
	assert_equal("nc", preset.win_options.concealcursor.rendered, "stable Normal mode")
	assert_equal(84, markdown.zen_opts().window.width, "focused writing width")
	assert_equal(1, vim.fn.maparg("<leader>mc", "n", false, true).buffer, "late setup")
	local undo = vim.b.undo_ftplugin
	markdown.setup()
	assert_equal(undo, vim.b.undo_ftplugin, "setup is idempotent")

	local original = { "outside", "    code", "", "> nested", "after" }
	vim.api.nvim_buf_set_lines(buf, 0, -1, false, original)

	markdown_keys("4GV2k<leader>mq")
	assert_equal(
		{ "outside", ">     code", ">", "> > nested", "after" },
		vim.api.nvim_buf_get_lines(buf, 0, -1, false),
		"reversed visual selection adds one quote level"
	)
	assert_equal("n", vim.fn.mode(), "quote toggle returns to normal mode")
	markdown_keys("gv<leader>mq")
	assert_equal("n", vim.fn.mode(), "removing a quote returns to normal mode")
	assert_equal(
		original,
		vim.api.nvim_buf_get_lines(buf, 0, -1, false),
		"quote round trip"
	)
	markdown_keys("u")
	assert_equal(
		{ ">     code", ">", "> > nested" },
		vim.api.nvim_buf_get_lines(buf, 1, 4, false),
		"single undo restores the quote"
	)

	local prose = { "before", "第一行", "", "  second line  ", "after" }
	vim.api.nvim_buf_set_lines(buf, 0, -1, false, prose)
	markdown_keys("2GV2j<leader>mb")
	assert_equal(
		{ "before", "**第一行**", "", "  **second line**  ", "after" },
		vim.api.nvim_buf_get_lines(buf, 0, -1, false),
		"linewise bold skips blanks and keeps surrounding spaces"
	)
	assert_equal("n", vim.fn.mode(), "multiline bold returns to normal mode")
	markdown_keys("u")
	assert_equal(
		prose,
		vim.api.nvim_buf_get_lines(buf, 0, -1, false),
		"one undo restores all selected lines"
	)

	local paragraph = { "开头甲乙", "中间一行", "丙丁结尾" }
	vim.api.nvim_buf_set_lines(buf, 0, -1, false, paragraph)
	markdown_keys("gg02lv2j0l<leader>mb")
	assert_equal(
		{ "开头**甲乙**", "**中间一行**", "**丙丁**结尾" },
		vim.api.nvim_buf_get_lines(buf, 0, -1, false),
		"characterwise bold only formats the selected part of each line"
	)
	assert_equal("n", vim.fn.mode(), "characterwise bold returns to normal mode")
	markdown_keys("gv<leader>mb")
	assert_equal(
		paragraph,
		vim.api.nvim_buf_get_lines(buf, 0, -1, false),
		"gv toggles the same text across lines"
	)

	vim.api.nvim_buf_set_lines(buf, 0, -1, false, { "before", "", "after" })
	markdown_keys("2G<leader>mccontent<Esc>")
	assert_equal(
		{ "before", "```", "content", "```", "after" },
		vim.api.nvim_buf_get_lines(buf, 0, -1, false),
		"code fence opens insert mode on its first line"
	)
	assert_equal(3, vim.fn.line("."), "code fence cursor line")

	vim.api.nvim_buf_set_lines(buf, 0, -1, false, { "example", "```" })
	markdown_keys("GVk<leader>mcmarkdown<Esc>")
	assert_equal(
		{ "````markdown", "example", "```", "````" },
		vim.api.nvim_buf_get_lines(buf, 0, -1, false),
		"code selection accepts a language and protects nested fences"
	)

	vim.bo.filetype = "lua"
	assert_equal("", vim.fn.maparg("<leader>mq", "x"), "quote map is Markdown-only")
	assert_equal("", vim.fn.maparg("<leader>mc", "n"), "fence map is Markdown-only")
	assert_equal(
		0,
		vim.fn.maparg("gx", "n", false, true).buffer,
		"restore the global gx map"
	)
	vim.bo.filetype = "markdown"
	assert_equal(1, vim.fn.maparg("<leader>mc", "n", false, true).buffer, "reattach")
	vim.api.nvim_buf_delete(buf, { force = true })
end

local function test_markdown_writing()
	local buf = vim.api.nvim_create_buf(true, false)
	vim.api.nvim_set_current_buf(buf)
	local winhl = vim.opt_local.winhighlight:get()
	local tab = vim.fn.maparg("<Tab>", "i", false, true)
	vim.bo.filetype = "markdown"
	local function edit(keys)
		vim.api.nvim_buf_set_lines(buf, 0, -1, false, { "" })
		markdown_keys("gg0" .. keys)
		return vim.api.nvim_buf_get_lines(buf, 0, -1, false)
	end

	assert_equal(true, vim.wo.linebreak and vim.wo.breakindent, "soft wrapped prose")
	assert_equal(
		"MarkdownVisual",
		vim.opt_local.winhighlight:get().Visual,
		"Markdown selection color"
	)
	assert_equal(
		{ "- [ ] 主项", "    - [ ] 子项", "- [x] 同级", "正文" },
		edit(
			"i- [ ] 主项<CR><Tab>子项<CR><S-Tab>同级<CR><CR>正文<Esc>k<leader>mx"
		),
		"list, nesting, checkbox and exit through real insert mappings"
	)
	assert_equal({ "- one" }, edit("i- <Tab>one<Esc>"), "first item has no parent")
	assert_equal(
		{ "| 名称 | 数量 |", "| --- | --- |", "| 茶 | 1 |" },
		edit("<leader>mt名称<Tab>数量<Tab>茶<Tab>1<Esc>"),
		"table input through Tab"
	)
	assert_equal(
		{ "plain", "text" },
		edit("iplain<CR>text<Esc>"),
		"ordinary Enter works without autopairs"
	)
	assert_equal({ "**中文**" }, edit("i中文<Esc><leader>mb"), "format the word")
	assert_equal(
		{ "**整行 加粗**" },
		edit("i整行 加粗<Esc>V<leader>mb"),
		"bold the selected line"
	)
	assert_equal("n", vim.fn.mode(), "bold returns to normal mode")
	markdown_keys("<leader>mb")
	assert_equal("整行 加粗", vim.api.nvim_get_current_line(), "unbold the phrase")
	assert_equal({ "## 标题" }, edit("<leader>m2标题<Esc>"), "type a new heading")
	markdown_keys("<leader>m0")
	assert_equal("标题", vim.api.nvim_get_current_line(), "clear heading")
	assert_equal(
		"function",
		type(require("mochimarkdown.health").check),
		"Markdown health check"
	)
	vim.bo.filetype = "text"
	assert_equal(winhl, vim.opt_local.winhighlight:get(), "restore window highlights")
	assert_equal("", vim.fn.maparg("<CR>", "i"), "Enter is Markdown-only")
	assert_equal(tab, vim.fn.maparg("<Tab>", "i", false, true), "restore default Tab")
	assert_equal(false, vim.wo.linebreak, "restore window settings")
	for _, key in ipairs({
		"j",
		"<leader>mx",
		"<leader>mb",
		"<leader>mr",
	}) do
		assert_equal("", vim.fn.maparg(key, "n"), "Markdown-only " .. key)
	end
	assert_equal(
		{ "- one", "two" },
		edit("i- one<CR>two<Esc>"),
		"plain Enter outside Markdown"
	)
	vim.api.nvim_buf_delete(buf, { force = true })
end

local function test_markdown_links()
	local buf = vim.api.nvim_create_buf(false, true)
	vim.api.nvim_set_current_buf(buf)
	vim.bo.filetype = "markdown"
	local first = "https://example.test/first"
	local second = "https://example.test/a(b)?x=1&y=2"
	local plain = "https://example.test/plain"
	local line = ('[first](%s) [second](%s "title")'):format(first, second)
	local target = vim.fn.tempname() .. " guide.md"
	assert_equal(
		0,
		vim.fn.writefile({ "# Guide", "", "## Details" }, target),
		"write guide"
	)
	vim.api.nvim_buf_set_name(buf, vim.fs.joinpath(vim.fs.dirname(target), "source.md"))
	local relative_link = "[guide]("
		.. vim.uri_encode(vim.fs.basename(target))
		.. "#details)"
	vim.api.nvim_buf_set_lines(buf, 0, -1, false, {
		line,
		plain,
		relative_link,
		"![caption](https://example.test/photo.png)",
		"![<https://example.test/alt>][shared]",
		"![[shared]]",
		"[guide][shared]",
		"",
		"[shared]: " .. first,
		"",
		"用 `gx` 跳转到另一篇笔记的标题。继续编辑 Markdown 正文。",
		"普通正文 (" .. plain .. ")，另见 " .. second .. "。",
		"[guide](" .. first .. ")后面的文字",
	})

	local open = vim.ui.open
	local opened = {}
	vim.ui.open = function(path)
		opened[#opened + 1] = path
		return {
			wait = function()
				return { code = 0 }
			end,
		}
	end
	local ok, err = xpcall(function()
		local function gx_at(row, text)
			local col = assert(vim.fn.getline(row):find(text, 1, true)) - 1
			vim.api.nvim_win_set_cursor(0, { row, col })
			markdown_keys("gx")
		end
		gx_at(11, "gx")
		gx_at(11, "跳转")
		gx_at(11, "Markdown")
		gx_at(12, " ")
		gx_at(12, "另见")
		gx_at(12, "。")
		gx_at(13, "后面")
		assert_equal({}, opened, "gx does not send prose or whitespace to the system")

		gx_at(12, "plain")
		gx_at(12, "y=2")
		assert_equal({ plain, second }, opened, "gx picks the bare URL at the cursor")
		opened = {}

		gx_at(1, "second")
		gx_at(1, first)
		gx_at(2, plain)
		assert_equal(
			{ second, first, plain },
			opened,
			"gx opens the link under the cursor"
		)

		for row = 4, 6 do
			for col = 0, #vim.fn.getline(row) - 1 do
				vim.api.nvim_win_set_cursor(0, { row, col })
				markdown_keys("gx")
			end
		end
		assert_equal({ second, first, plain }, opened, "gx ignores embedded images")
		vim.api.nvim_win_set_cursor(0, { 7, 2 })
		markdown_keys("gx")
		assert_equal(first, opened[4], "gx still follows ordinary reference links")

		vim.api.nvim_win_set_cursor(0, { 3, 0 })
		markdown_keys("gx")
		assert_equal(
			vim.fs.normalize(target),
			vim.fs.normalize(vim.api.nvim_buf_get_name(0)),
			"gx opens a relative Markdown file beside the source"
		)
		assert_equal(3, vim.fn.line("."), "gx jumps to the linked heading")
	end, debug.traceback)
	vim.ui.open = open
	local target_buf = vim.fn.bufnr(target)
	if target_buf > 0 then
		vim.api.nvim_buf_delete(target_buf, { force = true })
	end
	vim.api.nvim_buf_delete(buf, { force = true })
	vim.fn.delete(target)
	assert(ok, err)
end

test_markdown_editing()
test_markdown_writing()
test_markdown_links()
print("mochimarkdown.nvim smoke tests passed")

if arg[1] == "--plenary" then
	vim.opt.runtimepath:append(
		vim.fs.joinpath(vim.fn.stdpath("data"), "lazy", "plenary.nvim")
	)
	require("plenary.test_harness").test_directory("tests", {
		minimal_init = "tests/minimal_init.lua",
	})
end
