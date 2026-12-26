local Util = require("util")

---@mode can be following parameters
-- nmap Normal
-- vmap Visual and Select
-- smap Select (类似普通编辑器中的“选中文字”状态,
--              在 Select 模式中直接输入字符，会替换被选中的内容)
--      gh          字符 Select 模式
--      gH          行 Select 模式
--      g Ctrl-h    块 Select 模式
-- xmap Visual
-- omap Operator-pending (在 Normal 模式按 d、c、y 等操作符)
-- map! Insert and Command-line
-- imap Insert
-- lmap Insert, Command-line, Lang-Arg
-- cmap Command-line
-- tmap Terminal
local function map(mode, lhs, rhs, opts)
    local keys = require("lazy.core.handler").handlers.keys or nil
    -- do not create the keymap if a lazy keys handler exists
    if not key or not keys.active[keys.parse({ lhs, mode = mode }).id] then
        opts = opts or {}
        opts.silent = opts.silent ~= false
        vim.keymap.set(mode, lhs, rhs, opts)
    end
end

map("n", "<leader>cs",
    function()
        local state_path = vim.fn.stdpath('state')
        local swap_file = state_path .. "/swap/*"
        vim.cmd("silent !rm " .. swap_file)
        vim.cmd("silent !rm " .. state_path .. "/lsp.log")
    end,
    { desc = "clean the swap file and lsp.log" }
)

-- open init.lua
map("n", "<leader>n", ":e $MYVIMRC<cr>", { desc = "Config Nvim" })

map("n", "<leader>q", "q", { desc = "record macro(occupied by flash)" })

-- greatest remap ever
-- map("x", "<leader>p", '"_dP', { desc = "paste without missing object" })

-- better paste
map("i", "<c-v>", "<c-r>+", { desc = "paste in the insert mode" })

-- better up/down when use wrap
map("n", "j", "v:count == 0 ? 'gj' : 'j'", { expr = true, silent = true })
map("n", "k", "v:count == 0 ? 'gk' : 'k'", { expr = true, silent = true })

-- better jumping experience
map("n", "<c-d>", "<c-d>zz")
map("n", "<c-u>", "<c-u>zz")
map("n", "}", "}zz")
map("n", "{", "{zz")

-- Resize window using <ctrl>+<arrow> keys
map("n", "<a-j>", "<cmd>resize+5<cr>", { desc = "Increase window height" })
map("n", "<a-k>", "<cmd>resize-5<cr>", { desc = "Decrease window height" })
map("n", "<a-h>", "<cmd>vertical resize-5<cr>", { desc = "Decrease window width" })
map("n", "<a-l>", "<cmd>vertical resize+5<cr>", { desc = "Increase window width" })

map({ "n", "x" }, "gw", "*N", { desc = "Search word under cursor" })
map("x", "gw", function()
    local old = vim.fn.getreg('"')
    local old_type = vim.fn.getregtype('"')

    vim.cmd("normal! y")
    local text = vim.fn.getreg('"')

    vim.fn.setreg('"', old, old_type)
    vim.fn.setreg("/", "\\V" .. vim.fn.escape(text, "\\"))
    vim.opt.hlsearch = true
end, { desc = "Search visual selection" })

map({ "n", "v", "o" }, "0", "^", { desc = "Start of the line" })
map({ "n", "v", "o" }, ")", "$", { desc = "End of the line" })

-- save file
map({ "i", "v", "n", "s" }, "<C-s>", function()
    local file = vim.api.nvim_buf_get_name(0)

    if file == "" then
        vim.cmd("write")
        return
    end

    local writable

    if vim.fn.filereadable(file) == 1 then
        -- 已存在文件：检查文件本身
        writable = vim.fn.filewritable(file) == 1
    else
        -- 新文件：检查父目录
        local dir = vim.fn.fnamemodify(file, ":h")
        writable = vim.fn.filewritable(dir) == 2
    end

    if vim.bo.readonly or not writable and not vim.bo.filetype == 'oil' then
        vim.cmd("SudoWrite")
    else
        vim.cmd("write")
    end
end, { desc = "Save file" })
-- better ctrl-c when use visul vertical mod to add some text
map("i", "<c-c>", "<esc>")

-- tabs/windows
-- map("n", "]w", "gt", { desc = "next tab" })
-- map("n", "[w", "gT", { desc = "previous tab" })
-- because we reraly used tab move, so only one keybinding
map("n", "<leader><tab>", "gt", { desc = "next tab" })
map("n", "<c-h>", "<c-w>h", { desc = "swith to the left window" })
map("n", "<c-l>", "<c-w>l", { desc = "swith to the right window" })
map("n", "<c-j>", "<c-w>j", { desc = "swith to the lower window" })
map("n", "<c-k>", "<c-w>k", { desc = "swith to the upper window" })
-- special: [ctrl-w_o] close all windows but this one
-- USE [ctrl-w-T] to move split_window to the new tab_windows

