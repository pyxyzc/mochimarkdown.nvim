-- SPDX-License-Identifier: GPL-3.0-only

-- The renderer stays attached when :set filetype changes the same buffer.
-- Restore source view outside Markdown, respecting a manual source-view toggle.
local function track_filetype(ctx)
	local resume = false
	vim.api.nvim_create_autocmd("FileType", {
		buffer = ctx.buf,
		callback = function(event)
			local renderer = require("render-markdown")
			if event.match ~= "markdown" and renderer.get(event.buf) then
				renderer.buf_disable()
				resume = true
			elseif event.match == "markdown" and resume then
				renderer.buf_enable()
				resume = false
			end
		end,
	})
end

-- In ![[image.png|1000]] the number is a size, not a caption.
local function wiki_label(ctx)
	local alias = ctx.alias or ""
	if not (alias:match("^%d+$") or alias:match("^%d+[xX]%d+$")) then
		return
	end
	local line = vim.api.nvim_buf_get_lines(ctx.buf, ctx.row, ctx.row + 1, false)[1]
	if line and ctx.start_col > 0 and line:sub(ctx.start_col, ctx.start_col) == "!" then
		return vim.fs.basename(ctx.destination)
	end
end

local M = {}

function M.render_opts()
	return {
		-- Reveal the edited line or selection without switching the rest to source.
		render_modes = { "n", "i", "c", "v", "V", "\22", "R" },
		anti_conceal = { enabled = true, above = 0, below = 0 },
		debounce = 45,
		max_file_size = 2,
		nested = false,
		on = {
			attach = track_filetype,
			render = function(ctx)
				require("mochimarkdown.image_preview").render(ctx.buf, true)
			end,
			clear = function(ctx)
				require("mochimarkdown.image_preview").render(ctx.buf, false)
			end,
		},
		sign = { enabled = false },
		link = {
			wiki = { body = wiki_label, scope_highlight = "RenderMarkdownWikiLink" },
		},
		heading = {
			position = "inline",
			icons = { " H1  ", " H2  ", " H3  ", " H4  ", " H5  ", " H6  " },
			width = { "full", "full", "block" },
			right_pad = 1,
		},
		code = {
			language_pad = 1,
			highlight_language = "RenderMarkdownCodeInfo",
			border = "thin",
		},
		quote = { icon = "▎" },
		bullet = { icons = { "•", "◦" } },
		checkbox = {
			checked = { scope_highlight = "@markup.strikethrough.markdown_inline" },
		},
		pipe_table = { preset = "round", cell = "trimmed" },
		latex = { enabled = false },
	}
end

function M.zen_opts()
	return {
		-- Zen creates a float with its own window highlights.
		on_open = function()
			if vim.bo.filetype == "markdown" then
				require("mochimarkdown.window").apply()
			end
		end,
		window = {
			width = 96,
			options = {
				number = false,
				relativenumber = false,
				signcolumn = "no",
				foldcolumn = "0",
				cursorline = false,
			},
		},
		plugins = { twilight = { enabled = false } },
	}
end

return M
