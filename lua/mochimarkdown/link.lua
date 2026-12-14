-- SPDX-License-Identifier: GPL-3.0-only

local M = {}

local function child_of_type(node, node_type)
	for child in node:iter_children() do
		if child:type() == node_type then
			return child
		end
	end
end

local function node_text(node, bufnr)
	return node and vim.treesitter.get_node_text(node, bufnr)
end

local function reference_key(text)
	local key = vim.trim(text):gsub("%s+", " ")
	return vim.fn.tolower(key)
end

local function reference_destination(node, root, bufnr)
	local label = node_text(child_of_type(node, "link_label"), bufnr)
	local text_node = child_of_type(node, "link_text")
	local text = label and label:sub(2, -2) or node_text(text_node, bufnr)
	if not text then
		return
	end

	local key = reference_key(text)
	local query = vim.treesitter.query.parse(
		"markdown",
		"(link_reference_definition) @definition"
	)
	for _, definition in query:iter_captures(root, bufnr) do
		local defined_label = node_text(child_of_type(definition, "link_label"), bufnr)
		if defined_label and reference_key(defined_label:sub(2, -2)) == key then
			return node_text(child_of_type(definition, "link_destination"), bufnr) or ""
		end
	end
end

local function decode_destination(destination)
	local text = destination:gsub("^<(.*)>$", "%1")
	return (text:gsub("\\(%p)", "%1"):gsub("&amp;", "&"))
end

-- Native gx falls back to <cfile>, which can select prose or a nearby word.
-- Match byte ranges instead, keeping paired parentheses inside a URL.
local BARE_URL =
	[[\c\mhttps\?://\%([^[:space:]<>"'`()，。！？、；：（）《》【】“”‘’]\|([^[:space:]()]*)\)\+]]

local function bare_url_at(col)
	local line = vim.api.nvim_get_current_line()
	for _, match in ipairs(vim.fn.matchstrlist({ line }, BARE_URL)) do
		local url = match.text:gsub("[.,;:!?]+$", "")
		if col >= match.byteidx and col < match.byteidx + #url then
			return url
		end
	end
end

local function destination_under_cursor(bufnr)
	local cursor = vim.api.nvim_win_get_cursor(0)
	local row, col = cursor[1] - 1, cursor[2]
	local parser = vim.treesitter.get_parser(bufnr, "markdown")
	if not parser then
		return bare_url_at(col)
	end
	local trees = parser:parse({ row, 0, row + 1, 0 })
	local node = parser:node_for_range(
		{ row, col, row, col + 1 },
		{ ignore_injections = false }
	)
	-- Alt text may contain links. Ignore the entire embed, including its URL.
	local ancestor = node
	while ancestor do
		if ancestor:type() == "image" then
			return
		end
		ancestor = ancestor:parent()
	end
	while node do
		local kind = node:type()
		if kind == "uri_autolink" or kind == "email_autolink" then
			local target = node_text(node, bufnr):sub(2, -2)
			return kind == "email_autolink" and "mailto:" .. target or target
		end
		if kind == "inline_link" or kind == "link_reference_definition" then
			local destination =
				node_text(child_of_type(node, "link_destination"), bufnr)
			return decode_destination(destination or "")
		end
		if
			kind == "full_reference_link"
			or kind == "collapsed_reference_link"
			or kind == "shortcut_link"
		then
			local destination = reference_destination(node, trees[1]:root(), bufnr)
			if destination then
				return decode_destination(destination)
			end
		end
		node = node:parent()
	end
	return bare_url_at(col)
end

local function notify_error(message)
	vim.notify(message, vim.log.levels.WARN, { title = "Markdown" })
end

local function open_with_system(target)
	local opts
	if vim.fn.has("win32") == 1 then
		-- Pass the destination directly so URL characters such as '&' reach the system handler.
		opts = { cmd = { "rundll32.exe", "url.dll,FileProtocolHandler" } }
	end
	local ok, opened, err = pcall(vim.ui.open, target, opts)
	if not ok or not opened then
		notify_error(tostring(err or opened or ("Unable to open " .. target)))
	end
end

local function heading_slug(text)
	return vim.fn.tolower(text):gsub("%s", "-"):gsub("%p", function(char)
		return (char == "-" or char == "_") and char or ""
	end)
end

local function jump_to_heading(fragment)
	local slugs = {}
	local wanted = vim.fn.tolower(vim.uri_decode(fragment))
	for _, heading in ipairs(require("mochimarkdown.heading").items()) do
		local slug = heading_slug(heading.text)
		local count = slugs[slug] or 0
		slugs[slug] = count + 1
		if count > 0 then
			slug = slug .. "-" .. count
		end
		if slug == wanted then
			vim.cmd.normal({ args = { heading.row .. "Gzv" }, bang = true })
			return
		end
	end
	notify_error(("Heading #%s was not found"):format(fragment))
end

local function open_local(target, bufnr)
	local path, fragment = target:match("^([^#]*)#(.*)$")
	path = vim.uri_decode(path or target)
	if path == "" then
		if fragment and fragment ~= "" then
			jump_to_heading(fragment)
		end
		return
	end
	if not path:match("^[/\\~]") and not path:match("^%a:[/\\]") then
		local filename = vim.api.nvim_buf_get_name(bufnr)
		local base = filename ~= "" and vim.fs.dirname(filename) or vim.fn.getcwd()
		path = vim.fs.joinpath(base, path)
	end
	path = vim.fs.normalize(path, { expand_env = false })
	local stat = not path:find("%z") and vim.uv.fs_stat(path)
	if not stat then
		notify_error(("Link target %s was not found"):format(path))
		return
	end
	local filetype = vim.filetype.match({ filename = path })
	if stat.type == "file" and (filetype == "markdown" or filetype == "text") then
		local ok, err = pcall(
			vim.cmd.edit,
			{ args = { path }, magic = { file = false, bar = false } }
		)
		if not ok then
			notify_error(err)
		elseif filetype == "markdown" and fragment and fragment ~= "" then
			jump_to_heading(fragment)
		end
		return
	end
	open_with_system(path)
end

function M.open_under_cursor()
	local bufnr = vim.api.nvim_get_current_buf()
	local target = destination_under_cursor(bufnr)
	if target == nil then
		return false
	end
	if target:match("^%a[%w+.-]*:") and not target:match("^%a:[/\\]") then
		open_with_system(target)
	else
		open_local(target, bufnr)
	end
	return true
end

return M
