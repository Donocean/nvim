return {
    -- nvim-treesitter (main 分支，需要 Neovim >= 0.12 且 runtime 目录完整)
    -- 依赖工具：tree-sitter-cli (>= 0.26.1)、C 编译器、tar、curl
    --
    -- [macOS]: brew install tree-sitter-cli
    --
    -- [Ubuntu 20.04（glibc 2.31，预编译包/Mason 通常报 GLIBC_2.32+ not found）]
    --   1. sudo apt install -y build-essential curl tar
    --   2. 安装 Rust（如未安装）:
    --      curl --proto '=https' --tlsv1.2 -sSf https://sh.rustup.rs | sh
    --      source "$HOME/.cargo/env"
    --   3. 本地源码编译安装（确保 ~/.cargo/bin 在 PATH 中）:
    --      1. cargo install --locked tree-sitter-cli
    --      2. echo 'export PATH="$HOME/.cargo/bin:$PATH"' >> ~/.zshrc
    --      3. tree-sitter --version   # 确认 >= 0.26.1
    --   4. 启动 Neovim 自动安装 parser，或手动执行 :TSUpdate
    --
    -- [未安装 tree-sitter-cli 的机器（如精简机器人环境）]
    --   不会报错；c/lua/markdown 等使用 Neovim 自带 parser，其余语言自动回退内置 syntax 高亮
    {
        "nvim-treesitter/nvim-treesitter",
        version = false, -- last release is way too old and doesn't work on Windows
        branch = "main",
        lazy = false, -- main branch does not support lazy-loading
        build = ":TSUpdate",
        opts = {
            ensure_installed = {
                "c",
                "cpp",
                "python",
                "doxygen",
                "lua",
                "markdown",
                "markdown_inline",
                "make",
                "cmake",
                "matlab",
                "yaml",
                "json",
                "xml",
            },
        },
        config = function(_, opts)
            local ts = require("nvim-treesitter")
            ts.setup()

            if type(opts.ensure_installed) == "table" and vim.fn.executable("tree-sitter") == 1 then
                vim.schedule(function()
                    local installed = {}
                    for _, lang in ipairs(ts.get_installed()) do
                        installed[lang] = true
                    end
                    local missing = {}
                    local added = {}
                    for _, lang in ipairs(opts.ensure_installed) do
                        if not added[lang] and not installed[lang] then
                            added[lang] = true
                            missing[#missing + 1] = lang
                        end
                    end
                    if #missing > 0 then
                        ts.install(missing)
                    end
                end)
            end

            vim.api.nvim_create_autocmd("FileType", {
                callback = function(args)
                    if vim.bo[args.buf].filetype == "bigfile" or vim.b[args.buf].bigfile then
                        return
                    end
                    local lang = vim.treesitter.language.get_lang(vim.bo[args.buf].filetype)
                    if not lang then
                        return
                    end
                    local function start_ts()
                        if not vim.api.nvim_buf_is_valid(args.buf) then
                            return
                        end
                        if vim.bo[args.buf].filetype == "bigfile" or vim.b[args.buf].bigfile then
                            return
                        end
                        local ok, query = pcall(vim.treesitter.query.get, lang, "highlights")
                        if ok and query then
                            pcall(vim.treesitter.start, args.buf, lang)
                        end
                    end
                    -- cpp query compilation takes ~215ms on cold start; defer past first paint
                    -- (Neovim built-in syntax=cpp renders frame 1 immediately, then upgrades cleanly)
                    if lang == "cpp" then
                        vim.schedule(start_ts)
                    else
                        start_ts()
                    end
                end,
            })
        end,
    },
    -- treesitter textobjects
    {
        "nvim-treesitter/nvim-treesitter-textobjects",
        branch = "main",
        event = "VeryLazy",
        dependencies = {
            "nvim-treesitter/nvim-treesitter",
        },
        init = function()
            -- Disable built-in ftplugin mappings to avoid conflicts
            vim.g.no_plugin_maps = true
        end,
        config = function()
            require("nvim-treesitter-textobjects").setup({
                select = {
                    lookahead = true,
                },
            })

            local select = require("nvim-treesitter-textobjects.select")
            local keymaps = {
                ["af"] = { query = "@function.outer", desc = "Select outer part of a function region" },
                ["if"] = { query = "@function.inner", desc = "Select inner part of a function region" },
                ["ac"] = { query = "@class.outer", desc = "Select outer part of a class region" },
                ["ic"] = { query = "@class.inner", desc = "Select inner part of a class region" },
            }
            for key, mapping in pairs(keymaps) do
                vim.keymap.set({ "x", "o" }, key, function()
                    select.select_textobject(mapping.query, "textobjects")
                end, { desc = mapping.desc })
            end
        end,
    },
    -- treesitter context
    {
        "nvim-treesitter/nvim-treesitter-context",
        event = "VeryLazy",
        keys = {
            {
                "[c",
                function()
                    require("treesitter-context").go_to_context()
                end,
                silent = true,
                mode = "n",
            },
        },
        opts = {
            enable = true,            -- Enable this plugin (Can be enabled/disabled later via commands)
            max_lines = 6,            -- How many lines the window should span. Values <= 0 mean no limit.
            min_window_height = 0,    -- Minimum editor window height to enable context. Values <= 0 mean no limit.
            line_numbers = true,
            multiline_threshold = 20, -- Maximum number of lines to collapse for a single context line
            trim_scope = 'outer',     -- Which context lines to discard if `max_lines` is exceeded. Choices: 'inner', 'outer'
            mode = 'cursor',          -- Line used to calculate context. Choices: 'cursor', 'topline'
            -- Separator between context and content. Should be a single character string, like '-'.
            -- When separator is set, the context will only show up when there are at least 2 lines above cursorline.
            separator = nil,
            zindex = 20,     -- The Z-index of the context window
            on_attach = nil, -- (fun(buf: integer): boolean) return false to disable attaching
        },
        config = function(_, opts)
            require("treesitter-context").setup(opts)
        end,
    },
}
