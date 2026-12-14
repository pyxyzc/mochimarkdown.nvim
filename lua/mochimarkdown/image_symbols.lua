-- SPDX-License-Identifier: GPL-3.0-only

local M = {
	args = { "--format=symbols", "--optimize=0", "--colors=240", "--symbols=vhalf" },
}

-- Xterm's fixed palette has a 6x6x6 color cube followed by 24 grays.
local CUBE = { 0, 95, 135, 175, 215, 255 }
local function rgb(index)
	if index >= 232 then
		return (8 + (index - 232) * 10) * 0x010101
	end
	local n = index - 16
	local r = CUBE[math.floor(n / 36) + 1]
	local g = CUBE[math.floor(n / 6) % 6 + 1]
	return r * 65536 + g * 256 + CUBE[n % 6 + 1]
end

-- Stack foreground and background groups so all thumbnails share at most 480.
local groups = {}
local function color(layer, index)
	if not index or index < 16 or index > 255 then
		return
	end
	local name = "MarkdownImage" .. layer .. index
	if not groups[name] then
		groups[name] = { [layer] = rgb(index), ["cterm" .. layer] = index }
		vim.api.nvim_set_hl(0, name, groups[name])
	end
	return name
end

vim.api.nvim_create_autocmd("ColorScheme", {
	group = vim.api.nvim_create_augroup("MarkdownImageColors", { clear = true }),
	callback = function()
		for name, spec in pairs(groups) do
			vim.api.nvim_set_hl(0, name, spec)
		end
	end,
})

local function chunk(cell)
	if cell == " " then
		return { " " }
	end
	-- Chafa inverts a half block when its upper pixel is transparent.
	local data, reverse = cell:gsub("^\27%[7m", "")
	local top, bottom = data:match("^\27%[38;5;(%d+);48;5;(%d+)m▀$")
	local fg = color("fg", tonumber(top or data:match("^\27%[38;5;(%d+)m▀$")))
	local bg = bottom and color("bg", tonumber(bottom))
	if not fg or (bottom and not bg) then
		return
	end
	return { reverse == 1 and "▄" or "▀", { fg, bg } }
end

function M.parse(stdout)
	if type(stdout) ~= "string" then
		return
	end
	local lines = {}
	for row in stdout:gmatch("[^\r\n]+") do
		local line = {}
		for cell in vim.gsplit(row, "\27[0m", { plain = true, trimempty = true }) do
			local part = chunk(cell)
			if not part then
				return
			end
			line[#line + 1] = part
		end
		if #line > 0 then
			lines[#lines + 1] = line
		end
	end
	return #lines > 0 and lines or nil
end

return M
