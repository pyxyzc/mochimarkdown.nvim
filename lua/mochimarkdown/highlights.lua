-- SPDX-License-Identifier: GPL-3.0-only

local M = {}

-- Keep prose neutral and reserve the accent for navigation and structure.
local NIGHT = {
	page = "#1c2027",
	ink = "#d1d6dc",
	title = "#f1f3f5",
	secondary = "#a2adb9",
	accent = "#90bce4",
	rule = "#46515f",
	code = "#242b35",
	inline = "#b7d9cf",
	selection = "#394f69",
}

local DAY = {
	page = "#fcfbf8",
	ink = "#343a40",
	title = "#18212b",
	secondary = "#606b76",
	accent = "#265f94",
	rule = "#cbd1d6",
	code = "#eef0f1",
	inline = "#286454",
	selection = "#c4dcf4",
}

-- Tokyo Night calls this for each style, including when reloading a cached theme.
function M.apply(hl, c)
	local p = tonumber(c.bg:sub(2, 3), 16) > 127 and DAY or NIGHT
	hl.MarkdownNormal = { fg = p.ink, bg = p.page }
	hl.MarkdownEndOfBuffer = { fg = p.page, bg = p.page }
	hl.MarkdownVisual = { bg = p.selection }
	hl.MarkdownWinSeparator = { fg = p.rule }

	-- The renderer derives the title's underline from the H1 background.
	local headings = { p.title, p.accent, p.title, p.ink, p.ink, p.secondary }
	for level, fg in ipairs(headings) do
		local name = "RenderMarkdownH" .. level
		local capture = "@markup.heading." .. level .. ".markdown"
		hl[capture] = { fg = fg, bold = true, italic = level == 5 }
		hl[name] = capture
		hl[name .. "Bg"] = { bg = level == 1 and p.code or p.page }
	end

	-- Table headers use the unnumbered heading capture.
	hl["@markup.heading.markdown"] = { fg = p.title, bold = true }
	hl["@punctuation.special.markdown"] = { fg = p.secondary }
	hl.RenderMarkdownTableHead = { fg = p.secondary }
	hl.RenderMarkdownTableRow = { fg = p.rule }
	hl.RenderMarkdownDash = "MarkdownWinSeparator"
	hl["@markup.quote.markdown"] = { fg = p.secondary }
	hl.RenderMarkdownQuote = { fg = p.accent }

	hl["@markup.list.markdown"] = { fg = p.accent }
	hl["@markup.list.unchecked.markdown"] = { fg = p.secondary }
	hl["@markup.list.checked.markdown"] = { fg = p.inline }
	hl.RenderMarkdownBullet = "@markup.list.markdown"
	hl.RenderMarkdownUnchecked = "@markup.list.unchecked.markdown"
	hl.RenderMarkdownChecked = "@markup.list.checked.markdown"
	hl.RenderMarkdownTodo = { fg = c.yellow }

	-- Leave the foreground of fenced code to the injected language.
	hl["@markup.raw.block.markdown"] = { bg = p.code }
	hl["@label.markdown"] = { fg = p.secondary }
	hl["@markup.raw.markdown_inline"] = { fg = p.inline, bg = p.code }
	hl.RenderMarkdownCode = "@markup.raw.block.markdown"
	hl.RenderMarkdownCodeInfo = "@label.markdown"
	hl.RenderMarkdownCodeInline = "@markup.raw.markdown_inline"
	hl.RenderMarkdownCodeBorder = { bg = p.code }

	hl["@markup.strong.markdown_inline"] = { fg = p.title, bold = true }
	hl["@markup.italic.markdown_inline"] = { fg = p.ink, italic = true }
	hl["@markup.strikethrough.markdown_inline"] = {
		fg = p.secondary,
		strikethrough = true,
	}
	hl.RenderMarkdownInlineHighlight = { fg = p.title, bg = p.selection }

	hl["@markup.link.markdown_inline"] = { fg = p.secondary }
	hl["@markup.link.label.markdown_inline"] = { fg = p.accent, underline = true }
	hl["@markup.link.url.markdown_inline"] = { fg = p.accent, underline = true }
	hl["@markup.link.label.markdown"] = "@markup.link.label.markdown_inline"
	hl["@markup.link.url.markdown"] = "@markup.link.url.markdown_inline"
	hl.RenderMarkdownLink = "@markup.link.label.markdown_inline"
	hl.RenderMarkdownLinkTitle = "@markup.link.label.markdown_inline"
	hl.RenderMarkdownWikiLink = "RenderMarkdownLink"

	hl.RenderMarkdownInfo = { fg = p.accent, bold = true }
	hl.RenderMarkdownHint = { fg = p.accent, bold = true }
	hl.RenderMarkdownSuccess = { fg = p.inline, bold = true }
	hl.RenderMarkdownWarn = { fg = c.yellow, bold = true }
	hl.RenderMarkdownError = { fg = c.red, bold = true }
end

return M
