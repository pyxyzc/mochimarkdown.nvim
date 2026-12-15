-- SPDX-License-Identifier: GPL-3.0-only

describe("Markdown focus mode", function()
	vim.opt.runtimepath:append(
		vim.fs.joinpath(vim.fn.stdpath("data"), "lazy", "zen-mode.nvim")
	)
	if not vim.api.nvim_get_runtime_file("plugin/zen-mode.vim", false)[1] then
		pending("requires zen-mode.nvim")
		return
	end
	local markdown = require("mochimarkdown")
	markdown.setup()
	require("zen-mode").setup(markdown.zen_opts())
	vim.cmd.runtime("plugin/zen-mode.vim")

	it(
		"keeps the active note and restores the parent window after changing files",
		function()
			local status, tabs = vim.o.laststatus, vim.o.showtabline
			local parent = vim.api.nvim_get_current_win()
			vim.bo.filetype = "markdown"
			local fill = vim.wo.fillchars
			local function toggle()
				vim.api.nvim_feedkeys(vim.keycode("<leader>mz"), "mtx", false)
			end
			toggle()
			local backdrop = vim.w.mochimarkdown_backdrop
			assert.equals(0, vim.o.laststatus)
			assert.equals(0, vim.o.showtabline)
			assert.matches("NormalFloat:MarkdownNormal", vim.wo[backdrop].winhighlight)
			local note = vim.api.nvim_create_buf(true, false)
			vim.bo[note].filetype = "markdown"
			vim.api.nvim_buf_set_lines(note, 0, -1, false, { "First", "Second" })
			vim.api.nvim_set_current_buf(note)
			assert.is_true(vim.wait(500, function()
				return vim.opt_local.winhighlight:get().NormalFloat == "MarkdownNormal"
			end))
			vim.api.nvim_win_set_cursor(0, { 2, 1 })
			toggle()
			assert.equals(parent, vim.api.nvim_get_current_win())
			assert.equals(note, vim.api.nvim_get_current_buf())
			assert.same({ 2, 1 }, vim.api.nvim_win_get_cursor(0))
			assert.equals(status, vim.o.laststatus)
			assert.equals(tabs, vim.o.showtabline)
			assert.equals(fill, vim.wo.fillchars)
			assert.is_nil(vim.opt_local.winhighlight:get().NormalFloat)
			assert.is_false(vim.api.nvim_win_is_valid(backdrop))
			vim.api.nvim_buf_delete(note, { force = true })
		end
	)
end)
