-- SPDX-License-Identifier: GPL-3.0-only

local M = {}

-- Both the outline and gx should ignore heading-like text inside code blocks.
function M.items()
	local parser = vim.treesitter.get_parser(0, "markdown")
	if not parser then
		return {}
	end
	local root = parser:parse()[1]:root()
	local query = vim.treesitter.query.parse(
		"markdown",
		"[(atx_heading) (setext_heading)] @heading"
	)
	local headings = {}
	for _, node in query:iter_captures(root, 0) do
		local content = node:field("heading_content")[1]
		if content then
			local marker = node:named_child(node:type() == "atx_heading" and 0 or 1)
			-- A Setext paragraph in a quote may include the next line's quote marker.
			if content:type() == "paragraph" then
				content = content:named_child(0) or content
			end
			local text = vim.trim(vim.treesitter.get_node_text(content, 0))
			table.insert(headings, {
				row = node:start() + 1,
				level = tonumber(marker:type():match("h(%d)")),
				text = text:gsub("%s+#+$", ""),
			})
		end
	end
	return headings
end

function M.pick()
	local items = M.items()
	if #items == 0 then
		vim.notify("Markdown: no headings found", vim.log.levels.INFO)
		return
	end
	local buf = vim.api.nvim_get_current_buf()
	vim.ui.select(items, {
		prompt = "Markdown outline",
		format_item = function(item)
			local text = item.text:gsub("%s+", " ")
			return ("%4d  %s%s"):format(item.row, ("  "):rep(item.level - 1), text)
		end,
	}, function(item)
		if item and vim.api.nvim_get_current_buf() == buf then
			vim.cmd.normal({ args = { item.row .. "Gzvzz" }, bang = true })
		end
	end)
end

function M.set_level(level)
	local row = vim.fn.line(".") - 1
	local line = vim.api.nvim_get_current_line()
	local indent = line:match("^ ? ? ?")
	if
		not vim.bo.modifiable or require("mochimarkdown.block").is_literal(row, #indent)
	then
		return
	end
	local rest = line:sub(#indent + 1)
	local old = rest:match("^#+%s+") or rest:match("^#+$") or ""
	if #vim.trim(old) > 6 then
		old = ""
	end
	local prefix = level == 0 and "" or ("#"):rep(level) .. " "
	if old ~= prefix then
		vim.api.nvim_buf_set_text(0, row, #indent, row, #indent + #old, { prefix })
	end
	if level > 0 and rest == old then
		vim.cmd.startinsert({ bang = true })
	end
end

return M
