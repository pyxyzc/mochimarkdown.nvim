-- SPDX-License-Identifier: GPL-3.0-only

local markdown = require("mochimarkdown")
local enter = "<Ignore><Plug>(MochiMarkdownEnter)"

local function keys(input)
	vim.api.nvim_feedkeys(vim.keycode(input), "mtx", false)
end

describe("late Markdown setup", function()
	local function check_window(win, enabled)
		assert.equals(enabled, vim.wo[win].linebreak)
		assert.equals(enabled, vim.wo[win].breakindent)
		assert.equals(enabled, vim.wo[win].winhighlight:find("MarkdownVisual") ~= nil)
	end

	it("updates existing splits and hidden notes when they become visible", function()
		local hidden = vim.api.nvim_create_buf(false, true)
		vim.bo[hidden].filetype = "markdown"
		local visible = vim.api.nvim_get_current_buf()
		local first = vim.api.nvim_get_current_win()
		vim.bo.filetype = "markdown"
		vim.cmd.vsplit()
		local second = vim.api.nvim_get_current_win()

		markdown.setup()
		check_window(first, true)
		check_window(second, true)
		vim.bo.filetype = "text"
		check_window(first, false)
		check_window(second, false)

		vim.api.nvim_set_current_buf(hidden)
		check_window(first, false)
		check_window(second, true)
		vim.api.nvim_set_current_buf(visible)
		check_window(second, false)
		vim.api.nvim_win_close(second, true)
		vim.api.nvim_buf_delete(hidden, { force = true })
	end)
end)

describe("mochimarkdown.setup", function()
	local buf, notify
	before_each(function()
		notify = vim.notify
		buf = vim.api.nvim_create_buf(false, true)
		vim.api.nvim_set_current_buf(buf)
		vim.keymap.set("i", "<CR>", enter, { buffer = buf })
		markdown.setup({
			prefix = ",m",
			map_cr = false,
			enter_fallback = function()
				return vim.keycode("<CR>fallback ")
			end,
		})
	end)

	after_each(function()
		vim.notify = notify
		vim.api.nvim_buf_delete(buf, { force = true })
	end)

	it("keeps custom mappings local to Markdown", function()
		vim.bo.filetype = "text"
		assert.equals("", vim.fn.maparg(",mx", "n"))
		vim.bo.filetype = "markdown"
		assert.equals("", vim.fn.maparg("<leader>mx", "n"))
		keys("itodo<Esc>,mx")
		assert.equals("- [ ] todo", vim.api.nvim_get_current_line())
		vim.bo.filetype = "text"
		assert.equals("", vim.fn.maparg(",mx", "n"))
	end)

	it(
		"lets an existing Enter mapping delegate to lists and its own fallback",
		function()
			vim.bo.filetype = "markdown"
			keys("ifirst<CR>second<Esc>o- one<CR>two<Esc>")
			assert.same(
				{ "first", "fallback second", "- one", "- two" },
				vim.api.nvim_buf_get_lines(buf, 0, -1, false)
			)
			vim.bo.filetype = "text"
			assert.equals(enter, vim.fn.maparg("<CR>", "i"))
			assert.equals("", vim.fn.maparg("<Plug>(MochiMarkdownEnter)", "i"))
		end
	)

	it("keeps optional rendering and Zen Mode independent of editing", function()
		vim.bo.filetype = "markdown"
		local warnings = {}
		vim.notify = function(message, level)
			if level == vim.log.levels.WARN then
				table.insert(warnings, message)
			end
		end
		keys(",mr,mz")
		assert.matches("render%-markdown.nvim", warnings[1])
		assert.matches("zen%-mode.nvim", warnings[2])
		local render = markdown.render_opts()
		render.on.render({ buf = buf })
		assert.is_true(vim.b.markdown_rendered)
		render.on.clear({ buf = buf })
		assert.is_false(vim.b.markdown_rendered)

		vim.wo.winhighlight = ""
		local zen = markdown.zen_opts()
		assert.equals(96, zen.window.width)
		zen.on_open()
		assert.equals("MarkdownVisual", vim.opt_local.winhighlight:get().Visual)
	end)
end)
