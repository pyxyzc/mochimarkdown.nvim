-- SPDX-License-Identifier: GPL-3.0-only

local M = {}
local cache, order = {}, {}
local running = false
local MAX_BYTES = 24 * 1024 * 1024

-- Windows Terminal maps each 10 x 20 SIXEL pixels to one character cell.
-- Only pass a single, printable raster through to the TUI. Chafa can also
-- emit cursor controls and trailing newlines, which would corrupt the grid.
local function sixel(output, cols, rows)
	local raster = output:match("^(\27P[%d;]*q[ -~]+\27\\)%s*$")
	if not raster then
		return
	end
	local width, height = raster:match('^\27P[%d;]*q"1;1;(%d+);(%d+)')
	if not width then
		return
	end
	local w, h = math.ceil(tonumber(width) / 10), math.ceil(tonumber(height) / 20)
	if w < 1 or w > cols or h < 1 or h > rows then
		return
	end
	local lines = {}
	for _ = 1, h do
		lines[#lines + 1] = { { "▏", "NonText" } }
	end
	return { data = raster, width = w, lines = lines }
end

-- A '-' separates six-pixel bands in Chafa's stream. Stop at a whole band
-- when scrolling an image into view, so it cannot overwrite the statusline.
function M.visible_data(image, rows)
	if rows >= #image.lines then
		return image.data
	end
	local bands = math.floor(rows * 20 / 6)
	local pos = 0
	for _ = 1, bands do
		pos = image.data:find("-", pos + 1, true)
		if not pos then
			return
		end
	end
	if pos > 0 then
		local prefix = image.data:sub(1, pos - 1)
		return prefix:gsub('(q"1;1;%d+;)%d+', "%1" .. bands * 6, 1) .. "\27\\"
	end
end

local function decode(output, backend, cols, rows)
	if backend == "sixel" then
		return sixel(output, cols, rows)
	end
	local lines = require("mochimarkdown.image_symbols").parse(output)
	if lines and #lines > 0 and #lines <= rows then
		return { lines = lines }
	end
end

-- One asynchronous conversion at a time. On completion the caller rechecks
-- the live viewport instead of applying a stale result to the old buffer.
function M.get(path, backend, cols, rows, ready)
	local stat = vim.uv.fs_stat(path)
	if not stat or stat.type ~= "file" or stat.size > MAX_BYTES then
		return
	end
	local size = ("%dx%d"):format(cols, rows)
	local key = table.concat({
		path,
		backend,
		size,
		stat.size,
		stat.mtime.sec,
		stat.mtime.nsec,
	}, "\0")
	if cache[key] ~= nil then
		return cache[key]
	end
	if running then
		return
	end

	local cmd = {
		"chafa",
		"--probe=off",
		"--polite=on",
		"--passthrough=none",
		"--animate=off",
		"--threads=2",
		"--size=" .. size,
		"--view-size=" .. size,
	}
	if backend == "sixel" then
		vim.list_extend(cmd, { "--format=sixels", "--dither=none" })
	else
		vim.list_extend(cmd, require("mochimarkdown.image_symbols").args)
	end
	cmd[#cmd + 1] = path
	running = true
	local function finish(result)
		running = false
		local entry = result.code == 0
			and decode(result.stdout or "", backend, cols, rows)
		cache[key] = entry or false
		order[#order + 1] = key
		if #order > 16 then
			cache[table.remove(order, 1)] = nil
		end
		ready()
	end
	local ok = pcall(vim.system, cmd, { timeout = 5000 }, vim.schedule_wrap(finish))
	if not ok then
		finish({ code = 1 })
	end
end

return M
