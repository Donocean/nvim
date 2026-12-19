function _G.get_oil_winbar()
    local bufnr = vim.api.nvim_win_get_buf(vim.g.statusline_winid)
    local dir = require("oil").get_current_dir(bufnr)
    if dir then
        return vim.fn.fnamemodify(dir, ":~")
    else
        -- If there is no current directory (e.g. over ssh), just show the buffer name
        return vim.api.nvim_buf_get_name(0)
    end
end

return {

    -- file explorer
    {
        'stevearc/oil.nvim',
        cmd = "Oil",
        -- show icon
        dependencies = { "nvim-tree/nvim-web-devicons" },
        keys = {
            {
                "<leader>e",
                "<cmd>Oil<cr>",
                silent = true,
                desc = "File Explorer"
            },
        },
        opts = {
            win_options = {
                winbar = "%!v:lua.get_oil_winbar()",
            },
            keymaps = {
                ["<C-p>"] = false,
                ["<C-h>"] = false,
                ["<C-s>"] = false,
                ["<C-l>"] = false,
                ["-"] = false,
                ["<CR>"] = "actions.refresh",
                ["<c-h>"] = { "actions.parent", mode = "n" },
                ["<c-l>"] = "actions.select",
                ["<C-c>"] = { "actions.close", mode = "n" },
            },
        },
    },

    -- which-key
    {
        "folke/which-key.nvim",
        event = "VeryLazy",
        opts_extend = { "spec" },
        opts = {
            defaults = {},
            spec = {
                {
                    mode = { "n", "v" },
                    { "<leader>c", group = "code" },
                    { "<leader>d", group = "debug" },
                    { "<leader>f", group = "file/find" },
                    { "<leader>g", group = "git" },
                    { "<leader>gh", group = "hunks" },
                    { "<leader>s", group = "search" },
                    { "<leader>u", group = "ui", icon = { icon = "󰙵 ", color = "cyan" } },
                    { "<leader>p", group = "overseer" },
                    { "[", group = "prev" },
                    { "]", group = "next" },
                    { "g", group = "goto" },
                    { "gs", group = "surround" },
                    { "z", group = "fold" },
                    {
                        "<leader>b",
                        group = "buffer",
                        expand = function()
                            return require("which-key.extras").expand.buf()
                        end,
                    },
                    -- better descriptions
                    { "gx", desc = "Open with system app" },
                },
            },
        },
        config = function(_, opts)
            local wk = require("which-key")
            wk.setup(opts)
        end,
    },

    -- git signs
    {
        "lewis6991/gitsigns.nvim",
        event = "VeryLazy",
        opts = {
            signs = {
                add = { text = "▎" },
                change = { text = "▎" },
                delete = { text = "" },
                topdelete = { text = "" },
                changedelete = { text = "▎" },
                untracked = { text = "▎" },
            },
            on_attach = function(buffer)
                if vim.bo[buffer].filetype == "bigfile" or vim.b[buffer].bigfile then
                    return false
                end
                local gs = package.loaded.gitsigns

                local function map(mode, l, r, desc)
                    vim.keymap.set(mode, l, r, { buffer = buffer, desc = desc })
                end

                -- stylua: ignore start
                map("n", "]h", gs.next_hunk, "Next Hunk")
                map("n", "[h", gs.prev_hunk, "Prev Hunk")
                map({ "n", "v" }, "<leader>ghs", ":Gitsigns stage_hunk<CR>", "Stage Hunk")
                map({ "n", "v" }, "<leader>ghr", ":Gitsigns reset_hunk<CR>", "Reset Hunk")
                map("n", "<leader>ghS", gs.stage_buffer, "Stage Buffer")
                map("n", "<leader>ghu", gs.undo_stage_hunk, "Undo Stage Hunk")
                map("n", "<leader>ghR", gs.reset_buffer, "Reset Buffer")
                map("n", "<leader>ghp", gs.preview_hunk, "Preview Hunk")
                map("n", "<leader>ghb", function() gs.blame_line({ full = true }) end, "Blame Line")
                map("n", "<leader>ghd", gs.diffthis, "Diff This")
                map("n", "<leader>ghD", function() gs.diffthis("~") end, "Diff This ~")
                map({ "o", "x" }, "ih", ":<C-U>Gitsigns select_hunk<CR>", "GitSigns Select Hunk")
            end,
        },
    },

    {
        "stevearc/overseer.nvim",
        cmd = {
            "OverseerOpen",
            "OverseerClose",
            "OverseerToggle",
            "OverseerSaveBundle",
            "OverseerLoadBundle",
            "OverseerDeleteBundle",
            "OverseerRunCmd",
            "OverseerRun",
            "OverseerInfo",
            "OverseerBuild",
            "OverseerQuickAction",
            "OverseerTaskAction",
            "OverseerClearCache",
        },
        keys = {
            { "<leader>pp", "<cmd>OverseerRun<cr>",         desc = "Run task" },
            { "<leader>pw", "<cmd>OverseerToggle<cr>",      desc = "Task list" },
            { "<leader>pa", "<cmd>OverseerQuickAction<cr>", desc = "Action recent task" },
            { "<leader>pi", "<cmd>OverseerInfo<cr>",        desc = "Overseer Info" },
            { "<leader>pb", "<cmd>OverseerBuild<cr>",       desc = "Task builder" },
            { "<leader>pt", "<cmd>OverseerTaskAction<cr>",  desc = "Task action" },
            { "<leader>pc", "<cmd>OverseerClearCache<cr>",  desc = "Clear cache" },
        },
        config = function()
            local overseer = require("overseer")
            overseer.setup({
                dap = false,
                templates = {
                    "user.build_file",
                    "user.run_file",
                    "user.clean_build",
                    "user.cmake_run",
                    "user.openocd_load",
                    "user.idf_build",
                    "user.openocd_flash",
                    "user.oil_open",
                },
                task_list = {
                    -- bindings = {
                    --     ["<C-h>"] = false,
                    --     ["<C-j>"] = false,
                    --     ["<C-k>"] = false,
                    --     ["<C-l>"] = false,
                    -- },
                },
                form = {
                    win_opts = {
                        winblend = 0,
                    },
                },
                confirm = {
                    win_opts = {
                        winblend = 0,
                    },
                },
                task_win = {
                    win_opts = {
                        winblend = 0,
                    },
                },
            })
        end,
    },

    -- Remote sync via rsync + OpenSSH (creates .nvim/deployment.lua)
    --  快捷键     │ 命令              │ 功能
    -- ────────────┼───────────────────┼────────────────────────────────────────
    --  <leader>fs │ :TransferInit     │ 在项目根创建/打开 .nvim/deployment.lua
    --  <leader>fu │ :TransferUpload   │ 上传文件/目录到机器人
    --  <leader>fd │ :TransferDownload │ 从机器人下载文件/目录到本地
    --  <leader>fD │ :DiffRemote       │ 对比当前文件与机器人端差异
    --  <leader>fc │ :TransferDirDiff  │ 对比目录差异并写入 quickfix
    -- example: 在项目根目录按 <leader>fs，填写 .nvim/deployment.lua：
    -- return {
    --   ["robot"] = {
    --     host = "robot_ssh_alias", -- 或 IP，建议在 ~/.ssh/config 配好免密登录
    --     mappings = {
    --       {
    --         ["local"] = ".", -- 本地项目相对路径
    --         ["remote"] = "/home/user/robot_ws", -- 机器人端绝对路径
    --       },
    --     },
    --     excludedPaths = {
    --       ".git/",
    --       "build/",
    --       "install/",
    --       "log/",
    --     },
    --     upload_on_save = false, -- 想保存即自动上传可设为 true
    --   },
    -- }
    {
        "coffebar/transfer.nvim",
        lazy = true,
        cmd = {
            "TransferInit",
            "DiffRemote",
            "TransferUpload",
            "TransferDownload",
            "TransferDirDiff",
            "TransferRepeat",
        },
        opts = {},
        keys = {
            { "<leader>fs", "<cmd>TransferInit<cr>",     desc = "Init/open transfer config" },
            { "<leader>fu", "<cmd>TransferUpload<cr>",   desc = "Upload via transfer.nvim" },
            { "<leader>fd", "<cmd>TransferDownload<cr>", desc = "Download via transfer.nvim" },
            { "<leader>fD", "<cmd>DiffRemote<cr>",       desc = "Diff current file with remote" },
            { "<leader>fc", "<cmd>TransferDirDiff<cr>",  desc = "Diff directory with remote" },
        },
    },

    -- flash navigation
    {
        "folke/flash.nvim",
        event = "VeryLazy",
        ---@type Flash.Config
        opts = {
            modes = {
                char = {
                    -- f,F,t,T only search the current line
                    multi_line = false,
                    -- disable backdrop color
                    highlight = { backdrop = false },
                },
            },
        },
        config = function(_, opts)
            require("flash").setup(opts)
        end,
        -- stylua: ignore
        keys = {
            { "q", mode = { "n", "o", "x" }, function() require("flash").jump() end,              desc = "Flash" },
            { "R", mode = { "o", "x" },      function() require("flash").treesitter_search() end, desc = "Treesitter Search" },
        },
    },

    -- todo check box
    {
        "bngarren/checkmate.nvim",
        ft = "markdown", -- Lazy loads for Markdown files matching patterns in 'files'
        opts = {
            -- files = { "*.md" }, -- any .md file (instead of defaults)
        },
    }

}
