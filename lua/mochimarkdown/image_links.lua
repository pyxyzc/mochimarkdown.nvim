-- SPDX-License-Identifier: GPL-3.0-only

local M = {}
local EXTENSIONS = { "png", "jpg", "jpeg", "gif", "webp", "tif", "tiff" }
local DEVICES = { "con", "aux", "prn", "nul", "conin$", "conout$" }

local function local_path(base, text)
	local raw = text:gsub("^<(.*)>$", "%1"):gsub("[?#].*$", "")
	raw = raw:gsub("\\([()])", "%1"):gsub("&amp;", "&")
	local path = vim.uri_decode(raw)
	if not vim.list_contains(EXTENSIONS, path:lower():match("%.(%w+)$")) then
		return
	end
	-- Reject network shares and device namespaces before normalizing separators.
	if path:find("^\\") or path:find("[%c?]") then
		return
	end
	path = path:gsub("\\", "/")
	if path:find("^//") or path:find("^%a://") then
		return
	end
	if path:find("^/") then
		path = (base:match("^%a:") or "") .. path
	elseif not path:find("^%a:/") and not path:find("^~/") then
		path = base:gsub("[/\\]$", "") .. "/" .. path
	end
	-- Reject URIs and alternate data streams before resolving ".." segments.
	if path:gsub("^%a:[/\\]", ""):find(":") then
		return
	end
	path = vim.fs.normalize(path, { expand_env = false })
	if path:find("^//") then
		return
	end
	for part in path:lower():gmatch("[^/]+") do
		local name = part:match("^[^.]*"):gsub(" +$", "")
		if
			vim.list_contains(DEVICES, name)
			or name:find("^com%d$")
			or name:find("^lpt%d$")
		then
			return
		end
	end
	return path
end

local function directory(buf)
	local filename = vim.api.nvim_buf_get_name(buf)
	return filename ~= "" and vim.fs.dirname(filename) or vim.fn.getcwd()
end

local function file_exists(path)
	local stat = vim.uv.fs_stat(path)
	return stat and stat.type == "file"
end

-- Obsidian stores "./imgs" relative to the note, and "imgs" relative
-- to the vault. Cache this lookup instead of walking parents on every edit.
local folders = {}
local function attachment_folders(base)
	if folders[base] then
		return folders[base]
	end
	local dirs = {}
	local root = vim.fs.root(base, ".obsidian")
	if root then
		local config = vim.fs.joinpath(root, ".obsidian", "app.json")
		local ok, settings = pcall(function()
			return vim.json.decode(table.concat(vim.fn.readfile(config), "\n"))
		end)
		local folder = ok
			and type(settings) == "table"
			and settings.attachmentFolderPath
		if type(folder) == "string" then
			folder = folder:gsub("\\", "/")
			if
				not folder:find("^/")
				and not folder:find("[:%c]")
				and not folder:find("%.%.")
			then
				local parent = folder:find("^%./") and base or root
				dirs[#dirs + 1] = vim.fs.joinpath(parent, folder)
			end
		end
		dirs[#dirs + 1] = root
	end
	for _, name in ipairs({ "imgs", "assets", "images", "attachments" }) do
		dirs[#dirs + 1] = vim.fs.joinpath(base, name)
	end
	folders[base] = dirs
	return dirs
end

-- Only called on a Tree-sitter image node. This keeps escaped examples,
-- code spans and ordinary [[note]] links out of the preview and gx.
function M.wiki_path(buf, node)
	local text = vim.treesitter.get_node_text(node, buf)
	local embed = text:match("^!%[%[([^%]\r\n]+)%]%]$")
	if not embed then
		return
	end
	local target = vim.trim(embed:match("^[^|]*"):gsub("\\$", ""))
	local base = directory(buf)
	local path = local_path(base, target)
	if
		not path
		or file_exists(path)
		or target:match("^[/~]")
		or target:match("^%a:")
	then
		return path
	end
	for _, dir in ipairs(attachment_folders(base)) do
		local candidate = local_path(dir, target)
		if candidate and file_exists(candidate) then
			return candidate
		end
	end
	-- Retain the path so gx can report a missing local file.
	return path
end

local function destination(parser, buf, row, col)
	-- Cover both characters of "![" so the smallest node is the image itself.
	local range = { row, col, row, col + 2 }
	local block = parser:node_for_range(range)
	if
		not block or (block:type() ~= "inline" and block:type() ~= "pipe_table_cell")
	then
		return
	end
	local node = parser:node_for_range(range, { ignore_injections = false })
	if node and node:type() == "image" then
		for child in node:iter_children() do
			if child:type() == "link_destination" then
				return local_path(
					directory(buf),
					vim.treesitter.get_node_text(child, buf)
				)
			end
		end
		return M.wiki_path(buf, node)
	end
end

function M.find(buf, first, last)
	local images = {}
	if first >= last or not vim.api.nvim_buf_is_loaded(buf) then
		return images
	end
	local parser
	for index, line in ipairs(vim.api.nvim_buf_get_lines(buf, first, last, false)) do
		for col in line:gmatch("()!%[") do
			if not parser then
				parser = vim.treesitter.get_parser(buf, "markdown")
				if not parser then
					return images
				end
				parser:parse({ first, 0, last, 0 })
			end
			local row = first + index - 1
			local path = destination(parser, buf, row, col - 1)
			if path then
				table.insert(images, { row = row, path = path })
			end
		end
	end
	return images
end

return M
