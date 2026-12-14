-- SPDX-License-Identifier: GPL-3.0-only

local symbols = require("mochimarkdown.image_symbols")
local RESET = "\27[0m"

describe("Markdown image thumbnails", function()
	it("stacks reusable foreground and background groups on virtual lines", function()
		local first = "\27[38;5;196;48;5;21m▀"
		local second = "\27[38;5;196;48;5;245m▀"
		local lines =
			symbols.parse(RESET .. first .. RESET .. "\r\n" .. second .. RESET)
		local top, bottom = lines[1][1][2], lines[2][1][2]
		assert.equals(top[1], bottom[1])
		assert.equals(0xff0000, vim.api.nvim_get_hl(0, { name = top[1] }).fg)
		assert.equals(0x0000ff, vim.api.nvim_get_hl(0, { name = top[2] }).bg)
		assert.equals(0x8a8a8a, vim.api.nvim_get_hl(0, { name = bottom[2] }).bg)
		local buf = vim.api.nvim_create_buf(false, true)
		local ns = vim.api.nvim_create_namespace("test-thumbnail")
		vim.api.nvim_buf_set_extmark(buf, ns, 0, 0, { virt_lines = lines })
		vim.api.nvim_buf_delete(buf, { force = true })
	end)

	it("rejects other terminal sequences and invalid colors", function()
		for _, data in ipairs({
			"",
			"\27[2J",
			"\27[38;5;256m▀",
			"\27[38;5;40;48;5;6m▀",
		}) do
			assert.is_nil(symbols.parse(data))
		end
	end)

	if vim.fn.executable("chafa") == 1 then
		it(
			"preserves half-transparent pixels from a PNG with a Unicode path",
			function()
				-- Red at top left, green at bottom center, fully transparent at right.
				local data = "iVBORw0KGgoAAAANSUhEUgAAADwAAAAUCAYAAADRA14pAAAANElEQVR4"
					.. "2u3PQQ0AAAwCMfybZib22JIeQUDTpJvP9YCBgYGBgYGB/9blAQMDAwMD"
					.. "AwN/BQ9iQR0OU29sRgAAAABJRU5ErkJggg=="
				local path = vim.fn.tempname() .. " 透明图.png"
				local file = assert(io.open(path, "wb"))
				file:write(vim.base64.decode(data))
				file:close()
				local args = vim.list_extend({ "chafa" }, symbols.args)
				vim.list_extend(args, {
					"--probe=off",
					"--polite=on",
					"--passthrough=none",
					"--animate=off",
					"--threads=2",
					"--size=3x1",
					path,
				})
				local result = vim.system(args):wait(5000)
				vim.fn.delete(path)
				assert.equals(0, result.code, result.stderr)
				local lines = symbols.parse(result.stdout)
				assert.equals(1, #lines)
				assert.same(
					{ "▀", "▄", " " },
					vim.tbl_map(function(part)
						return part[1]
					end, lines[1])
				)
			end
		)
	end
end)
