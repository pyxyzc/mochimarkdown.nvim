-- SPDX-License-Identifier: GPL-3.0-only

local markdown = require("mochimarkdown")
markdown.setup()

local function hl(name)
	return vim.api.nvim_get_hl(0, { name = name, link = false })
end

describe("Markdown theme integration", function()
	it("follows the active theme including transparent backgrounds", function()
		vim.cmd("new")
		vim.bo.filetype = "markdown"
		for _, theme in ipairs({
			{ fg = 0x222222, bg = 0xeeeeee, accent = 0x113366 },
			{ fg = 0xeeeeee, accent = 0x77aaff },
		}) do
			vim.api.nvim_set_hl(0, "Normal", { fg = theme.fg, bg = theme.bg })
			vim.api.nvim_set_hl(0, "Title", { fg = theme.accent })
			vim.api.nvim_set_hl(0, "Function", { link = "Title" })
			vim.api.nvim_exec_autocmds("ColorScheme", { pattern = "test" })
			local page = hl("MarkdownNormal")
			assert.equals(theme.fg, page.fg)
			assert.equals(theme.bg, page.bg)
			assert.same(hl("Visual"), hl("MarkdownVisual"))
			assert.equals(theme.accent, hl("RenderMarkdownH1").fg)
			assert.equals(theme.accent, hl("RenderMarkdownLink").fg)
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
		end
		vim.cmd.colorscheme("default")
		vim.cmd("bwipeout!")
	end)
end)

describe("Markdown rendering", function()
	local lazy = vim.fs.joinpath(vim.fn.stdpath("data"), "lazy")
	vim.opt.runtimepath:append(vim.fs.joinpath(lazy, "render-markdown.nvim"))
	if not vim.api.nvim_get_runtime_file("plugin/render-markdown.lua", false)[1] then
		pending("requires render-markdown.nvim")
		return
	end
	vim.cmd.runtime("plugin/render-markdown.lua")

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
