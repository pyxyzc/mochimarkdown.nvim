-- SPDX-License-Identifier: GPL-3.0-only

local M = {}

local function get(name)
	return vim.api.nvim_get_hl(0, { name = name, link = false, create = false })
end

-- Read the active theme on setup and after each :colorscheme. Preserve a
-- transparent Normal background and leave other filetypes' captures untouched.
function M.apply()
	local normal = get("Normal")
	local p = {
		page = normal.bg,
		ink = normal.fg,
		title = get("Title").fg or normal.fg,
		secondary = get("Comment").fg or normal.fg,
		accent = get("Function").fg or normal.fg,
		code = get("CursorLine").bg or get("ColorColumn").bg,
		inline = get("String").fg or normal.fg,
		selection = get("Visual").bg,
	}
	local hl = {}
	hl.MarkdownNormal = "Normal"
	hl.MarkdownEndOfBuffer = p.page and { fg = p.page, bg = p.page } or "EndOfBuffer"
	hl.MarkdownVisual = "Visual"
	hl.MarkdownWinSeparator = "LineNr"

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
	hl.RenderMarkdownTableRow = "MarkdownWinSeparator"
	hl.RenderMarkdownDash = "MarkdownWinSeparator"
	hl["@markup.quote.markdown"] = { fg = p.secondary }
	hl.RenderMarkdownQuote = { fg = p.accent }

	hl["@markup.list.markdown"] = { fg = p.accent }
	hl["@markup.list.unchecked.markdown"] = { fg = p.secondary }
	hl["@markup.list.checked.markdown"] = { fg = p.inline }
	hl.RenderMarkdownBullet = "@markup.list.markdown"
	hl.RenderMarkdownUnchecked = "@markup.list.unchecked.markdown"
	hl.RenderMarkdownChecked = "@markup.list.checked.markdown"
	hl.RenderMarkdownTodo = "DiagnosticWarn"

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
	hl.RenderMarkdownWarn = { fg = get("DiagnosticWarn").fg, bold = true }
	hl.RenderMarkdownError = { fg = get("DiagnosticError").fg, bold = true }

	for name, value in pairs(hl) do
		vim.api.nvim_set_hl(
			0,
			name,
			type(value) == "string" and { link = value } or value
		)
	end
end

return M
