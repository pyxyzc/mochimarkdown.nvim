-- SPDX-License-Identifier: GPL-3.0-only

local M = {}

local function integration(name, command)
	if
		vim.fn.exists(":" .. command) == 2
		or vim.api.nvim_get_runtime_file("lua/" .. name .. "/init.lua", false)[1]
	then
		vim.health.ok(name .. ".nvim")
	else
		vim.health.info(name .. ".nvim is optional and not currently loaded.")
	end
end

function M.check()
	local health = vim.health
	health.start("MochiMarkdown editing")
	if vim.fn.has("nvim-0.12") == 0 then
		health.error("Neovim 0.12 or newer is required.")
		return
	end
	for _, lang in ipairs({ "markdown", "markdown_inline", "html", "yaml" }) do
		local loaded, parser = pcall(vim.treesitter.language.add, lang)
		if loaded and parser then
			health.ok("Tree-sitter " .. lang)
		elseif lang == "markdown" or lang == "markdown_inline" then
			health.error("Install the Tree-sitter parser for " .. lang)
		else
			health.info("Optional Tree-sitter parser not installed: " .. lang)
		end
	end
	integration("render-markdown", "RenderMarkdown")
	integration("zen-mode", "ZenMode")

	health.start("Markdown screenshots and previews")
	local cmd = require("mochimarkdown.image").clipboard_command()
	if cmd and vim.fn.executable(cmd[1]) == 1 then
		health.ok("Clipboard helper found: " .. cmd[1])
	else
		health.warn(
			"No clipboard helper. Check Windows PowerShell, pngpaste, wl-paste or xclip."
		)
	end
	if vim.fn.executable("chafa") == 0 then
		health.warn(
			"Inline images require Chafa.",
			{ "Install chafa and add it to PATH." }
		)
		return
	end
	health.ok("Chafa: " .. vim.fn.exepath("chafa"))
	local backend = require("mochimarkdown.image_preview").backend()
	if backend == "sixel" then
		health.ok("SIXEL selected. Use Windows Terminal 1.22 or newer.")
	elseif backend == "symbols" then
		health.info(
			"Color block previews. For SIXEL, start nvim directly in Windows Terminal 1.22+."
		)
	else
		health.info(
			"Headless session. Run :checkhealth mochimarkdown in the terminal to see the selected backend."
		)
	end
end

return M
