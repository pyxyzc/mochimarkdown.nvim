-- SPDX-License-Identifier: GPL-3.0-only

local M = {}

local function available(command, plugin)
	if vim.fn.exists(":" .. command) == 2 then
		return true
	end
	vim.notify("MochiMarkdown: this action needs " .. plugin, vim.log.levels.WARN)
	return false
end

---@param buf integer
---@param opts MochiMarkdownOptions
function M.attach(buf, opts)
	local prefix = opts.prefix or "<leader>m"
	local default_gx = vim.fn.maparg("gx", "n", false, true).callback
	local undo = {
		"unlet! b:mochimarkdown_attached",
		"call v:lua.require'mochimarkdown.window'.reset()",
		"setlocal formatoptions<",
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

	vim.opt_local.formatoptions:remove({ "t", "r", "o" })
	for _, key in ipairs({ "j", "k" }) do
		map("nx", key, function()
			return vim.v.count == 0 and "g" .. key or key
		end, "Move by display line", { expr = true })
	end

	local list = require("mochimarkdown.list")
	local tables = require("mochimarkdown.table")
	local enter = "<Plug>(MochiMarkdownEnter)"
	if opts.map_cr ~= false then
		map("i", "<CR>", "<Ignore>" .. enter, "Continue list or quote")
	end
	map("i", enter, function()
		if vim.fn.pumvisible() == 0 then
			local keys = list.enter()
			if keys then
				return vim.keycode(keys)
			end
		end
		return opts.enter_fallback and opts.enter_fallback() or vim.keycode("<CR>")
	end, "Continue list or quote", { expr = true, replace_keycodes = false })
	local function tab(key, plug, step, desc)
		-- Let pending input reach the line before looking up the current cell.
		map("i", key, "<Ignore>" .. plug, desc)
		map("i", plug, function()
			if vim.snippet.active({ direction = step }) then
				return ("<Cmd>lua vim.snippet.jump(%d)<CR>"):format(step)
			end
			return tables.tab(step) or list.tab(step) or key
		end, desc, { expr = true })
	end
	tab("<Tab>", "<Plug>(MochiMarkdownTab)", 1, "Next cell or indent list")
	tab("<S-Tab>", "<Plug>(MochiMarkdownShiftTab)", -1, "Previous cell or dedent list")

	local inline = require("mochimarkdown.inline")
	local fence = require("mochimarkdown.fence")
	local quote = require("mochimarkdown.quote")
	local image = require("mochimarkdown.image")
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
	map("n", prefix .. "x", list.toggle_task, "Toggle task")
	map("n", prefix .. "t", tables.insert, "Insert table")
	map("n", prefix .. "p", image.paste, "Paste clipboard image")
	map("i", "<M-p>", image.paste, "Paste clipboard image")
	map("n", prefix .. "v", function()
		if available("RenderMarkdown", "render-markdown.nvim") then
			require("mochimarkdown.image_preview").toggle()
		end
	end, "Toggle inline images")
	map("n", prefix .. "z", function()
		if available("ZenMode", "zen-mode.nvim") then
			vim.cmd.ZenMode()
		end
	end, "Toggle focused writing")
	map("n", prefix .. "r", function()
		if available("RenderMarkdown", "render-markdown.nvim") then
			vim.cmd.RenderMarkdown("buf_toggle")
		end
	end, "Toggle source view")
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
