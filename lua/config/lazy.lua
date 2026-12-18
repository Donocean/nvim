local lazypath = vim.fn.stdpath("data") .. "/lazy/lazy.nvim"
if not vim.loop.fs_stat(lazypath) then
    vim.fn.system({
        "git",
        "clone",
        "--filter=blob:none",
        "https://github.com/folke/lazy.nvim.git",
        "--branch=stable", -- latest stable release
        lazypath,
    })
end
vim.opt.rtp:prepend(lazypath)

local function get_os()
    local os_name
    if vim.fn.has("macunix") == 1 then
        os_name = "macOS"
    elseif vim.fn.has("win32") == 1 or vim.fn.has("win64") == 1 then
        os_name = "Windows"
    elseif vim.fn.has("unix") == 1 then
        os_name = "Linux"
    else
        os_name = "Unknown"
    end
    return os_name
end

local current_os = get_os()

-- 精简模式（如机器人电脑）：创建 ~/.config/nvim/.lite 启用
local is_lite = vim.uv.fs_stat(vim.fn.stdpath("config") .. "/.lite") ~= nil
vim.g.nvim_lite = is_lite

-- 精简模式下跳过安装的单个插件（写仓库短名即可，如 "nvim-lspconfig"）
local lite_disabled = {
    -- LSP / 补全后端 / 格式化 / 大纲
    "nvim-lspconfig",
    "mason.nvim",
    "mason-lspconfig.nvim",
    "conform.nvim",
    "aerial.nvim",

    -- Treesitter（精简模式下直接使用 Neovim 内置高亮）
    "nvim-treesitter",
    "nvim-treesitter-textobjects",
    "nvim-treesitter-context",

    -- 其他可选（想在机器人上跳过时取消注释即可）
    -- "transfer.nvim",
    -- "overseer.nvim",
    -- "blink.cmp",
    -- "gitsigns.nvim",
}

-- 把 lite_disabled 中的插件标记为 enabled = false（lazy.nvim 不会克隆/安装/加载）
local function apply_lite_filter(specs)
    local disabled = {}
    for _, name in ipairs(lite_disabled) do
        disabled[name] = true
    end

    local function filter(t)
        if type(t) ~= "table" then
            return
        end
        if type(t[1]) == "string" then
            local short_name = t[1]:match("([^/]+)$")
            if disabled[short_name] then
                t.enabled = false
            end
            return
        end
        for _, item in ipairs(t) do
            filter(item)
        end
    end

    filter(specs)
end

-- 基本插件列表（所有机器都读取；精简模式下会被 lite_disabled 过滤）
local plugins = {
    require("plugins.ui"),
    require("plugins.colorscheme"),
    require("plugins.coding"),
    require("plugins.editor"),
    require("plugins.lsp"),
    require("plugins.treesitter"),
    require("plugins.flash"),
}

-- 仅完整模式安装的整组模块（非 .lite）
if not is_lite then
    vim.list_extend(plugins, {
        require("plugins.dap"),
        require("plugins.markdown"),
        require("plugins.latex"),
    })
else
    apply_lite_filter(plugins)
end

require("lazy").setup(
    plugins,
    {
        defaults = {
            --  all plugins lazy-loaded by default.
            lazy = true,
            -- have outdated releases, which may break your Neovim install.
            version = false, -- always use the latest git commit
            -- version = "*", -- try installing the latest stable version for plugins that support semver
        },
        git = {
            -- the way to use fastgit to clone plugins
            url_format = "https://github.com/%s.git",
        },
        performance = {
            rtp = {
                -- disable some rtp plugins
                disabled_plugins = {
                    "gzip",
                    "matchit",
                    -- "matchparen",
                    "netrwPlugin",
                    "tarPlugin",
                    "tohtml",
                    "tutor",
                    "zipPlugin",
                },
            },
        },
    })
