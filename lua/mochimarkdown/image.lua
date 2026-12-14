-- SPDX-License-Identifier: GPL-3.0-only

local M = {}
local api, uv = vim.api, vim.uv
local PNG_HEADER = "\137PNG\r\n\26\n"

-- Keep paths out of the shell. All clipboard tools return raw PNG on stdout.
function M.clipboard_command()
	if vim.fn.has("win32") == 1 then
		return {
			vim.fs.joinpath(
				vim.env.SystemRoot,
				"System32/WindowsPowerShell/v1.0/powershell.exe"
			),
			"-NoProfile",
			"-STA",
			"-NonInteractive",
			"-Command",
			[[
				$ErrorActionPreference = 'Stop'
				Add-Type -AssemblyName System.Windows.Forms
				$image = [System.Windows.Forms.Clipboard]::GetImage()
				if ($null -eq $image) { exit 1 }
				$png = New-Object System.IO.MemoryStream
				$image.Save($png, [System.Drawing.Imaging.ImageFormat]::Png)
				$png.WriteTo([Console]::OpenStandardOutput())
			]],
		}
	elseif vim.fn.executable("pngpaste") == 1 then
		return { "pngpaste", "-" }
	elseif vim.env.WAYLAND_DISPLAY and vim.fn.executable("wl-paste") == 1 then
		return { "wl-paste", "--no-newline", "--type", "image/png" }
	elseif vim.fn.executable("xclip") == 1 then
		return { "xclip", "-selection", "clipboard", "-target", "image/png", "-out" }
	end
end

local function warn(message)
	vim.notify(message, vim.log.levels.WARN, { title = "Markdown" })
end

local function insert_image(document, data, mode)
	local relative = ("assets/image-%s-%06d.png"):format(
		os.date("%Y%m%d-%H%M%S"),
		uv.hrtime() % 1000000
	)
	local path = vim.fs.joinpath(vim.fs.dirname(document), relative)
	local ok, err, code = uv.fs_mkdir(vim.fs.dirname(path), 493)
	if not ok and code ~= "EEXIST" then
		return warn("Cannot create assets directory: " .. err)
	end
	local fd, open_err = uv.fs_open(path, "wx", 384)
	if not fd then
		return warn("Cannot create image: " .. open_err)
	end
	local written = uv.fs_write(fd, data, 0)
	local closed = uv.fs_close(fd)
	if written ~= #data or not closed then
		uv.fs_unlink(path)
		return warn("Cannot save image")
	end
	-- Insert mode points at the gap before the next character. In normal mode
	-- follow the same convention as p and put the link after the cursor.
	local inserted, insert_err =
		pcall(api.nvim_put, { "![](" .. relative .. ")" }, "c", mode == "n", false)
	if not inserted then
		uv.fs_unlink(path)
		return warn("Cannot insert image: " .. tostring(insert_err))
	end
	api.nvim_win_set_cursor(0, { vim.fn.line("."), vim.fn.col("'[") + 1 })
	if mode == "n" then
		vim.cmd.startinsert()
	end
end

local function editable()
	return vim.bo.filetype == "markdown"
		and vim.bo.buftype == ""
		and vim.bo.modifiable
		and not vim.bo.readonly
end

function M.paste()
	local buf, document = api.nvim_get_current_buf(), api.nvim_buf_get_name(0)
	local mode = vim.fn.mode()
	if document == "" or not editable() then
		return warn("Open an editable Markdown file with a path first")
	end
	local cmd = M.clipboard_command()
	if not cmd then
		return warn("Image paste needs pngpaste, wl-paste or xclip")
	end
	local tick, cursor = vim.b.changedtick, api.nvim_win_get_cursor(0)
	local function finish(result)
		if result.code ~= 0 or not vim.startswith(result.stdout or "", PNG_HEADER) then
			return warn("Could not read a PNG image from the clipboard")
		end
		-- Don't insert into another document or interrupt typing while the tool starts.
		if
			api.nvim_get_current_buf() ~= buf
			or api.nvim_buf_get_name(0) ~= document
			or not editable()
			or vim.b.changedtick ~= tick
			or not vim.deep_equal(api.nvim_win_get_cursor(0), cursor)
			or vim.fn.mode() ~= mode
		then
			return warn("Document or cursor changed. Paste the image again")
		end
		insert_image(document, result.stdout, mode)
	end
	local ok, err =
		pcall(vim.system, cmd, { timeout = 5000 }, vim.schedule_wrap(finish))
	if not ok then
		warn("Cannot read clipboard: " .. tostring(err))
	end
end

return M
