-- SPDX-License-Identifier: GPL-3.0-only

local M = {}

---@param buf integer
---@param opts MochiMarkdownOptions
function M.attach(buf, opts)
	local prefix = opts.prefix or "<leader>m"
	local default_gx = vim.fn.maparg("gx", "n", false, true).callback
	local undo = {
		"unlet! b:mochimarkdown_attached",
	}
	local function map(modes, key, action, desc, map_opts)
		local options = map_opts or {}
		options.buffer = buf
		options.desc = "mochimarkdown: " .. desc
		local lhs = vim.fn.keytrans(vim.keycode(key)):gsub("|", "<Bar>")
		for mode in modes:gmatch(".") do
			vim.keymap.set(mode, key, action, options)
			table.insert(undo, ("silent! %sunmap <buffer> %s"):format(mode, lhs))
		end
	end

	local inline = require("mochimarkdown.inline")
	local fence = require("mochimarkdown.fence")
	local quote = require("mochimarkdown.quote")
	for key, style in pairs({
		b = { "**", "bold" },
		i = { "*", "italic" },
		s = { "~~", "strikethrough" },
		e = { "`", "inline code" },
	}) do
		map("nx", prefix .. key, function()
			inline.toggle(style[1])
		end, "Toggle " .. style[2])
	end
	map("nx", prefix .. "l", inline.link, "Insert link")
	map("x", prefix .. "q", quote.toggle_selection, "Toggle blockquote")
	map("n", prefix .. "c", fence.insert, "Insert fenced code block")
	map("x", prefix .. "c", fence.wrap_selection, "Fence selected lines")
	local heading = require("mochimarkdown.heading")
	map("n", prefix .. "o", heading.pick, "Search outline")
	for level = 0, 6 do
		map("n", prefix .. level, function()
			heading.set_level(level)
		end, level == 0 and "Clear heading" or "Set heading " .. level)
	end

	map("n", "gx", function()
		if not require("mochimarkdown.link").open_under_cursor() and default_gx then
			default_gx()
		end
	end, "Open link")

	if vim.g.did_load_ftplugin then
		table.insert(undo, 1, vim.b[buf].undo_ftplugin or "")
		vim.b[buf].undo_ftplugin = table.concat(undo, "\n")
	else
		-- With :filetype plugin off, Neovim does not run b:undo_ftplugin.
		vim.api.nvim_create_autocmd("FileType", {
			buffer = buf,
			callback = function(event)
				if event.match ~= "markdown" then
					vim.cmd(table.concat(undo, "\n"))
					return true
				end
			end,
		})
	end
	vim.b[buf].mochimarkdown_attached = true
end

return M
