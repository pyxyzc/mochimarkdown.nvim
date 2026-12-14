# mochimarkdown.nvim

在 Neovim 里写 Markdown。按回车续写列表和引用，按 Tab 跳到下一个单元格，用 `gx` 跳转到另一篇笔记的标题。也可以把剪贴板截图存到笔记旁边，在正文里预览。

## 安装

需要 Neovim 0.12+ 和 Tree-sitter 的 `markdown`、`markdown_inline` 解析器。核心编辑功能无需其他插件。使用 [lazy.nvim](https://github.com/folke/lazy.nvim) 时，将下面的配置加入插件列表。

```lua
return {
	{ "pyxyzc/mochimarkdown.nvim", lazy = false, opts = {} },
}
```

本地开发时，可以把上面的插件声明换成 `{ dir = "~/Code/mochimarkdown.nvim", lazy = false, opts = {} }`。使用其他插件管理器时，将插件加入 `runtimepath`，再调用 `require("mochimarkdown").setup()`。

打开[写作练习页](examples/markdown.md)，在任务上按 `<leader>mx` 切换状态，按 `A` 再回车添加下一项。运行 `:checkhealth mochimarkdown` 检查解析器、剪贴板和图片预览环境。

## 配置

默认选项如下。使用 lazy.nvim 时可直接把选项写入上面的 `opts`。

```lua
require("mochimarkdown").setup({
	prefix = "<leader>m",
	map_cr = true,
	enter_fallback = nil,
})
```

- `prefix` 指定写作快捷键的前缀。例如改为 `"<localleader>m"` 后，切换任务状态使用 `<localleader>mx`。
- `map_cr` 控制是否在 Markdown 缓冲区映射回车。如果补全插件已接管回车，可设为 `false`。处理完补全后，在 Markdown 中将回车交给 `<Ignore><Plug>(MochiMarkdownEnter)`，仍能续写列表和引用。
- `enter_fallback` 是普通换行的回调。默认使用原生回车。自定义回调需要返回已编码的按键串，例如 `function() return vim.keycode("<CR>") end`。使用 nvim-autopairs 时，可返回 `require("nvim-autopairs").completion_confirm()`。

## 快捷键

快捷键只在 Markdown 缓冲区生效。`<leader>` 沿用你的配置，Neovim 默认使用反斜杠。长段落按窗口宽度折行，文件内容保持不变。

| 按键 | 模式 | 用法 |
| --- | --- | --- |
| `j` / `k` | 普通、可视 | 按屏幕行移动。带计数时按文件行移动，如 `3j` |
| `<leader>mo` | 普通 | 搜索文档大纲并跳转。`<C-o>` 返回 |
| `<leader>m1` … `<leader>m6` / `<leader>m0` | 普通 | 设置标题级别或还原正文。在空行设置标题后可直接输入 |
| `<leader>mb` / `<leader>mi` | 普通、可视 | 切换当前词或单行选区的粗体、斜体 |
| `<leader>me` / `<leader>ms` | 普通、可视 | 切换行内代码、删除线 |
| `<leader>ml` | 普通、可视 | 把当前词或单行选区变成链接，光标进入圆括号 |
| `gx` | 普通 | 打开光标下的链接或图片，支持相对路径和标题锚点 |
| `<leader>mq` | 可视 | 为选中的行添加一级引用，整段已引用时移除最外层引用 |
| `<leader>mc` | 普通、可视 | 插入空代码块，或用代码块包裹选中行并输入语言名 |
| `<leader>mx` | 普通 | 把当前行变成任务，再按切换完成状态 |
| `<CR>` | 插入 | 续写列表、任务和引用。编号递增，新任务重置为未完成，空项回车退出 |
| `<leader>mt` | 普通 | 插入两列表格。用计数指定列数，如 `3<leader>mt` |
| `<Tab>` / `<S-Tab>` | 插入 | 在表格中前进或后退一格，末格前进新增行。在列表标记后调整缩进。活动代码片段优先 |
| `<leader>mp` / `<M-p>` | 普通 / 插入 | 粘贴剪贴板截图，并输入图片说明 |
| `<leader>mr` | 普通 | 切换排版与源码，需要 render-markdown.nvim |
| `<leader>mv` | 普通 | 单独显示或隐藏当前文档的行内图片，需要排版和 Chafa |
| `<leader>mz` | 普通 | 切换专注写作模式，需要 zen-mode.nvim |

## 排版和专注写作

按需将以下声明加入同一个 lazy.nvim 插件列表。若已配置这些插件，可在原有的 `opts` 中使用相应函数，保留图片预览所需的 `on.render` 和 `on.clear` 回调。

```lua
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
```

[render-markdown.nvim](https://github.com/MeanderingProgrammer/render-markdown.nvim) 在编辑区直接排版，光标所在行或选区显示源码。默认跳过超过 2 MB 的文件。[Zen Mode](https://github.com/folke/zen-mode.nvim) 将正文居中，宽度设为 96 列，并隐藏行号和侧栏。

使用 [Tokyo Night](https://github.com/folke/tokyonight.nvim) 时，可将下面的回调加入主题配置，让标题、代码、链接等元素在源码和排版视图中使用一致的配色。

```lua
on_highlights = function(hl, colors)
	require("mochimarkdown").on_highlights(hl, colors)
end,
```

## 截图与图片预览

1. 打开有文件名、可编辑的 Markdown 文档。复制一张图片，Windows 下可用 `Win+Shift+S` 截图。
2. 普通模式按 `<leader>mp` 或插入模式按 `Alt+p`。插件在文档旁的 `assets/` 目录保存 PNG，并插入相对链接。光标进入 `![]` 的方括号后可输入说明。
3. 在图片说明上按 `gx` 打开原图。撤销链接时，磁盘上的 PNG 会保留。

粘贴使用 Windows 自带的 Windows PowerShell、macOS 的 `pngpaste` 或 Linux 的 `wl-paste` / `xclip`。

要在正文中预览图片，请配置上述排版插件并安装 [Chafa](https://hpjansson.org/chafa/)。
在 Windows Terminal 1.22+ 中直接启动 Neovim 可使用 SIXEL，其他环境使用彩色字符缩略图。需要强制使用字符预览时，在配置中设置 `vim.g.markdown_image_backend = "symbols"`。

- 支持 `![说明](assets/image.png)` 和 Obsidian 的 `![[截图.png|1000]]`。尺寸后缀不计入文件名，预览按窗口大小缩放。
- 查找 Obsidian 附件时，依次尝试笔记所在目录、库设置的附件目录、库根目录和笔记旁的 `imgs/`、`assets/`、`images/`、`attachments/`。
- 预览跟随当前编辑窗口和排版开关，跳过代码示例、远程图片和超过 24 MiB 的文件。预览使用虚拟行，不会写入文档。

## 测试

在插件根目录运行无头测试。

```sh
nvim --headless -u tests/minimal_init.lua -l tests/run.lua
```

安装 [plenary.nvim](https://github.com/nvim-lua/plenary.nvim) 后可运行完整测试。默认从 `stdpath("data")/lazy/` 查找本地依赖。主题集成测试还需安装 Tokyo Night 和 render-markdown.nvim。

```sh
nvim --headless -u tests/minimal_init.lua -l tests/run.lua --plenary
```

## 许可证

[GPL-3.0-only](LICENSE)
