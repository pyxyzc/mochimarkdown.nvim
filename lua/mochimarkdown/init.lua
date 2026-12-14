-- SPDX-License-Identifier: GPL-3.0-only

local M = {}

---@class MochiMarkdownOptions
---@field prefix? string Prefix for normal and visual mappings (default "<leader>m").

---@param opts? MochiMarkdownOptions
function M.setup(opts)
	opts = opts or {}
	vim.validate("prefix", opts.prefix, "string", true)

	local function attach(buf)
		if not vim.b[buf].mochimarkdown_attached then
			require("mochimarkdown.keymaps").attach(buf, opts)
		end
	end

	vim.api.nvim_create_autocmd("FileType", {
		group = vim.api.nvim_create_augroup("MochiMarkdown", { clear = true }),
		pattern = "markdown",
		callback = function(event)
			attach(event.buf)
		end,
	})

	-- A plugin manager may call setup after the first FileType event.
	for _, buf in ipairs(vim.api.nvim_list_bufs()) do
		if vim.api.nvim_buf_is_loaded(buf) and vim.bo[buf].filetype == "markdown" then
			vim.api.nvim_buf_call(buf, function()
				attach(buf)
			end)
		end
	end
end

return M
