return {
    -- lspconfig
    {
        "neovim/nvim-lspconfig",
        event = "VeryLazy",
        dependencies = {
            "mason.nvim",
            "williamboman/mason-lspconfig.nvim",
        },
        ---@class PluginLspOpts
        opts = {
            -- options for vim.diagnostic.config()
            diagnostics = {
                underline = true,
                update_in_insert = false,
                virtual_text = {
                    spacing = 4,
                    source = "if_many",
                    prefix = "●",
                    -- this will set set the prefix to a function that returns the diagnostics icon based on the severity
                    -- this only works on a recent 0.10.0 build. Will be set to "●" when not supported
                    -- prefix = "icons",
                },
                severity_sort = true,
            },
            -- add any global capabilities here
            capabilities = {},

            -- options for vim.lsp.buf.format
            -- `bufnr` and `filter` is handled by the LazyVim formatter,
            -- but can be also overridden when specified
            format = {
                formatting_options = nil,
                timeout_ms = nil,
            },
            -- LSP Server Settings
            ---@type lspconfig.options
            servers = {
                lua_ls = {
                    -- mason = false, -- set to false if you don't want this server to be installed with mason
                    settings = {
                        Lua = {
                            workspace = {
                                checkThirdParty = false,
                            },
                            completion = {
                                callSnippet = "Replace",
                            },
                        },
                    },
                },
                clangd = {
                    mason = false,
                    cmd = {
                        "clangd",
                        "--header-insertion=never",
                    }
                },
                basedpyright = {},
                texlab = {},
            },
            -- you can do any additional lsp server setup here
            -- return true if you don't want this server to be setup with lspconfig
            ---@type table<string, fun(server:string, opts:_.lspconfig.options):boolean?>
            setup = {
                -- example to setup with clangd.nvim
                -- clangd = function(_, opts)
                --   require("clangd").setup({ server = opts })
                --   return true
                -- end,
                -- Specify * to use this function as a fallback for any server
                -- ["*"] = function(server, opts) end,
            },
        },
        ---@param opts PluginLspOpts
        config = function(_, opts)
            local Util = require("util")
            -- setup keymaps
            Util.on_attach(function(client, buffer)
                require("plugins.lsp.keymaps").on_attach(client, buffer)
            end)

            -- set diagnostics icons natively via vim.diagnostic.config
            local diag_icons = require("config.icons").icons.diagnostics
            opts.diagnostics.signs = {
                text = {
                    [vim.diagnostic.severity.ERROR] = diag_icons.Error,
                    [vim.diagnostic.severity.WARN] = diag_icons.Warn,
                    [vim.diagnostic.severity.HINT] = diag_icons.Hint,
                    [vim.diagnostic.severity.INFO] = diag_icons.Info,
                },
            }

            if type(opts.diagnostics.virtual_text) == "table" and opts.diagnostics.virtual_text.prefix == "icons" then
                opts.diagnostics.virtual_text.prefix = vim.fn.has("nvim-0.10.0") == 0 and "●"
                    or function(diagnostic)
                        local icons = require("config.icons").icons.diagnostics
                        for d, icon in pairs(icons) do
                            if diagnostic.severity == vim.diagnostic.severity[d:upper()] then
                                return icon
                            end
                        end
                    end
            end

            vim.diagnostic.config(vim.deepcopy(opts.diagnostics))

            if Util.diagnostics_enabled then
                vim.diagnostic.enable(true)
            else
                vim.diagnostic.enable(false)
            end

            local servers = opts.servers
            -- merge capabilities (blink.cmp adds its own when loaded)
            local has_blink, blink = pcall(require, "blink.cmp")
            local capabilities = vim.tbl_deep_extend(
                "force",
                {},
                vim.lsp.protocol.make_client_capabilities(),
                has_blink and blink.get_lsp_capabilities() or {},
                opts.capabilities or {}
            )

            local function configure_server(server)
                local server_opts = vim.tbl_deep_extend("force", {
                    capabilities = vim.deepcopy(capabilities),
                }, servers[server] or {})

                if opts.setup[server] then
                    if opts.setup[server](server, server_opts) then
                        return false
                    end
                elseif opts.setup["*"] then
                    if opts.setup["*"](server, server_opts) then
                        return false
                    end
                end
                vim.lsp.config(server, server_opts)
                return true
            end

            local function setup(server)
                if configure_server(server) then
                    vim.lsp.enable(server)
                end
            end

            -- get all the servers that are available through mason-lspconfig
            local have_mason, mlsp = pcall(require, "mason-lspconfig")
            local all_mslp_servers = {}
            if have_mason then
                all_mslp_servers = vim.tbl_keys(mlsp.get_mappings().lspconfig_to_package)
            end

            local ensure_installed = {} ---@type string[]
            for server, server_opts in pairs(servers) do
                if server_opts then
                    server_opts = server_opts == true and {} or server_opts
                    -- run manual setup if mason=false or if this is a server that cannot be installed with mason-lspconfig
                    if server_opts.mason == false or not vim.tbl_contains(all_mslp_servers, server) then
                        setup(server)
                    else
                        configure_server(server)
                        ensure_installed[#ensure_installed + 1] = server
                    end
                end
            end

            if have_mason then
                mlsp.setup({ ensure_installed = ensure_installed })
            end
        end,
    },

    -- cmdline tools and lsp servers
    {
        "williamboman/mason.nvim",
        cmd = "Mason",
        keys = { { "<leader>um", "<cmd>Mason<cr>", desc = "Mason" } },
        opts = {
            ensure_installed = {
                "shfmt",
                "ruff",
                "basedpyright",
                "clang-format",
                "cmake-language-server",
                "yamlfmt"
            },
        },
        ---@param opts MasonSettings | {ensure_installed: string[]}
        config = function(_, opts)
            require("mason").setup(opts)
            local mr = require("mason-registry")
            local function ensure_installed()
                for _, tool in ipairs(opts.ensure_installed) do
                    local p = mr.get_package(tool)
                    if not p:is_installed() then
                        p:install()
                    end
                end
            end
            if mr.refresh then
                mr.refresh(ensure_installed)
            else
                ensure_installed()
            end
        end,
    },

    -- formatters
    {
        "stevearc/conform.nvim",
        event = "VeryLazy",
        cmd = { "ConformInfo" },
        keys = {
            {
                "<leader>cf",
                function()
                    require("conform").format({ async = true, lsp_format = "fallback" })
                end,
                mode = { "n", "v" },
                desc = "Format File / Range",
            },
        },
        opts = function()
            local cfg_path = vim.fn.stdpath("config") .. "/lua/plugins/lsp/.clang-format"
            return {
                formatters_by_ft = {
                    c = { "clang_format" },
                    cpp = { "clang_format" },
                    python = { "ruff_format" },
                    yaml = { "yamlfmt" },
                    xml = { "xmllint" },
                },
                formatters = {
                    clang_format = {
                        prepend_args = { "--style=file:" .. cfg_path },
                    },
                    xmllint = {
                        args = { "--format", "-" },
                    },
                },
                format_on_save = function(bufnr)
                    if require("util").autoformat and vim.bo[bufnr].filetype ~= "bigfile" then
                        return { timeout_ms = 2000, lsp_format = "fallback" }
                    end
                end,
            }
        end,
    },

    -- code outline (lightweight replacement for lspsaga outline)
    {
        "stevearc/aerial.nvim",
        cmd = { "AerialToggle", "AerialOpen", "AerialNavToggle" },
        dependencies = {
            "nvim-treesitter/nvim-treesitter",
            "nvim-tree/nvim-web-devicons",
        },
        keys = {
            { "<leader>o", "<cmd>AerialToggle!<cr>", desc = "Outline (Aerial)" },
        },
        opts = {
            layout = {
                default_direction = "right",
                width = 28,
            },
            filter_kind = false,
        },
    },
}
