-- SPDX-License-Identifier: GPL-3.0-only

local api = vim.api
local preview = require("mochimarkdown.image_preview")
local encoder = require("mochimarkdown.image_encoder")
local ns = api.nvim_create_namespace("MarkdownImages")
local list_uis, executable, notify, get =
	api.nvim_list_uis, vim.fn.executable, vim.notify, encoder.get
local buf, entry, requests, ready

local function marks()
	return api.nvim_buf_get_extmarks(buf, ns, 0, -1, { details = true })
end

local function expect_count(count)
	assert.is_true(vim.wait(500, function()
		return #marks() == count
	end, 5))
end

describe("Markdown inline previews", function()
	before_each(function()
		api.nvim_list_uis = function()
			return { { stdout_tty = false } }
		end
		vim.fn.executable = function()
			return 1
		end
		vim.notify = function() end
		requests, ready = {}, nil
		entry = { lines = { { { "▀" } } } }
		encoder.get = function(_, backend, _, _, callback)
			requests[#requests + 1] = backend
			ready = callback
			return entry
		end
		buf = api.nvim_create_buf(true, false)
		api.nvim_set_current_buf(buf)
		vim.bo.filetype = "markdown"
		api.nvim_buf_set_lines(
			buf,
			0,
			-1,
			false,
			{ "标题", "![图](a.png) ![](b.png)" }
		)
	end)

	after_each(function()
		api.nvim_list_uis, vim.fn.executable, vim.notify, encoder.get =
			list_uis, executable, notify, get
		api.nvim_buf_delete(buf, { force = true })
	end)

	it(
		"stacks local previews without modifying the document or undo history",
		function()
			local tick = vim.b.changedtick
			preview.render(buf, true)
			expect_count(1)
			local mark = marks()[1]
			assert.equals(1, mark[2])
			assert.equals(2, #mark[4].virt_lines)
			assert.equals("symbols", requests[1])
			assert.equals(tick, vim.b.changedtick)
			api.nvim_buf_set_lines(buf, 0, 0, false, { "前言" })
			preview.render(buf, true)
			assert.is_true(vim.wait(500, function()
				return #requests >= 4
			end))
			assert.equals(2, marks()[1][2])
		end
	)

	it("respects the image toggle independently of source mode", function()
		preview.render(buf, true)
		expect_count(1)
		preview.toggle()
		expect_count(0)
		assert.is_true(vim.b.markdown_rendered)
		preview.toggle()
		expect_count(1)
		preview.render(buf, false)
		expect_count(0)
	end)

	it("discards late results after leaving a buffer", function()
		entry = nil
		preview.render(buf, true)
		assert.is_true(vim.wait(500, function()
			return ready ~= nil
		end))
		local other = api.nvim_create_buf(false, true)
		api.nvim_set_current_buf(other)
		entry = { lines = { { { "▀" } } } }
		ready()
		vim.wait(120)
		assert.are.same({}, marks())
		assert.are.same({}, api.nvim_buf_get_extmarks(other, ns, 0, -1, {}))
		api.nvim_buf_delete(other, { force = true })
	end)
end)
