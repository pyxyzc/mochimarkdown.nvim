-- SPDX-License-Identifier: GPL-3.0-only

local images = require("mochimarkdown.image_links")

describe("Markdown image discovery", function()
	local buf, base, files, dirs
	before_each(function()
		files, dirs = {}, {}
		buf = vim.api.nvim_create_buf(false, true)
		base = vim.fs.normalize(vim.fn.tempname() .. " 中文")
		vim.api.nvim_buf_set_name(buf, base .. "/notes.md")
		vim.bo[buf].filetype = "markdown"
	end)

	after_each(function()
		vim.api.nvim_buf_delete(buf, { force = true })
		for _, path in ipairs(files) do
			vim.fn.delete(path)
		end
		for i = #dirs, 1, -1 do
			vim.fn.delete(dirs[i], "d")
		end
	end)

	local function mkdir(relative)
		local path = base .. relative
		assert.equals(1, vim.fn.mkdir(path))
		dirs[#dirs + 1] = path
	end

	local function write(relative, line)
		local path = base .. relative
		assert.equals(0, vim.fn.writefile({ line or "" }, path))
		files[#files + 1] = path
	end

	it(
		"resolves visible links relative to the named buffer, in reading order",
		function()
			vim.api.nvim_buf_set_lines(buf, 0, -1, false, {
				"![](before.png)",
				'![截图](assets/一.png "title") ![](<assets/二 三.JPG>)',
				"> ![](./assets/%E5%9B%9B%20a.webp)",
				"![](after.png)",
			})
			assert.are.same({
				{ row = 1, path = base .. "/assets/一.png" },
				{ row = 1, path = base .. "/assets/二 三.JPG" },
				{ row = 2, path = base .. "/assets/四 a.webp" },
			}, images.find(buf, 1, 3))
			assert.are.same({}, images.find(buf, 2, 2))
		end
	)

	it("resolves Obsidian screenshots without treating dimensions as paths", function()
		vim.api.nvim_buf_set_lines(buf, 0, -1, false, {
			"![[Pasted image 20261120155054.png|1000]]",
			"![[./附件/截图 一.JPG|320x200]] ![图](assets/二.png) ![[三.webp]]",
			"![[outside.png]]",
		})
		assert.are.same({
			{ row = 0, path = base .. "/Pasted image 20261120155054.png" },
			{ row = 1, path = base .. "/附件/截图 一.JPG" },
			{ row = 1, path = base .. "/assets/二.png" },
			{ row = 1, path = base .. "/三.webp" },
		}, images.find(buf, 0, 2))
	end)

	it("skips literal, escaped and non-image wiki embeds", function()
		vim.api.nvim_buf_set_lines(buf, 0, -1, false, {
			"~~~markdown",
			"![[fenced.png|320x200]]",
			"~~~",
			"`![[inline.png]]` \\![[escaped.png|1000]] [[link.png]]",
			"![[https://example.org/a.png|400]] ![[//server/share/a.png]]",
			"![[notes.md]] ![[report.pdf|200]] ![[note|alias.png]]",
			"正文 ![[ok.png]]",
		})
		assert.are.same({
			{ row = 6, path = base .. "/ok.png" },
		}, images.find(buf, 0, 7))
	end)

	for _, location in ipairs({
		{ setting = "./图 片", dir = "/notes/图 片" },
		{ setting = "图 片", dir = "/图 片" },
		{ dir = "/notes/imgs" },
	}) do
		it(
			"resolves attachments in " .. location.dir .. " for preview and gx",
			function()
				mkdir("")
				mkdir("/notes")
				mkdir(location.dir)
				if location.setting then
					mkdir("/.obsidian")
					write(
						"/.obsidian/app.json",
						vim.json.encode({ attachmentFolderPath = location.setting })
					)
				end
				write(location.dir .. "/Pasted image.png")
				vim.api.nvim_buf_set_name(buf, base .. "/notes/read.md")
				vim.api.nvim_buf_set_lines(buf, 0, -1, false, {
					"![[Pasted image.png|1000]]",
					"![](<Pasted image.png>)",
				})
				local path = base .. location.dir .. "/Pasted image.png"
				assert.are.same({
					{ row = 0, path = path },
					{ row = 1, path = base .. "/notes/Pasted image.png" },
				}, images.find(buf, 0, 2))

				local open, opened = vim.ui.open, nil
				vim.ui.open = function(target)
					opened = target
					return {}
				end
				local ok, err = pcall(vim.api.nvim_buf_call, buf, function()
					vim.api.nvim_win_set_cursor(0, { 1, 21 })
					assert.is_true(require("mochimarkdown.link").open_under_cursor())
				end)
				vim.ui.open = open
				assert(ok, err)
				assert.equals(path, opened)
				write("/notes/Pasted image.png")
				assert.equals(
					base .. "/notes/Pasted image.png",
					images.find(buf, 0, 1)[1].path
				)
			end
		)
	end

	it("excludes code, escaped syntax and ordinary links", function()
		vim.api.nvim_buf_set_lines(buf, 0, -1, false, {
			"~~~markdown",
			"![](fenced.png)",
			"~~~",
			"~~~markdown_inline",
			"![](injected.png)",
			"~~~",
			"`![](inline.png)` [not image](link.png) \\![](escaped.png)",
			"",
			"    ![](indented.png)",
			"",
			"| 图 |",
			"| --- |",
			"| ![](assets/a\\(b\\).png) |",
		})
		assert.are.same({
			{ row = 12, path = base .. "/assets/a(b).png" },
		}, images.find(buf, 1, 13))
	end)

	it("handles absolute local files and reparses edited content", function()
		vim.api.nvim_buf_set_lines(buf, 0, -1, false, { "![](<" .. base .. "/x.png>)" })
		assert.are.same(
			{ { row = 0, path = base .. "/x.png" } },
			images.find(buf, 0, 1)
		)
		vim.api.nvim_buf_set_lines(buf, 0, -1, false, { "![](sub/../y.gif)" })
		assert.are.same(
			{ { row = 0, path = base .. "/y.gif" } },
			images.find(buf, 0, 1)
		)
	end)

	it("rejects external URIs, network shares, devices and non-images", function()
		local lines = {}
		for _, target in ipairs({
			"https://example.org/a.png",
			"https://example.org/../../a.png",
			"http%3A%2F%2Fexample.org/a.jpg",
			"file:///C:/example.png",
			"//server/share/a.png",
			[[\\server\share\a.png]],
			[[\\?\C:\a.png]],
			[[\\.\pipe\a.png]],
			"%5C%5Cserver%5Cshare%5Ca.png",
			"assets/NUL.png",
			"COM1.jpg",
			"img.png:stream.png",
			"img%00.png",
			"not-an-image.txt",
			"script.svg",
		}) do
			table.insert(lines, "![](" .. target .. ")")
			table.insert(lines, "")
		end
		table.insert(lines, "![](ok.png)")
		vim.api.nvim_buf_set_lines(buf, 0, -1, false, lines)
		assert.are.same({
			{ row = #lines - 1, path = base .. "/ok.png" },
		}, images.find(buf, 0, #lines))
	end)
end)
