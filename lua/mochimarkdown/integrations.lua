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

local M = {}

local function rendered_options()
	local options = {}
	for name, value in pairs({
		number = false,
		relativenumber = false,
		cursorline = false,
		signcolumn = "no",
		statuscolumn = "  ",
		concealcursor = "nc",
	}) do
		options[name] = { default = vim.go[name], rendered = value }
	end
	return options
end

function M.render_opts()
	return {
		-- Normal-mode navigation should not reflow a paragraph at every link.
		-- Reveal source on the edited line or the active selection.
		render_modes = { "n", "i", "c", "v", "V", "\22", "R" },
		win_options = rendered_options(),
		anti_conceal = {
			disabled_modes = { "n", "c" },
			ignore = { head_border = true, table_border = true },
		},
		debounce = 30,
		max_file_size = 2,
		nested = false,
		on = { attach = track_filetype },
		sign = { enabled = false },
		link = {
			hyperlink = "",
			email = "",
			image = "▧ ",
			footnote = { icon = "" },
			wiki = { icon = "", scope_highlight = "RenderMarkdownWikiLink" },
			image_custom = false,
			custom = { web = { icon = "", priority = 100 } },
		},
		heading = {
			position = "inline",
			icons = { "" },
			border = { true, false },
			border_virtual = true,
			above = " ",
			below = "─",
		},
		code = {
			language_icon = false,
			language_pad = 2,
			highlight_language = "RenderMarkdownCodeInfo",
			border = "thick",
			left_pad = 2,
			right_pad = 2,
			width = "block",
			min_width = 56,
		},
		quote = { icon = "│", repeat_linebreak = true },
		bullet = { icons = { "•", "◦" } },
		checkbox = {
			right_pad = 0,
			custom = { todo = { rendered = "◫ " } },
			unchecked = { icon = "□ " },
			checked = {
				icon = "✓ ",
				scope_highlight = "@markup.strikethrough.markdown_inline",
			},
		},
		pipe_table = { cell = "trimmed", border_virtual = true, min_width = 6 },
		callout = {
			-- Overlay the full source token, including the [! ] punctuation.
			note = { rendered = "Note   " },
			tip = { rendered = "Tip   " },
			important = { rendered = "Important   " },
			warning = { rendered = "Warning   " },
			caution = { rendered = "Caution   " },
		},
		latex = { enabled = false },
	}
end

function M.zen_opts()
	return {
		on_open = require("mochimarkdown.window").zen_open,
		window = {
			width = 84,
			backdrop = 1,
			options = {
				number = false,
				relativenumber = false,
				signcolumn = "no",
				foldcolumn = "0",
				cursorline = false,
			},
		},
		plugins = {
			twilight = { enabled = false },
			options = { showtabline = 0, laststatus = 0 },
		},
	}
end

return M
