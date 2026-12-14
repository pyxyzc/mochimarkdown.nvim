-- SPDX-License-Identifier: GPL-3.0-only

local image = require("mochimarkdown.image")
local system, notify, executable, mode =
	vim.system, vim.notify, vim.fn.executable, vim.fn.mode
local png = "\137PNG\r\n\26\n\0binary\0data"
local directory, assets, finish, warning

describe("Markdown clipboard images", function()
	before_each(function()
		directory = vim.fn.tempname() .. " 中文 & notes"
		assets = vim.fs.joinpath(directory, "assets")
		vim.fn.mkdir(directory, "p")
		vim.cmd.enew()
		vim.api.nvim_buf_set_name(0, vim.fs.joinpath(directory, "a b.md"))
		vim.bo.filetype = "markdown"
		vim.api.nvim_set_current_line("前后")
		vim.api.nvim_win_set_cursor(0, { 1, 0 })
		finish, warning = nil, nil
		vim.fn.executable = function()
			return 1
		end
		vim.system = function(_, _, callback)
			finish = callback
		end
		vim.notify = function(message)
			warning = message
		end
	end)

	after_each(function()
		vim.system, vim.notify, vim.fn.executable = system, notify, executable
		vim.fn.mode = mode
		vim.cmd.stopinsert()
		vim.cmd("bwipeout!")
		if vim.uv.fs_stat(assets) then
			for file in vim.fs.dir(assets) do
				vim.fn.delete(vim.fs.joinpath(assets, file))
			end
			vim.fn.delete(assets, "d")
		end
		vim.fn.delete(directory, "d")
	end)

	local function complete(data)
		finish({ code = 0, stdout = data })
		assert.is_true(vim.wait(500, function()
			return warning ~= nil or vim.api.nvim_get_current_line():find("!%[") ~= nil
		end))
	end

	it(
		"writes binary data next to the document and leaves the cursor inside the alt text",
		function()
			image.paste()
			complete(png)
			assert.is_nil(warning)
			local path = vim.api
				.nvim_get_current_line()
				:match("^前!%[%]%((assets/image%-%d+%-%d+%-%d+%.png)%)后$")
			assert.is_not_nil(path)
			assert.are.same({ 1, #"前![" }, vim.api.nvim_win_get_cursor(0))
			local file = assert(io.open(vim.fs.joinpath(directory, path), "rb"))
			local bytes = file:read("*a")
			file:close()
			assert.equals(png, bytes)
		end
	)

	it("inserts before the next character when typing in Chinese", function()
		vim.fn.mode = function()
			return "i"
		end
		vim.api.nvim_win_set_cursor(0, { 1, #"前" })
		image.paste()
		complete(png)
		assert.is_nil(warning)
		assert.matches(
			"^前!%[%]%(assets/.+%.png%)后$",
			vim.api.nvim_get_current_line()
		)
		assert.are.same({ 1, #"前![" }, vim.api.nvim_win_get_cursor(0))
	end)

	it("rejects non-image clipboard data without creating assets", function()
		image.paste()
		complete("text")
		assert.equals("前后", vim.api.nvim_get_current_line())
		assert.is_nil(vim.uv.fs_stat(assets))
	end)

	it("does not interrupt new edits while waiting for the clipboard", function()
		image.paste()
		vim.api.nvim_set_current_line("新内容")
		complete(png)
		assert.equals("新内容", vim.api.nvim_get_current_line())
		assert.is_nil(vim.uv.fs_stat(assets))
	end)

	it("does not start the helper in an unmodifiable buffer", function()
		vim.bo.modifiable = false
		image.paste()
		assert.is_nil(finish)
		assert.is_not_nil(warning)
	end)
end)
