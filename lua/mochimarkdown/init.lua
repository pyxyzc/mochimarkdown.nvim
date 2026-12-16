-- SPDX-License-Identifier: GPL-3.0-only

local M = {}

---@class MochiMarkdownOptions
---@field prefix? string Prefix for normal and visual mappings (default "<leader>m").
---@field map_cr? boolean Map Enter locally. The <Plug> mapping is always available.
---@field enter_fallback? fun(): string Encoded keys for an ordinary Enter.

---@param opts? MochiMarkdownOptions
function M.setup(opts)
	opts = opts or {}
	vim.validate("prefix", opts.prefix, "string", true)
	vim.validate("map_cr", opts.map_cr, "boolean", true)
	vim.validate("enter_fallback", opts.enter_fallback, "function", true)

	local window = require("mochimarkdown.window")
	window.setup()
	local group = vim.api.nvim_create_augroup("MochiMarkdown", { clear = true })
	local highlights = require("mochimarkdown.highlights")
	highlights.apply()
	vim.api.nvim_create_autocmd(
		"ColorScheme",
		{ group = group, callback = highlights.apply }
	)

	local function attach(buf)
		if not vim.b[buf].mochimarkdown_attached then
			require("mochimarkdown.keymaps").attach(buf, opts)
		end
		window.update(buf)
	end

	vim.api.nvim_create_autocmd("FileType", {
		group = group,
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

-- Keep optional integrations on their own load schedules.
function M.render_opts()
	return require("mochimarkdown.integrations").render_opts()
end

function M.zen_opts()
	return require("mochimarkdown.integrations").zen_opts()
end

return M
