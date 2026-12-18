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

-- 精简模式（如机器人电脑）：创建 ~/.config/nvim/.lite 即可跳过 dap/markdown/latex 等重插件
local is_lite = vim.uv.fs_stat(vim.fn.stdpath("config") .. "/.lite") ~= nil
vim.g.nvim_lite = is_lite

-- 基本插件列表（所有机器都安装）
local plugins = {
    require("plugins.ui"),
    require("plugins.colorscheme"),
    require("plugins.coding"),
    require("plugins.editor"),
    require("plugins.lsp"),
    require("plugins.treesitter"),
    require("plugins.flash"),
}

-- 仅完整模式安装的插件（非 .lite）
if not is_lite then
    vim.list_extend(plugins, {
        require("plugins.dap"),
        require("plugins.markdown"),
        require("plugins.latex"),
    })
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
