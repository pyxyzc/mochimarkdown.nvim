# mochimarkdown.nvim

Write Markdown in Neovim with live rendering.

- Press `Enter` to continue lists, tasks, and blockquotes.
- Use `Tab` and `Shift-Tab` to move between table cells or adjust list indentation.
- Follow links with `gx`, even when they point to a heading in another note.
- See formatted Markdown as you type with the optional [render-markdown.nvim integration](#rendering-and-focus-mode).

## Requirements

- Neovim 0.12 or later
- Tree-sitter parsers for `markdown` and `markdown_inline`

The core editing features work without any other plugins.

## Installation

Add this to your [lazy.nvim](https://github.com/folke/lazy.nvim) plugin list.

```lua
return {
	{ "pyxyzc/mochimarkdown.nvim", lazy = false, opts = {} },
}
```

For local development, replace `"pyxyzc/mochimarkdown.nvim"` with `dir = "~/Code/mochimarkdown.nvim"`.
With other plugin managers, add the plugin to `runtimepath` and call `require("mochimarkdown").setup()`.

Run `:checkhealth mochimarkdown` to check the parsers and optional plugins.
To try it out, open the [practice note](examples/markdown.md) in Neovim. Press `<leader>mx` on a task to toggle it,
then press `A` followed by `Enter` to add another task.

## Configuration

These are the defaults. With lazy.nvim, pass any overrides in `opts`.

```lua
require("mochimarkdown").setup({
	prefix = "<leader>m",
	map_cr = true,
	enter_fallback = nil,
})
```

- `prefix` sets the prefix for writing commands. If you set it to `"<localleader>m"`, press `<localleader>mx`
  to toggle a task.
- `map_cr` controls the `Enter` mapping in Markdown buffers. Set it to `false` if a completion plugin handles `Enter`.
  When there's nothing to confirm, have your Markdown mapping send `<Ignore><Plug>(MochiMarkdownEnter)`
  to continue lists and blockquotes.
- `enter_fallback` lets you customize how `Enter` inserts a regular newline. The default is Neovim's built-in behavior.
  A custom callback must return encoded keys, as in `function() return vim.keycode("<CR>") end`.
  With nvim-autopairs, the callback can return `require("nvim-autopairs").completion_confirm()`.

## Keymaps

These mappings apply only to Markdown buffers. They use your configured `<leader>` key, which defaults to `\`.
Long paragraphs wrap at the window edge without adding line breaks to the file.

Press `<leader>mb` on a word to bold it, or use `viw` first to see what Vim considers a word.
Vim groups consecutive Chinese characters together. To bold just `机器学习` in `我喜欢机器学习`,
place the cursor on `机` and press `v3l<leader>mb` with the default inclusive selection.

Use `v` to select text across lines or `V` to select whole lines. Inline styles apply separately
to the selected part of each line. For example, `V2j<leader>mb` bolds three lines. It skips blank
lines and code blocks, and keeps heading, list and quote markers outside the formatting.
If only some lines are bold, it bolds the rest. If all are bold, it removes the bold formatting.

Toggling an inline style or a blockquote returns you to Normal mode. Press `gv` to reselect the text
or `u` to undo the whole change.

| Key | Mode | Action |
| --- | --- | --- |
| `j` / `k` | Normal, Visual | Move by screen line. With a count, move by file line instead, as in `3j`. |
| `<leader>mo` | Normal | Pick a heading from the outline. Press `<C-o>` to jump back. |
| `<leader>m1` … `<leader>m6` / `<leader>m0` | Normal | Set the heading level or use `0` to remove the heading marker. On a blank line, setting a level starts Insert mode. |
| `<leader>mb` / `<leader>mi` | Normal, Visual | Toggle bold or italics on the current word, selected text or selected lines. |
| `<leader>me` / `<leader>ms` | Normal, Visual | Toggle inline code or strikethrough on the current word, selected text or selected lines. |
| `<leader>ml` | Normal, Visual | Turn the current word or a single-line selection into a link and place the cursor inside the parentheses. |
| `gx` | Normal | Open the link under the cursor. Supports relative paths and heading anchors. |
| `<leader>mq` | Visual | Add a blockquote level to the selected lines. If all lines are quoted, remove the outermost level. |
| `<leader>mc` | Normal, Visual | Insert a fenced code block or wrap the selected lines in one, then type the language name. |
| `<leader>mx` | Normal | Turn the current line into a task or toggle an existing task. |
| `<CR>` | Insert | Continue a list, task, or blockquote. Numbers increment and new tasks start unchecked. Press Enter on an empty item to exit. |
| `<leader>mt` | Normal | Insert a two-column table. Use a count to set the number of columns, as in `3<leader>mt`. |
| `<Tab>` / `<S-Tab>` | Insert | Move to the next or previous cell. Tab in the last cell adds a row. After a list marker, indent or unindent the item. Active snippet jumps take priority. |
| `<leader>mr` | Normal | Toggle live rendering in the current buffer. Requires render-markdown.nvim. |
| `<leader>md` | Normal, Visual | Toggle Neovim's `background` between light and dark for the whole session. The active selection stays in place. |
| `<leader>mz` | Normal | Toggle focus mode. Requires zen-mode.nvim. |

## Rendering and focus mode

[render-markdown.nvim](https://github.com/MeanderingProgrammer/render-markdown.nvim) keeps paragraphs formatted
as you move through them in Normal mode. Insert mode reveals the source on the current line and Visual mode
reveals it in the selection. Press `Esc` to return to the rendered text. The preset hides line numbers, signs,
and the cursor line highlight while rendering. Files larger than 2 MB skip rendering.

[zen-mode.nvim](https://github.com/folke/zen-mode.nvim) centers your text in a window up to 84 columns wide
and hides the tab line and status line. Use `<leader>mz` to return to the current note after following a link.

English prose wraps at word boundaries. A run of six Han or kana characters in the first 80 lines or on a line
you edit switches the note to screen-width wrapping. This keeps long Chinese phrases from leaving gaps at the
right edge. Wrapped lists and quotes keep their indentation. The file's line breaks stay intact.

Add either or both plugins to your lazy.nvim configuration. If you already use them, you can call
`render_opts()` or `zen_opts()` from your existing `opts` functions.

```lua
return {
	{
		"MeanderingProgrammer/render-markdown.nvim",
		event = "BufReadPre *.md,*.markdown,*.mdown,*.mkd",
		ft = "markdown",
		dependencies = { "nvim-tree/nvim-web-devicons" },
		opts = function()
			return require("mochimarkdown").render_opts()
		end,
	},
	{
		"folke/zen-mode.nvim",
		cmd = "ZenMode",
		opts = function()
			return require("mochimarkdown").zen_opts()
		end,
	},
}
```

If you use [Tokyo Night](https://github.com/folke/tokyonight.nvim), add this callback to your theme configuration
to keep heading, code, and link colors consistent between the source and rendered views.

```lua
require("tokyonight").setup({
	on_highlights = function(hl, colors)
		require("mochimarkdown").on_highlights(hl, colors)
	end,
})
```

## Tests

Run the smoke tests from the plugin root.

```sh
nvim --headless -u tests/minimal_init.lua -l tests/run.lua
```

For the full suite, install [plenary.nvim](https://github.com/nvim-lua/plenary.nvim).
The theme tests also need Tokyo Night and render-markdown.nvim. The focus test needs zen-mode.nvim.
The test runner looks for plugins in `stdpath("data")/lazy/` by default.

```sh
nvim --headless -u tests/minimal_init.lua -l tests/run.lua --plenary
```

## License

[GPL-3.0-only](LICENSE)
