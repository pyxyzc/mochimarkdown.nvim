-- SPDX-License-Identifier: GPL-3.0-only

local M = {}
local GROUP = "MochiMarkdownWindows"

local WINDOW_GROUPS = {
	Normal = "MarkdownNormal",
	NormalNC = "MarkdownNormal",
	EndOfBuffer = "MarkdownEndOfBuffer",
	Visual = "MarkdownVisual",
	WinSeparator = "MarkdownWinSeparator",
}

-- 'linebreak' can leave half a line empty before a long run of Han text.
-- Decide once per note, including notes that start out empty.
local CJK_RUN = [[[一-鿿㐀-䶿ぁ-ヿ]\{6}]]

local function detect_cjk(event)
	if vim.fn.match(vim.api.nvim_get_current_line(), CJK_RUN) < 0 then
		return
	end
	vim.b[event.buf].mochimarkdown_cjk = true
	for _, win in ipairs(vim.fn.win_findbuf(event.buf)) do
		vim.wo[win][0].linebreak = false
	end
	return true
end

local function set_backdrop(markdown)
	local backdrop = vim.w.mochimarkdown_backdrop
	if backdrop and vim.api.nvim_win_is_valid(backdrop) then
		local target = markdown and "MarkdownNormal" or "ZenBg"
		vim.wo[backdrop][0].winhighlight = "NormalFloat:"
			.. target
			.. ",EndOfBuffer:"
			.. target
		return true
	end
	return false
end

local function set_window(markdown)
	local groups = vim.opt_local.winhighlight:get()
	local changed = set_backdrop(markdown)
	if changed then
		groups.NormalFloat = markdown and "MarkdownNormal" or "Normal"
		groups.EndOfBuffer = markdown and "MarkdownEndOfBuffer" or "Normal"
	end
	if markdown then
		vim.cmd("setlocal wrap breakindent breakindentopt=list:-1 foldcolumn=0")
		vim.opt_local.linebreak = not vim.b.mochimarkdown_cjk
	else
		vim.cmd("setlocal wrap< linebreak< breakindent< breakindentopt< foldcolumn<")
	end
	for group, name in pairs(WINDOW_GROUPS) do
		if markdown and not groups[group] then
			groups[group] = name
			changed = true
		elseif not markdown and groups[group] == name then
			groups[group] = nil
			changed = true
		end
	end
	if changed then
		vim.opt_local.winhighlight = groups
	end
end

function M.apply()
	set_window(true)
end

-- Zen creates two floats. Keep the margins the same color as the writing area.
function M.zen_open(win)
	for _, other in ipairs(vim.api.nvim_tabpage_list_wins(0)) do
		if vim.bo[vim.api.nvim_win_get_buf(other)].filetype == "zenmode-bg" then
			vim.w[win].mochimarkdown_backdrop = other
			break
		end
	end
	if vim.bo.filetype == "markdown" then
		M.apply()
	end
end

function M.toggle_zen()
	local win = vim.api.nvim_get_current_win()
	local buf = vim.api.nvim_get_current_buf()
	local cursor = vim.api.nvim_win_get_cursor(win)
	vim.cmd.ZenMode()
	if
		vim.api.nvim_win_is_valid(win)
		or not vim.api.nvim_buf_is_valid(buf)
		or vim.api.nvim_get_current_buf() == buf
	then
		return
	end
	-- After :edit inside Zen, its parent still shows the old note. Keep
	-- the new note and position without inheriting the float's decorations.
	local highlights, fill = vim.wo.winhighlight, vim.wo.fillchars
	vim.api.nvim_set_current_buf(buf)
	if vim.opt_local.winhighlight:get().FloatBorder == "ZenBorder" then
		vim.opt_local.winhighlight = highlights
		vim.opt_local.fillchars = fill
		M.apply()
	end
	vim.api.nvim_win_set_cursor(0, cursor)
end

local function restore()
	set_window(false)
end

-- Reset every split before the next ftplugin sets its own window options.
-- The user may have provided both highlight groups, so do not rely on them here.
function M.reset()
	vim.api.nvim_clear_autocmds({ group = GROUP, buffer = 0 })
	vim.b.mochimarkdown_cjk = nil
	for _, win in ipairs(vim.fn.win_findbuf(vim.api.nvim_get_current_buf())) do
		vim.api.nvim_win_call(win, restore)
	end
end

function M.update(buf)
	vim.api.nvim_clear_autocmds({ group = GROUP, buffer = buf })
	local lines = vim.api.nvim_buf_get_lines(buf, 0, 80, false)
	vim.b[buf].mochimarkdown_cjk = vim.fn.match(lines, CJK_RUN) >= 0
	if not vim.b[buf].mochimarkdown_cjk then
		vim.api.nvim_create_autocmd({ "TextChanged", "TextChangedI" }, {
			group = GROUP,
			buffer = buf,
			callback = detect_cjk,
		})
	end
	for _, win in ipairs(vim.fn.win_findbuf(buf)) do
		vim.api.nvim_win_call(win, M.apply)
	end
end

local function defaults()
	for group, name in pairs(WINDOW_GROUPS) do
		if group ~= "NormalNC" then
			vim.api.nvim_set_hl(0, name, { default = true, link = group })
		end
	end
end

local function refresh()
	if vim.bo.filetype == "markdown" then
		M.apply()
	elseif vim.w.mochimarkdown_backdrop then
		set_backdrop(false)
	elseif vim.wo.winhighlight ~= "" then
		-- A hidden buffer may have changed filetype in a different split.
		local groups = vim.opt_local.winhighlight:get()
		for name, target in pairs(WINDOW_GROUPS) do
			if groups[name] == target then
				restore()
				break
			end
		end
	end
end

function M.setup()
	local group = vim.api.nvim_create_augroup(GROUP, { clear = true })
	-- Keep selections visible if another colorscheme is loaded while reading a note.
	defaults()
	vim.api.nvim_create_autocmd("ColorScheme", { group = group, callback = defaults })
	vim.api.nvim_create_autocmd("BufWinEnter", {
		group = group,
		callback = function()
			-- Zen resets its float highlights later in this same event.
			if vim.w.mochimarkdown_backdrop then
				local win = vim.api.nvim_get_current_win()
				vim.schedule(function()
					if vim.api.nvim_win_is_valid(win) then
						vim.api.nvim_win_call(win, refresh)
					end
				end)
			else
				refresh()
			end
		end,
	})
end

return M
