# mochimarkdown.nvim

## 安装

需要 Neovim 0.12+ 和 Tree-sitter 的 `markdown`、`markdown_inline` 解析器。核心编辑功能无需其他插件。使用 [lazy.nvim](https://github.com/folke/lazy.nvim) 时，将下面的配置加入插件列表。

```lua
return {
	{ "pyxyzc/mochimarkdown.nvim", lazy = false, opts = {} },
}
```

本地开发时，可以把上面的插件声明换成 `{ dir = "~/Code/mochimarkdown.nvim", lazy = false, opts = {} }`。使用其他插件管理器时，将插件加入 `runtimepath`，再调用 `require("mochimarkdown").setup()`。

## 许可证

[GPL-3.0-only](LICENSE)
