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
                    ["<C-p>"] = {
                        function(cmp)
                            if cmp.is_menu_visible() then
                                return cmp.select_prev()
                            end
                            return cmp.show()
                        end,
                        "fallback",
                    },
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
        config = function(_, opts)
            local pairs = require("mini.pairs")
            pairs.setup(opts)
            -- Wrap MiniPairs' global <CR> so even if blink.cmp's buffer-local <CR>
            -- is missing or dropped (e.g. after vim-visual-multi), Enter still accepts
            -- a visible completion menu instead of falling through to a newline.
            vim.keymap.set("i", "<CR>", function()
                local blink = package.loaded["blink.cmp"]
                if blink and blink.is_menu_visible() then
                    vim.schedule(function()
                        if not blink.select_and_accept() then
                            local key = vim.api.nvim_replace_termcodes("<CR>", true, false, true)
                            vim.api.nvim_feedkeys(key, "n", false)
                        end
                    end)
                    return ""
                end
                return pairs.cr()
            end, { expr = true, replace_keycodes = false, desc = "MiniPairs <CR> (blink.cmp accept)" })
        end,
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
        event = "VeryLazy",
        config = function()
            -- Wrap VM's buffer-local insert <CR> (I Return) so blink.cmp's menu
            -- can still be accepted with <CR> in multi-cursor insert mode while
            -- keeping VM's own multi-cursor newline when no menu is open.
            local function wrap_vm_cr()
                local buf = vim.api.nvim_get_current_buf()
                if vim.b[buf].visual_multi ~= 1 then
                    return
                end
                local m = vim.fn.maparg("<CR>", "i", false, true)
                if not m or vim.tbl_isempty(m) or m.buffer ~= 1 then
                    return
                end
                local desc = m.desc or ""
                if desc:find("blink", 1, true) or desc == "VM <CR> (with blink.cmp)" then
                    return
                end
                local function replay_vm_cr()
                    if m.callback then
                        if m.expr == 1 then
                            local res = m.callback()
                            if type(res) == "string" then
                                return m.replace_keycodes == 1
                                    and vim.api.nvim_replace_termcodes(res, true, false, true)
                                    or res
                            end
                            return ""
                        end
                        vim.schedule(m.callback)
                        return ""
                    end
                    if m.rhs then
                        if m.expr == 1 then
                            local res = vim.api.nvim_eval(m.rhs)
                            if type(res) == "string" then
                                return m.replace_keycodes == 1
                                    and vim.api.nvim_replace_termcodes(res, true, false, true)
                                    or res
                            end
                            return ""
                        end
                        local mode = m.noremap == 1 and "n" or "m"
                        vim.api.nvim_feedkeys(
                            vim.api.nvim_replace_termcodes(m.rhs, true, false, true),
                            mode,
                            false
                        )
                    end
                    return ""
                end

                vim.keymap.set("i", "<CR>", function()
                    local blink = package.loaded["blink.cmp"]
                    if blink and blink.is_menu_visible() then
                        vim.schedule(function()
                            if not blink.select_and_accept() then
                                local res = replay_vm_cr()
                                if type(res) == "string" and res ~= "" then
                                    vim.api.nvim_feedkeys(res, "n", false)
                                end
                            end
                        end)
                        return ""
                    end
                    return replay_vm_cr()
                end, { buffer = buf, expr = true, replace_keycodes = false, desc = "VM <CR> (with blink.cmp)" })
            end

            local group = vim.api.nvim_create_augroup("BlinkVisualMultiCR", { clear = true })
            vim.api.nvim_create_autocmd("User", {
                group = group,
                pattern = "visual_multi_start",
                callback = function()
                    vim.schedule(wrap_vm_cr)
                end,
            })
            vim.api.nvim_create_autocmd("InsertEnter", {
                group = group,
                callback = function()
                    if vim.b.visual_multi == 1 then
                        vim.schedule(wrap_vm_cr)
                    end
                end,
            })
        end,
    },

}
