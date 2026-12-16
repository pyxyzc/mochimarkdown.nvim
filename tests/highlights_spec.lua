-- SPDX-License-Identifier: GPL-3.0-only

local markdown = require("mochimarkdown")
markdown.setup()

local function hl(name)
	return vim.api.nvim_get_hl(0, { name = name, link = false })
end

describe("Tokyo Night Markdown", function()
	local lazy = vim.fs.joinpath(vim.fn.stdpath("data"), "lazy")
	for _, name in ipairs({ "tokyonight", "tokyonight.nvim", "render-markdown.nvim" }) do
		vim.opt.runtimepath:append(vim.fs.joinpath(lazy, name))
	end
	if
		not vim.api.nvim_get_runtime_file("colors/tokyonight.lua", false)[1]
		or not vim.api.nvim_get_runtime_file("plugin/render-markdown.lua", false)[1]
	then
		pending("requires tokyonight.nvim and render-markdown.nvim")
		return
	end

	require("tokyonight").setup({
		style = "night",
		cache = false,
		on_highlights = markdown.on_highlights,
	})
	vim.cmd.colorscheme("tokyonight")
	vim.cmd.runtime("plugin/render-markdown.lua")

	it("switches day and night in place without editing the note", function()
		vim.cmd("new")
		local buf = vim.api.nvim_get_current_buf()
		vim.bo.filetype = "markdown"
		local function keys(input)
			vim.api.nvim_feedkeys(vim.keycode(input), "mtx", false)
		end
		keys("i一段未保存的笔记<Esc>0ll")
		local view = vim.fn.winsaveview()
		local tick = vim.b.changedtick
		local night = hl("MarkdownNormal")
		for _, style in ipairs({ "day", "night" }) do
			keys("<leader>md")
			assert.equals("tokyonight-" .. style, vim.g.colors_name)
			assert.equals(style == "night", night.bg == hl("MarkdownNormal").bg)
			assert.equals(buf, vim.api.nvim_get_current_buf())
			assert.same(view, vim.fn.winsaveview())
			assert.equals(tick, vim.b.changedtick)
			assert.is_true(vim.bo.modified)
		end
		keys("u")
		assert.equals("", vim.api.nvim_get_current_line())
		vim.cmd("bwipeout!")
	end)

	it("keeps the heading hierarchy legible on both page colors", function()
		local night = hl("RenderMarkdownH1").fg
		for _, style in ipairs({ "day", "night" }) do
			vim.cmd.colorscheme("tokyonight-" .. style)
			local page = hl("MarkdownNormal")
			assert.equals(style == "night", page.fg > page.bg)
			assert.equals(page.bg, hl("MarkdownEndOfBuffer").fg)
			assert.is_true(hl("RenderMarkdownLink").underline)
			for level = 1, 6 do
				local title = hl("@markup.heading." .. level .. ".markdown")
				local marker = "RenderMarkdownH" .. level
				assert.is_number(title.fg)
				assert.is_true(title.bold)
				assert.is_nil(title.bg)
				assert.equals(title.fg, hl(marker).fg)
				if level > 1 then
					assert.equals(page.bg, hl(marker .. "Bg").bg)
				end
			end
			assert.equals(style == "night", night == hl("RenderMarkdownH1").fg)
		end
	end)

	it("keeps rendered paragraphs stable while navigating in Normal mode", function()
		local opts = markdown.render_opts()
		require("render-markdown").setup(opts)
		assert.same({}, require("render-markdown.state").validate())
		assert.same({ "n", "c" }, opts.anti_conceal.disabled_modes)
		assert.equals("nc", opts.win_options.concealcursor.rendered)
		for _, key in ipairs({ "number", "relativenumber", "cursorline" }) do
			assert.is_false(opts.win_options[key].rendered)
			assert.equals(vim.go[key], opts.win_options[key].default)
		end
	end)

	it("shares inline styles and preserves syntax inside fenced code", function()
		local opts = markdown.render_opts()
		assert.same(hl("@markup.raw.markdown_inline"), hl("RenderMarkdownCodeInline"))
		assert.same(hl("@label.markdown"), hl(opts.code.highlight_language))
		assert.is_number(hl("RenderMarkdownCode").bg)
		assert.is_nil(hl("RenderMarkdownCode").fg)
		assert.is_number(hl("RenderMarkdownCodeBorder").bg)
		assert.equals(
			hl("RenderMarkdownLink").fg,
			hl(opts.link.wiki.scope_highlight).fg
		)
		assert.is_true(hl(opts.checkbox.checked.scope_highlight).strikethrough)
	end)
end)

describe("Markdown window highlights", function()
	it("resets wrapping when both highlight groups were already configured", function()
		vim.cmd("new")
		local custom = "Visual:Search,WinSeparator:Comment"
		vim.opt_local.winhighlight = custom
		vim.bo.filetype = "markdown"
		assert.is_true(vim.wo.linebreak)
		local groups = vim.opt_local.winhighlight:get()
		assert.equals("Search", groups.Visual)
		assert.equals("Comment", groups.WinSeparator)
		assert.equals("MarkdownNormal", groups.Normal)
		vim.bo.filetype = "text"
		assert.is_false(vim.wo.linebreak)
		assert.is_false(vim.wo.breakindent)
		assert.equals(custom, vim.wo.winhighlight)
		vim.cmd("bwipeout!")
	end)

	it("restores both splits without changing unrelated window highlights", function()
		local visual, separator = hl("Visual"), hl("WinSeparator")
		vim.cmd("new")
		local original = vim.api.nvim_get_current_win()
		vim.opt_local.winhighlight = "Normal:NormalFloat"
		vim.bo.filetype = "markdown"
		vim.cmd("vsplit")
		local groups = vim.opt_local.winhighlight:get()
		assert.equals("MarkdownVisual", groups.Visual)
		assert.equals("MarkdownWinSeparator", groups.WinSeparator)
		vim.bo.filetype = "text"
		assert.equals("Normal:NormalFloat", vim.wo.winhighlight)
		assert.equals("Normal:NormalFloat", vim.wo[original].winhighlight)
		assert.same(visual, hl("Visual"))
		assert.same(separator, hl("WinSeparator"))
		vim.cmd("close")
		vim.cmd("bwipeout!")
	end)

	it("drops stale colors when a split returns to a converted buffer", function()
		vim.cmd("new")
		local note = vim.api.nvim_get_current_buf()
		vim.bo.filetype = "markdown"
		vim.cmd("vsplit")
		vim.cmd("enew")
		vim.bo.filetype = "lua"
		assert.is_nil(vim.opt_local.winhighlight:get().Visual)
		vim.bo[note].filetype = "text"
		vim.api.nvim_set_current_buf(note)
		assert.is_nil(vim.opt_local.winhighlight:get().Visual)
		assert.is_nil(vim.opt_local.winhighlight:get().WinSeparator)
		vim.cmd("close")
		vim.cmd("bwipeout!")
	end)
end)
