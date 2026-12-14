-- SPDX-License-Identifier: GPL-3.0-only

vim.g.mapleader = " "
vim.o.loadplugins = false
vim.o.swapfile = false

-- Keep Neovim's bundled parsers and ftplugins, but exclude the user's config.
local config = vim.fn.stdpath("config")
vim.opt.runtimepath:remove({ config, config .. package.config:sub(1, 1) .. "after" })
vim.opt.runtimepath:prepend(vim.fn.getcwd())
