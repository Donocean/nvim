return {

    -- snippets
    {
        "L3MON4D3/LuaSnip",
        event = "InsertEnter",
        build = (not jit.os:find("Windows"))
            and "echo -e 'NOTE: jsregexp is optional, so not a big deal if it fails to build\n'; make install_jsregexp"
            or nil,
        opts = {
            history = true,
            delete_check_events = "TextChanged",
        },
        -- stylua: ignore
        keys = {
            {
                "<tab>",
                function()
                    return require("luasnip").jumpable(1) and "<Plug>luasnip-jump-next" or "<tab>"
                end,
                expr = true,
                silent = true,
                mode = "i",
            },
            { "<tab>",   function() require("luasnip").jump(1) end,  mode = "s" },
            { "<s-tab>", function() require("luasnip").jump(-1) end, mode = { "i", "s" } },
        },
        config = function()
            require("luasnip.loaders.from_snipmate").lazy_load()
        end
    },

    -- auto completion (Rust fuzzy matcher)
    {
        "saghen/blink.cmp",
        version = "1.*",
        event = "InsertEnter",
        opts = function()
            local kind_icons = {}
            for name, icon in pairs(require("config.icons").icons.kinds) do
                kind_icons[name] = vim.trim(icon)
            end
            return {
                enabled = function()
                    return vim.bo.filetype ~= "bigfile" and not vim.b.bigfile
                end,
                keymap = {
                    preset = "enter",
                    ["<C-j>"] = { "select_next", "fallback" },
                    ["<C-k>"] = { "select_prev", "fallback" },
                    ["<C-b>"] = { "scroll_documentation_up", "fallback" },
                    ["<C-f>"] = { "scroll_documentation_down", "fallback" },
                    ["<C-Space>"] = { "show", "show_documentation", "hide_documentation" },
                    ["<C-e>"] = { "hide", "fallback" },
                    ["<CR>"] = { "select_and_accept", "fallback" },
                    ["<Tab>"] = { "snippet_forward", "fallback" },
                    ["<S-Tab>"] = { "snippet_backward", "fallback" },
                },
                snippets = {
                    preset = "luasnip",
                },
                sources = {
                    default = { "lsp", "path", "snippets", "buffer" },
                },
                completion = {
                    documentation = {
                        auto_show = true,
                        auto_show_delay_ms = 200,
                    },
                    ghost_text = {
                        enabled = true,
                    },
                },
                appearance = {
                    nerd_font_variant = "mono",
                    kind_icons = kind_icons,
                },
                fuzzy = {
                    implementation = "prefer_rust_with_warning",
                },
                signature = {
                    enabled = true,
                },
            }
        end,
        opts_extend = { "sources.default" },
    },

    -- auto pairs
    {
        "echasnovski/mini.pairs",
        event = "VeryLazy",
        opts = {},
    },

    -- surround
    {
        "kylechui/nvim-surround",
        version = "*",
        event = "VeryLazy",
        opts = {},
    },

    -- Annotations generator
    {
        "danymat/neogen",
        cmd = "Neogen",
        keys = {
            {
                "<leader>cn",
                function()
                    require("neogen").generate()
                end,
                desc = "Generate Annotations (Neogen)",
            },
        },
        opts = function(_, opts)
            opts.snippet_engine = "luasnip"
        end,
    },

    -- multi cursor
    -- 1. select words with Ctrl-n
    -- 2. create cursors vertically with Ctrl-Down/Ctrl-Up
    -- 3. select one character at a time with Shift-Arrows
    -- 4. press "n" or "N" to get next/previous occurrence
    -- 5. press "[" or "]" to select next/previous cursor
    -- 6. press "q" or "Q" to skip and remove current and get next/previous occurrence
    -- 7. start insert mode with i,a,I,A
    {
        'mg979/vim-visual-multi',
        event = "VeryLazy"
    },

}
