return {

    -- bufferline
    {
        "akinsho/bufferline.nvim",
        event = "VeryLazy",
        keys = {
            { "<leader>bp", "<cmd>BufferLineTogglePin<cr>",            desc = "Toggle pin" },
            { "<leader>bP", "<cmd>BufferLineGroupClose ungrouped<cr>", desc = "Close non-pinned buffers" },
            { "<leader>bo", "<cmd>BufferLineCloseOthers<cr>",          desc = "Close all buffer but this" },
        },
        opts = {
            options = {
                always_show_bufferline = false,
                auto_toggle_bufferline = false,
                -- no buffer close icon
                buffer_close_icon = ' ',
            },
        },
        config = function(_, opts)
            require("bufferline").setup(opts)
            local function update_showtabline()
                local show = vim.bo.filetype ~= "oil" and #vim.fn.getbufinfo({ buflisted = 1 }) > 1
                local target = show and 2 or 0
                if vim.o.showtabline ~= target then
                    vim.o.showtabline = target
                end
            end
            local group = vim.api.nvim_create_augroup("BufferlineHideOnOil", { clear = true })
            vim.api.nvim_create_autocmd({ "BufEnter", "BufAdd", "BufDelete", "FileType", "TabEnter" }, {
                group = group,
                callback = function()
                    vim.schedule(update_showtabline)
                end,
            })
            update_showtabline()
        end,
    },

    -- statusline
    {
        "nvim-lualine/lualine.nvim",
        event = "VeryLazy",
        opts = function()
            local icons = require("config.icons").icons
            local Util = require("util")

            return {
                options = {
                    theme = "auto",
                    globalstatus = true,
                    disabled_filetypes = { statusline = { "oil" } },
                },
                sections = {
                    lualine_a = { "mode" },
                    lualine_b = { "branch" },
                    lualine_c = {
                        {
                            "diagnostics",
                            symbols = {
                                error = icons.diagnostics.Error,
                                warn = icons.diagnostics.Warn,
                                info = icons.diagnostics.Info,
                                hint = icons.diagnostics.Hint,
                            },
                        },
                        {
                            "filetype",
                            icon_only = true,
                            separator = "",
                            padding = { left = 1, right = 0 },
                        },
                        { "filename", path = 1, symbols = { modified = "  ", readonly = "", unnamed = "" } },
                    },
                    lualine_x = {
                        {
                            require("lazy.status").updates,
                            cond = require("lazy.status").has_updates,
                            color = Util.fg("Special"),
                        },
                        {
                            "diff",
                            symbols = {
                                added = icons.git.added,
                                modified = icons.git.modified,
                                removed = icons.git.removed,
                            },
                        },
                        {
                            function()
                                local conda_env = vim.fn.getenv("CONDA_DEFAULT_ENV")
                                if vim.bo.filetype == "python" and conda_env and conda_env ~= "" then
                                    local conda_icon = "  "
                                    return conda_icon .. conda_env
                                else
                                    return ""
                                end
                            end,

                            color = Util.fg("Blue"),
                            padding = { left = 1, right = 1 },
                        },
                    },
                    lualine_y = {
                        { "progress", separator = " ",                  padding = { left = 1, right = 0 } },
                        { "location", padding = { left = 0, right = 1 } },
                    },
                    lualine_z = {
                        {
                            function()
                                local enc = vim.bo.fileencoding
                                if enc == "" then
                                    enc = vim.o.encoding
                                end
                                return "󰈡 " .. string.upper(enc)
                            end,
                        },
                    },
                },
                extensions = { "lazy" },
            }
        end,
    },

    -- icons
    { "nvim-tree/nvim-web-devicons", lazy = true },

    -- lightweight snacks.nvim (only enable picker, indent, words, input)
    {
        "folke/snacks.nvim",
        priority = 1000,
        lazy = false,
        init = function()
            -- 让 picker 标题里的 (show Hidden) 等 toggle 直接链接到 FloatTitle（Files 实际使用的 bg/高亮），
            -- 不受懒加载顺序和主题切换影响
            local function sync_toggle_hl()
                vim.api.nvim_set_hl(0, "SnacksPickerToggle", { link = "FloatTitle" })
                vim.api.nvim_set_hl(0, "SnacksPickerToggleHidden", { link = "FloatTitle" })
            end
            sync_toggle_hl()
            local group = vim.api.nvim_create_augroup("SnacksPickerToggleHl", { clear = true })
            vim.api.nvim_create_autocmd("ColorScheme", {
                group = group,
                callback = function()
                    vim.schedule(sync_toggle_hl)
                end,
            })
        end,
        ---@type snacks.Config
        opts = {
            input = { enabled = true },
            -- indent line
            indent = {
                enabled = true,
                animate = { enabled = false },
                scope = { enabled = true },
                filter = function(buf)
                    return vim.g.snacks_indent ~= false
                        and vim.b[buf].snacks_indent ~= false
                        and vim.bo[buf].buftype == ""
                        and vim.bo[buf].filetype ~= "bigfile"
                        and not vim.b[buf].bigfile
                end,
            },
            -- highlight same symbols
            words = {
                enabled = true,
                filter = function(buf)
                    return vim.bo[buf].filetype ~= "bigfile" and not vim.b[buf].bigfile
                end,
            },
            -- fuzzy finder
            picker = {
                enabled = true,
                toggles = {
                    hidden = "(show Hidden)",
                    ignored = false,
                },
                actions = {
                    toggle_hidden_and_ignored = function(picker)
                        local show = not (picker.opts.hidden and picker.opts.ignored)
                        picker.opts.hidden = show
                        picker.opts.ignored = show
                        picker:find()
                    end,
                },
                win = {
                    -- 预览窗口滚动快捷键：
                    -- <C-b>: 向上滚动预览窗口 (preview_scroll_up)
                    -- <C-f>: 向下滚动预览窗口 (preview_scroll_down)
                    -- <C-h>: 切换显示/隐藏以 . 开头及被 .gitignore 忽略的文件
                    -- （<C-u>/<C-d> 保持默认的上下滚动结果列表）
                    input = {
                        keys = {
                            ["<c-b>"] = { "preview_scroll_up", mode = { "i", "n" } },         -- 向上滚动预览
                            ["<c-f>"] = { "preview_scroll_down", mode = { "i", "n" } },       -- 向下滚动预览
                            ["<c-h>"] = { "toggle_hidden_and_ignored", mode = { "i", "n" } }, -- 切换隐藏/.gitignore 文件
                        },
                    },
                    list = {
                        keys = {
                            ["<c-b>"] = "preview_scroll_up",         -- 向上滚动预览
                            ["<c-f>"] = "preview_scroll_down",       -- 向下滚动预览
                            ["<c-h>"] = "toggle_hidden_and_ignored", -- 切换隐藏/.gitignore 文件
                        },
                    },
                },
            },
        },
        keys = {
            -- top pickers
            { "<leader>,",       function() Snacks.picker.buffers() end,                                 desc = "Switch Buffer" },
            { "<leader>/",       function() Snacks.picker.grep({ cwd = require("util").get_root() }) end, desc = "Grep (buf root)" },
            { "<leader>:",       function() Snacks.picker.command_history() end,                         desc = "Command History" },
            { "<leader><space>", function() Snacks.picker.files({ cwd = require("util").get_root() }) end, desc = "Find Files (buf root)" },

            -- find
            { "<leader>fb",      function() Snacks.picker.buffers() end,                                 desc = "Buffers" },
            { "<leader>ff",      function() Snacks.picker.files() end,                                   desc = "Find Files (start cwd)" },
            { "<leader>fr",      function() Snacks.picker.recent() end,                                  desc = "Recent" },
            { "<leader>fR",      function() Snacks.picker.recent({ filter = { cwd = true } }) end,       desc = "Recent (start cwd)" },
            { "<leader>ft",      function() require("util.todo").search() end,                               desc = "Find TODO (cwd)" }, -- picker 搜索 cwd 下 snippets 格式的 TODO
            { "<leader>po",      function() Snacks.picker.projects() end,                                desc = "Find Project" },

            -- git
            { "<leader>gc",      function() Snacks.picker.git_log() end,                                 desc = "Git Commits" },
            { "<leader>gs",      function() Snacks.picker.git_status() end,                              desc = "Git Status" },

            -- search
            { "<leader>sa",      function() Snacks.picker.autocmds() end,                                desc = "Auto Commands" },
            { "<leader>sb",      function() Snacks.picker.lines() end,                                   desc = "Buffer Lines" },
            { "<leader>sc",      function() Snacks.picker.command_history() end,                         desc = "Command History" },
            { "<leader>sC",      function() Snacks.picker.commands() end,                                desc = "Commands" },
            { "<leader>sd",      function() Snacks.picker.diagnostics_buffer() end,                      desc = "Document diagnostics" },
            { "<leader>sD",      function() Snacks.picker.diagnostics() end,                             desc = "Workspace diagnostics" },
            { "<leader>sg",      function() Snacks.picker.grep({ cwd = require("util").get_root() }) end, desc = "Grep (buf root)" },
            { "<leader>sG",      function() Snacks.picker.grep() end,                                    desc = "Grep (start cwd)" },
            { "<leader>sh",      function() Snacks.picker.help() end,                                    desc = "Help Pages" },
            { "<leader>sH",      function() Snacks.picker.highlights() end,                              desc = "Search Highlight Groups" },
            { "<leader>sk",      function() Snacks.picker.keymaps() end,                                 desc = "Key Maps" },
            { "<leader>sM",      function() Snacks.picker.man() end,                                     desc = "Man Pages" },
            { "<leader>sm",      function() Snacks.picker.marks() end,                                   desc = "Jump to Mark" },
            { "<leader>so",      function() Snacks.picker.options() end,                                 desc = "Options" },
            { "<leader>sR",      function() Snacks.picker.resume() end,                                  desc = "Resume" },
            { "<leader>sw",      function() Snacks.picker.grep_word({ cwd = require("util").get_root() }) end, desc = "Word (buf root)", mode = { "n", "x" } },
            { "<leader>sW",      function() Snacks.picker.grep_word() end,                               desc = "Word (start cwd)", mode = { "n", "x" } },
            { "<leader>\\",      function() Snacks.picker.lines({ layout = { preset = "dropdown" } }) end, desc = "Fuzzily search in current buffer" },
            { "<leader>ui",      function() Snacks.picker.colorschemes() end,                            desc = "Colorscheme with preview" },

            -- lsp symbols
            { "gs",              function() Snacks.picker.lsp_symbols() end,                             desc = "Goto Symbol" },
            { "gS",              function() Snacks.picker.lsp_workspace_symbols() end,                   desc = "Goto Symbol (Workspace)" },

            -- words navigation (replaces vim-illuminate)
            { "]r",              function() Snacks.words.jump(vim.v.count1) end,                         desc = "Next Reference", mode = { "n", "t" } },
            { "[r",              function() Snacks.words.jump(-vim.v.count1) end,                        desc = "Prev Reference", mode = { "n", "t" } },

            -- todo sidebar (见 lua/util/todo.lua；与 <leader>o 互斥，侧栏内：<CR>/<leader> 跳转，d 完成，u 撤销，r 刷新，q/<Esc> 关闭)
            { "<leader>t",       function() require("util.todo").toggle() end,                           desc = "TODO List (cwd)" },
        },
    },
}
