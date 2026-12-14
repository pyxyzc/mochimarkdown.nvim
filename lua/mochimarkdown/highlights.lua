-- SPDX-License-Identifier: GPL-3.0-only

local M = {}

-- Tokyo Night calls this for each style, including when reloading a cached theme.
function M.apply(hl, c)
	local blend = require("tokyonight.util").blend_bg
	hl.MarkdownVisual = { bg = c.bg_visual }
	hl.MarkdownWinSeparator = { fg = c.blue7 }

	-- Tree-sitter paints the title, render-markdown adds the marker and the bar.
	local headings = { c.blue, c.magenta, c.cyan, c.green1, c.purple, c.fg_dark }
	local tints = { 0.16, 0.12 }
	for level, fg in ipairs(headings) do
		local name = "RenderMarkdownH" .. level
		local capture = "@markup.heading." .. level .. ".markdown"
		local bg = blend(fg, tints[level] or 0.08)
		hl[capture] = { fg = fg, bg = bg, bold = true }
		hl[name] = capture
		hl[name .. "Bg"] = { bg = bg }
	end

	-- Table headers use the unnumbered heading capture.
	hl["@markup.heading.markdown"] = { fg = c.blue, bold = true }
	hl["@punctuation.special.markdown"] = { fg = c.dark5 }
	hl.RenderMarkdownTableHead = { fg = blend(c.blue, 0.65) }
	hl.RenderMarkdownTableRow = { fg = c.comment }
	hl.RenderMarkdownDash = "MarkdownWinSeparator"
	hl["@markup.quote.markdown"] = { fg = c.fg_dark }
	hl.RenderMarkdownQuote = { fg = c.blue }

	hl["@markup.list.markdown"] = { fg = c.blue }
	hl["@markup.list.unchecked.markdown"] = { fg = c.blue }
	hl["@markup.list.checked.markdown"] = { fg = c.green }
	hl.RenderMarkdownBullet = "@markup.list.markdown"
	hl.RenderMarkdownUnchecked = "@markup.list.unchecked.markdown"
	hl.RenderMarkdownChecked = "@markup.list.checked.markdown"
	hl.RenderMarkdownTodo = { fg = c.yellow }

	-- Leave the foreground of fenced code to the injected language.
	hl["@markup.raw.block.markdown"] = { bg = c.bg_dark }
	hl["@label.markdown"] = { fg = c.cyan, bold = true }
	hl["@markup.raw.markdown_inline"] = { fg = c.green1, bg = c.bg_highlight }
	hl.RenderMarkdownCode = "@markup.raw.block.markdown"
	hl.RenderMarkdownCodeInfo = "@label.markdown"
	hl.RenderMarkdownCodeInline = "@markup.raw.markdown_inline"
	-- Thin borders use this background as their foreground.
	hl.RenderMarkdownCodeBorder = { bg = c.bg_highlight }

	hl["@markup.strong.markdown_inline"] = { fg = c.magenta, bold = true }
	hl["@markup.italic.markdown_inline"] = { fg = c.fg_dark, italic = true }
	hl["@markup.strikethrough.markdown_inline"] = {
		fg = blend(c.fg_dark, 0.82),
		strikethrough = true,
	}
	hl.RenderMarkdownInlineHighlight = { fg = c.yellow, bg = blend(c.yellow, 0.13) }

	hl["@markup.link.markdown_inline"] = { fg = c.dark5 }
	hl["@markup.link.label.markdown_inline"] = { fg = c.cyan }
	hl["@markup.link.url.markdown_inline"] = { fg = c.blue, underline = true }
	hl["@markup.link.label.markdown"] = "@markup.link.label.markdown_inline"
	hl["@markup.link.url.markdown"] = "@markup.link.url.markdown_inline"
	hl.RenderMarkdownLink = "@markup.link.label.markdown_inline"
	hl.RenderMarkdownLinkTitle = "@markup.link.label.markdown_inline"
	hl.RenderMarkdownWikiLink = "RenderMarkdownLink"

	hl.RenderMarkdownInfo = { fg = c.blue, bold = true }
	hl.RenderMarkdownHint = { fg = c.magenta, bold = true }
	hl.RenderMarkdownSuccess = { fg = c.green, bold = true }
	hl.RenderMarkdownWarn = { fg = c.yellow, bold = true }
	hl.RenderMarkdownError = { fg = c.red, bold = true }
end

return M