-- buffers
map("n", "<S-h>", "<cmd>bprevious<cr>", { desc = "Prev buffer" })
map("n", "<S-l>", "<cmd>bnext<cr>", { desc = "Next buffer" })
map("n", "<leader>`", "<cmd>e #<cr>", { desc = "Switch to Other Buffer" })
map("n", "<leader>bd", function()
    local cur_win = vim.api.nvim_get_current_win()
    local buf = vim.api.nvim_get_current_buf()
    local bt = vim.bo[buf].buftype

    -- 非普通文件/acwrite 缓冲区（如终端、aerial、todo）直接执行常规关闭
    if bt ~= "" and bt ~= "acwrite" then
        vim.cmd("confirm bd %")
        return
    end

    if vim.bo[buf].modified then
        local name = vim.fn.bufname(buf)
        local choice = vim.fn.confirm(
            ("Save changes to %q?"):format(name ~= "" and name or "[No Name]"),
            "&Yes\n&No\n&Cancel",
            1
        )
        if choice == 1 then
            local ok = pcall(vim.cmd.write)
            if not ok or vim.bo[buf].modified then
                return
            end
        elseif choice ~= 2 then
            return
        end
    end

    local remaining = {}
    for _, info in ipairs(vim.fn.getbufinfo({ buflisted = 1 })) do
        local b = info.bufnr
        local btype = vim.bo[b].buftype
        if b ~= buf and vim.api.nvim_buf_is_valid(b) and (btype == "" or btype == "acwrite") then
            remaining[#remaining + 1] = info
        end
    end

    local target
    if #remaining > 0 then
        local alt = vim.fn.bufnr("#")
        for _, info in ipairs(remaining) do
            if info.bufnr == alt then
                target = alt
                break
            end
        end
        if not target then
            table.sort(remaining, function(a, b)
                return (a.lastused or 0) > (b.lastused or 0)
            end)
            target = remaining[1].bufnr
        end
    end

    local buf_wins = vim.fn.win_findbuf(buf)
    if target then
        -- 仍有其他 buffer：所有展示当前 buffer 的窗口切到最近 buffer，保留侧栏/终端窗口
        for _, win in ipairs(buf_wins) do
            if vim.api.nvim_win_is_valid(win) then
                vim.api.nvim_win_set_buf(win, target)
            end
        end
        if vim.api.nvim_buf_is_valid(buf) then
            pcall(vim.api.nvim_buf_delete, buf, { force = true })
        end
    else
        -- 最后一个 buffer：先切到空白 buffer，再关闭 <leader>o / <leader>t / <leader>W 窗口
        local blank = vim.api.nvim_create_buf(true, false)
        for _, win in ipairs(buf_wins) do
            if vim.api.nvim_win_is_valid(win) then
                vim.api.nvim_win_set_buf(win, blank)
            end
        end
        if package.loaded["aerial"] then
            pcall(require("aerial").close)
        end
        if package.loaded["snacks"] and Snacks.picker then
            for _, p in ipairs(Snacks.picker.get({ source = "todo" })) do
                pcall(p.close, p)
            end
        end
        for _, win in ipairs(vim.api.nvim_list_wins()) do
            if win ~= cur_win and vim.api.nvim_win_is_valid(win) then
                local wbuf = vim.api.nvim_win_get_buf(win)
                if vim.b[wbuf].hsplit_term
                    or (vim.bo[wbuf].buftype == "terminal" and vim.bo[wbuf].filetype == "lazy") then
                    pcall(vim.api.nvim_win_close, win, true)
                end
            end
        end
        if vim.api.nvim_buf_is_valid(buf) then
            pcall(vim.api.nvim_buf_delete, buf, { force = true })
        end
    end

    if vim.api.nvim_win_is_valid(cur_win) then
        vim.api.nvim_set_current_win(cur_win)
    end
end, { desc = "close current buffer" })

-- https://github.com/mhinz/vim-galore#saner-behavior-of-n-and-n
map("n", "n", "'Nn'[v:searchforward]", { expr = true, desc = "Next search result" })
map("x", "n", "'Nn'[v:searchforward]", { expr = true, desc = "Next search result" })
map("o", "n", "'Nn'[v:searchforward]", { expr = true, desc = "Next search result" })
map("n", "N", "'nN'[v:searchforward]", { expr = true, desc = "Prev search result" })
map("x", "N", "'nN'[v:searchforward]", { expr = true, desc = "Prev search result" })
map("o", "N", "'nN'[v:searchforward]", { expr = true, desc = "Prev search result" })

-- better indenting
map("v", "<", "<gv")
map("v", ">", ">gv")

-- lazy
map("n", "<leader>ul", "<cmd>:Lazy<cr>", { desc = "Lazy" })

-- floating terminal
map("n", "<leader>w", function() Util.float_term() end, { desc = "Terminal (cwd)" })
map("t", "<c-c>", "<c-\\><c-n>", { desc = "Quit Terminal" })
map("t", "<esc>", "<c-\\><c-n>:q<cr>", { desc = "Quit Terminal" })

-- lazygit
map("n", "<leader>gg", function()
    Util.float_term({ "lazygit" }, { cwd = Util.get_root(), esc_esc = false })
end, { desc = "Lazygit (root dir)" })
map("n", "<leader>gG", function()
    Util.float_term({ "lazygit" }, { esc_esc = false })
end, { desc = "Lazygit (cwd)" })

-- toggle options
map("n", "<leader>uf", Util.toggle_format, { desc = "Toggle format on Save" })
map("n", "<leader>us", function() Util.toggle("spell") end, { desc = "Toggle Spelling" })
map("n", "<leader>uw", function() Util.toggle("wrap") end, { desc = "Toggle Word Wrap" })
map("n", "<leader>ud", Util.toggle_diagnostics, { desc = "Toggle Diagnostics" })
local conceallevel = vim.o.conceallevel > 0 and vim.o.conceallevel or 3
map("n", "<leader>uc", function()
    Util.toggle("conceallevel", false, { 0, conceallevel })
end, { desc = "Toggle Conceal" })

-- 仅在 c/cpp 且 clangd attach 后绑定 <leader>h（LspClangdSwitchSourceHeader 为 buffer-local 命令）
vim.api.nvim_create_autocmd("LspAttach", {
    callback = function(args)
        local client = vim.lsp.get_client_by_id(args.data.client_id)
        local ft = vim.bo[args.buf].filetype
        if client and client.name == "clangd" and (ft == "c" or ft == "cpp") then
            vim.keymap.set("n", "<leader>h", "<cmd>LspClangdSwitchSourceHeader<cr>", {
                buffer = args.buf,
                silent = true,
                desc = "toggle headerfile",
            })
        end
    end,
})
map(
    "n",
    "<leader>cc",
    [[:%s/\<<C-r><C-w>\>/<C-r><C-w>/gI<Left><Left><Left>]],
    { desc = "modify word under current cursor", silent = false }
)
map(
    "v",
    "<leader>cc",
    [["hy:%s/\V<C-r>=escape(@h, '\/')<CR>/<C-r>=escape(@h, '\/&')<CR>/gI<Left><Left><Left>]],
    { desc = "modify selected text", silent = false }
)

map("n", "<leader>W", function()
        vim.cmd('copen')
        vim.cmd('terminal')
        vim.cmd('set filetype=lazy')
        vim.cmd('startinsert')
        vim.bo.buflisted = false
        vim.bo.bufhidden = 'wipe'
        vim.b.hsplit_term = true
    end,
    { desc = "Toggle hsplit terminal" })

-- Treesitter incremental selection using Neovim 0.12+ built-in `v_an` / `v_in`
-- (replaces removed nvim-treesitter `incremental_selection` module; also falls back to LSP selection_range)
map("n", "<CR>", function()
    if vim.bo.buftype ~= "" or vim.bo.filetype == "vim" then
        vim.api.nvim_feedkeys(vim.api.nvim_replace_termcodes("<CR>", true, false, true), "n", false)
        return
    end
    local count = vim.v.count > 0 and tostring(vim.v.count) or ""
    vim.api.nvim_feedkeys("v" .. count .. "an", "m", false)
end, { desc = "Increment selection (Treesitter)" })

map("x", "<CR>", function()
    if vim.bo.buftype ~= "" or vim.bo.filetype == "vim" then
        vim.api.nvim_feedkeys(vim.api.nvim_replace_termcodes("<CR>", true, false, true), "n", false)
        return
    end
    local count = vim.v.count > 0 and tostring(vim.v.count) or ""
    vim.api.nvim_feedkeys(count .. "an", "m", false)
end, { desc = "Increment selection (Treesitter)" })

map("x", "<BS>", function()
    if vim.bo.buftype ~= "" or vim.bo.filetype == "vim" then
        vim.api.nvim_feedkeys(vim.api.nvim_replace_termcodes("<BS>", true, false, true), "n", false)
        return
    end
    local count = vim.v.count > 0 and tostring(vim.v.count) or ""
    vim.api.nvim_feedkeys(count .. "in", "m", false)
end, { desc = "Decrement selection (Treesitter)" })
