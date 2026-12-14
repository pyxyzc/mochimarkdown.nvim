-- SPDX-License-Identifier: GPL-3.0-only

local system = vim.system
local original = package.loaded["mochimarkdown.image_encoder"]
local encoder, path, jobs, completed

local function raster(width, height)
	return ('\27P0;1;0q"1;1;%d;%d#0;2;100;0;0#0~\27\\'):format(width, height)
end

local function get(cols)
	return encoder.get(path, "sixel", cols or 4, 3, function()
		completed = completed + 1
	end)
end

local function finish(output)
	local expected = completed + 1
	jobs[#jobs].callback({ code = 0, stdout = output })
	assert.is_true(vim.wait(500, function()
		return completed == expected
	end, 5))
end

describe("Markdown thumbnail encoding", function()
	before_each(function()
		path = vim.fn.tempname() .. " 图片.png"
		assert.equals(0, vim.fn.writefile({}, path))
		package.loaded["mochimarkdown.image_encoder"] = nil
		encoder = require("mochimarkdown.image_encoder")
		jobs, completed = {}, 0
		vim.system = function(args, _, callback)
			jobs[#jobs + 1] = { args = args, callback = callback }
		end
	end)

	after_each(function()
		vim.system = system
		package.loaded["mochimarkdown.image_encoder"] = original
		assert.equals(0, vim.fn.delete(path))
	end)

	it("keeps one raster and rounds its 10x20 cell footprint up", function()
		assert.is_nil(get())
		local args = jobs[1].args
		assert.equals(path, args[#args])
		assert.is_true(vim.tbl_contains(args, "--format=sixels"))
		assert.is_true(vim.tbl_contains(args, "--size=4x3"))
		local output = raster(21, 41)
		finish(output .. "\r\n")
		local result = get()
		assert.equals(output, result.data)
		assert.equals(3, result.width)
		assert.equals(3, #result.lines)
		assert.equals(1, #jobs)
	end)

	it("clips to complete SIXEL bands before the status line", function()
		local data = raster(20, 42):gsub("~", "~-A-B-C-D-E-F")
		get()
		finish(data)
		local image = get()
		assert.equals(data, encoder.visible_data(image, 3))
		local top = raster(20, 18):gsub("~", "~-A-B")
		assert.equals(top, encoder.visible_data(image, 1))
		assert.is_nil(encoder.visible_data(image, 0))
	end)

	for reason, output in pairs({
		["multiple streams"] = raster(10, 20) .. raster(10, 20),
		["embedded controls"] = raster(10, 20):gsub("~", "~\7"),
		["trailing cursor movement"] = raster(10, 20) .. "\27[2;2H",
		["extra columns"] = raster(41, 60),
		["extra rows"] = raster(40, 61),
		["empty dimensions"] = raster(0, 20),
	}) do
		it("rejects and caches failures for " .. reason, function()
			get()
			finish(output)
			assert.is_false(get())
			assert.equals(1, #jobs)
		end)
	end

	it("runs only one conversion at a time and invalidates stale entries", function()
		get()
		get()
		get(5)
		assert.equals(1, #jobs)
		finish(raster(40, 60))
		assert.equals(4, get().width)
		assert.is_nil(get(5))
		assert.equals(2, #jobs)
		finish(raster(50, 60))
		assert.equals(5, get(5).width)
		assert.equals(4, get().width)
		assert.equals(0, vim.fn.writefile({ "changed" }, path))
		assert.is_nil(get())
		assert.equals(3, #jobs)
		finish(raster(10, 20))
		assert.equals(1, get().width)
		assert.equals(3, completed)
	end)
end)
