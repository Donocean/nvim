# Neovim Config (Lua / Neovim 0.13+)

基于 Lua 和 [lazy.nvim](https://github.com/folke/lazy.nvim) 管理的个人 Neovim 配置。

## 环境要求

- Neovim `>= 0.13`
- `ripgrep` (`rg`)（用于 `snacks.picker` 搜索与 TODO 侧栏）
- `tree-sitter-cli`（仅完整模式编译 Treesitter parser 需要）
  - macOS: `brew install tree-sitter-cli`
  - Linux / Ubuntu: `cargo install --locked tree-sitter-cli`（确保 `~/.cargo/bin` 在 `PATH` 中）
- `clangd >= 12`（系统安装，完整模式 C/C++ 语义高亮如类成员变量需要 `semanticTokens`）
  - Ubuntu 20.04: 默认 `clangd-10` 不支持 LSP `semanticTokens`，需升级如 `sudo apt install -y clangd-12 && sudo ln -sf /usr/bin/clangd-12 /usr/bin/clangd`（或下载新版官方预编译包）

## 精简模式（`.lite`）

适合机器人电脑 / 低配 Linux 环境，跳过 LSP、Treesitter、DAP、Markdown/LaTeX 插件，直接使用 Neovim 内置高亮：

```sh
touch ~/.config/nvim/.lite
```

具体跳过列表在 [lua/config/lazy.lua](lua/config/lazy.lua) 的 `lite_disabled` 中维护。

## TODO 侧栏与搜索

基于现有 `snacks.nvim` + `ripgrep` 实现（[lua/util/todo.lua](lua/util/todo.lua)），零新增插件：

- **匹配规则**：仅识别 `snippets/*.snippets` 中的 `todo` 注释格式：
  - `c` / `cpp`: `/* TODO: ... */`
  - `cmake` / `make` / `python` / `sh`: `# TODO: ...`
  - `lua`: `-- TODO: ...`
  - `markdown`: `<!-- TODO: ... -->`
  - `tex`: `% TODO: ...`
- **快捷键**：
  - `<leader>t`: 开关右侧 TODO 侧栏（按文件分组并显示文件图标，与 `<leader>o` 互斥）
  - `<leader>ft`: 用 picker 模糊搜索 `cwd` 下所有匹配的 TODO 并跳转
  - 侧栏内：`<CR>` / `<leader>` 跳转、`d` 将该行 `TODO` 改为 `DONE` 并刷新、`u` 撤销上一次 `d`、`r` 刷新、`<a-p>` 临时预览、`q` / `<Esc>` 关闭

## 插件列表（`lua/plugins/`）

共 35 个插件（含 `lazy.nvim`）：

### Coding (`coding.lua`)

- `blink.cmp`: 补全引擎（Rust fuzzy matcher）
- `LuaSnip`: 代码片段（`snippets/*.snippets`，均含 `todo` 片段）
- `mini.pairs`: 自动括号配对
- `nvim-surround`: 包裹符号编辑
- `neogen`: 文档注释生成
- `vim-visual-multi`: 多光标编辑

### Editor (`editor.lua`)

- `oil.nvim`: 以 buffer 方式管理文件（`<leader>e`）
- `which-key.nvim`: 按键提示
- `gitsigns.nvim`: Git 变更标记与 hunk 操作
- `flash.nvim`: 快速跳转（`q` / `R`）
- `overseer.nvim`: 任务运行（`<leader>pp` 等）
- `transfer.nvim`: 基于 rsync + OpenSSH 的远程同步（`<leader>fs` / `fu` / `fd` / `fD` / `fc`）

### UI (`ui.lua`)

- `snacks.nvim`: 仅启用 `picker`（模糊查找）、`indent`（缩进参考线）、`words`（同名符号高亮，`[r`/`]r`）、`input`（输入框）
- `bufferline.nvim`: 标签栏（打开 `oil` 时自动隐藏，与 `lualine` 一致）
- `lualine.nvim`: 状态栏
- `nvim-web-devicons`: 文件图标

### LSP / Format / Outline (`lsp/`)

- `nvim-lspconfig`: LSP 配置（Neovim 0.13 `vim.lsp.config` / `vim.lsp.enable`；所有 LSP 支持定义处按 `gd` 自动触发 `gr`；`c`/`cpp` 且 `clangd` attach 后绑定 `<leader>h` 调用 `LspClangdSwitchSourceHeader`；`VeryLazy` 后为已加载 buffer 补发 `nvim.lsp.enable` 的 `FileType`）
- `mason.nvim` & `mason-lspconfig.nvim`: LSP / 工具安装管理
- `conform.nvim`: 代码格式化
- `aerial.nvim`: 代码大纲（`<leader>o` 开关，与 `<leader>t` 互斥；窗口内 `<CR>` / `<leader>` 跳转）

### Colorscheme (`colorscheme.lua`)

- `everforest`（默认）
- `gruvbox-material`
- `rose-pine`

### Treesitter (`treesitter.lua`)

- `nvim-treesitter` (`main` 分支): 语法高亮（C++ 延迟至 `vim.schedule` 以加速启动）
- `nvim-treesitter-textobjects` (`main` 分支): 函数/类文本对象（`af`/`if`/`ac`/`ic`）
- `nvim-treesitter-context`: 顶部作用域上下文

### DAP / Markdown / LaTeX（完整模式）

- `dap.lua`: `nvim-dap`、`nvim-dap-ui`、`nvim-dap-virtual-text`、`nvim-nio`
- `markdown.lua`: `render-markdown.nvim`、`vim-table-mode`
- `latex.lua`: `vimtex`

## Neovim 0.13 原生能力

部分旧插件已由内置功能替代：

- 注释：`gc` / `gcc`（替代 `mini.comment`）
- 多光标：`Q` / `zq`（仍保留 `vim-visual-multi`）
- 文件自动重载：内置 `autoread`
- 搜索高亮自动取消：`vim.on_key`（`lua/config/autocmds.lua`，替代 `auto-hlsearch.nvim`）
- 大文件优化：基于 `vim.uv.fs_stat` + 长行检测，自动关闭高亮/Treesitter/诊断/gitsigns/配对（`lua/config/autocmds.lua`）
