local M = {}

-- 仅匹配 snippets/*.snippets 中定义的 TODO 注释格式：
--   c / cpp:   /* TODO: ... */
--   cmake / make / python / sh:  # TODO: ...
--   lua:       -- TODO: ...
--   markdown:  <!-- TODO: ... -->
--   tex:       % TODO: ...
M.PATTERN = [[(/\*|#|--|<!--|%)\s*TODO:]]

local COMMENT_EXTRACT_PATTERNS = {
    "/%*%s*TODO:%s*(.*)$",
    "<!%-%-%s*TODO:%s*(.*)$",
    "%-%-%s*TODO:%s*(.*)$",
    "#%s*TODO:%s*(.*)$",
    "%%%s*TODO:%s*(.*)$",
}

local function extract_todo_text(line)
    local text
    for _, pat in ipairs(COMMENT_EXTRACT_PATTERNS) do
        text = line:match(pat)
        if text then
            break
        end
    end
    if not text then
        return vim.trim(line)
    end
    text = text:gsub("%s*%*/%s*$", "")
    text = text:gsub("%s*%-%->%s*$", "")
    return vim.trim(text)
end

local todo_undo_stack = {}

local function replace_file_line(path, lnum, transform, notify_msg)
    local buf = vim.fn.bufnr(path)
    if buf ~= -1 and vim.api.nvim_buf_is_loaded(buf) then
        local line = vim.api.nvim_buf_get_lines(buf, lnum - 1, lnum, false)[1]
        if not line then
            return nil, nil
        end
        local new_line = transform(line)
        if not new_line or new_line == line then
            return nil, nil
        end
        local was_modified = vim.bo[buf].modified
        vim.api.nvim_buf_set_lines(buf, lnum - 1, lnum, false, { new_line })
        if not was_modified then
            vim.api.nvim_buf_call(buf, function()
                vim.cmd("silent! update")
            end)
        else
            vim.notify(notify_msg, vim.log.levels.INFO)
        end
        return line, new_line
    end

    local ok, lines = pcall(vim.fn.readfile, path)
    if not ok or not lines[lnum] then
        return nil, nil
    end
    local old_line = lines[lnum]
    local new_line = transform(old_line)
    if not new_line or new_line == old_line then
        return nil, nil
    end
    lines[lnum] = new_line
    vim.fn.writefile(lines, path)
    return old_line, new_line
end

local COMMENT_DONE_PATTERNS = {
    { "(/%*%s*)TODO(:)", "%1DONE%2" },
    { "(<!%-%-%s*)TODO(:)", "%1DONE%2" },
    { "(%-%-%s*)TODO(:)", "%1DONE%2" },
    { "(#%s*)TODO(:)", "%1DONE%2" },
    { "(%%%s*)TODO(:)", "%1DONE%2" },
}

local function mark_todo_done(path, lnum)
    local old_line, new_line = replace_file_line(path, lnum, function(line)
        for _, p in ipairs(COMMENT_DONE_PATTERNS) do
            local replaced, count = line:gsub(p[1], p[2], 1)
            if count > 0 then
                return replaced
            end
        end
        return nil
    end, "TODO 已改为 DONE，但 buffer 有未保存修改，保存后列表会更新")
    if old_line then
        todo_undo_stack[#todo_undo_stack + 1] = {
            path = path,
            lnum = lnum,
            old_line = old_line,
            new_line = new_line,
        }
        return true
    end
    return false
end

local function undo_todo_done()
    local entry = todo_undo_stack[#todo_undo_stack]
    if not entry then
        vim.notify("没有可撤销的 TODO 操作", vim.log.levels.INFO)
        return false
    end
    local changed = false
    local mismatch = false
    replace_file_line(entry.path, entry.lnum, function(line)
        if line ~= entry.new_line then
            mismatch = true
            return nil
        end
        changed = true
        return entry.old_line
    end, "已撤销为 TODO，但 buffer 有未保存修改，保存后列表会更新")
    if mismatch then
        vim.notify("原行已被修改，无法自动撤销", vim.log.levels.WARN)
        return false
    end
    if changed then
        todo_undo_stack[#todo_undo_stack] = nil
        return true
    end
    return false
end

local function run_rg(cwd)
    local res = vim.system({
        "rg",
        "--no-heading",
        "--with-filename",
        "--line-number",
        "--column",
        "--color=never",
        "--",
        M.PATTERN,
    }, { cwd = cwd, text = true }):wait()
    if res.code ~= 0 and res.code ~= 1 then
        return {}
    end
    local matches = {}
    for raw in (res.stdout or ""):gmatch("[^\r\n]+") do
        local file, lnum, col, text = raw:match("^(.-):(%d+):(%d+):(.*)$")
        if file then
            matches[#matches + 1] = {
                file = file,
                lnum = tonumber(lnum),
                col = math.max(0, tonumber(col) - 1),
                line = text,
            }
        end
    end
    return matches
end

local function find_flat_todos()
    local cwd = vim.fn.getcwd()
    local items = {}
    for i, m in ipairs(run_rg(cwd)) do
        items[#items + 1] = {
            idx = i,
            file = m.file,
            cwd = cwd,
            pos = { m.lnum, m.col },
            line = m.line,
            text = m.file .. " " .. m.line,
        }
    end
    return items
end

local function find_grouped_todos()
    local cwd = vim.fn.getcwd()
    local groups = {}
    local files = {}
    for _, m in ipairs(run_rg(cwd)) do
        if not groups[m.file] then
            groups[m.file] = {}
            files[#files + 1] = m.file
        end
        groups[m.file][#groups[m.file] + 1] = {
            lnum = m.lnum,
            col = m.col,
            line = m.line,
        }
    end

    table.sort(files)
    local items = {}
    local idx = 0
    for _, file in ipairs(files) do
        local entries = groups[file]
        table.sort(entries, function(a, b)
            if a.lnum ~= b.lnum then
                return a.lnum < b.lnum
            end
            return a.col < b.col
        end)
        idx = idx + 1
        items[#items + 1] = {
            idx = idx,
            is_header = true,
            file = file,
            cwd = cwd,
            pos = { entries[1].lnum, entries[1].col },
            text = file,
        }
        for _, e in ipairs(entries) do
            idx = idx + 1
            items[#items + 1] = {
                idx = idx,
                is_header = false,
                file = file,
                cwd = cwd,
                pos = { e.lnum, e.col },
                line = e.line,
                text = extract_todo_text(e.line),
            }
        end
    end
    return items
end

-- TODO 侧栏（右侧常驻，按文件分组，与 <leader>o 互斥）
-- 快捷键：
--   <leader>t          开关 TODO 侧栏（cwd 下 snippets 格式的 TODO）
--   <leader>ft         用 picker 模糊搜索 cwd 下 snippets 格式的 TODO 并跳转
--   侧栏内：
--     <CR> / <leader>  跳转到选中项（<leader> 需等 timeoutlen=300ms）
--     d                将当前 TODO 改为 DONE 并刷新列表（文件标题行无效）
--     u                撤销上一次 d 操作（LIFO 栈）
--     r                手动刷新列表
--     <a-p>            临时开关预览（默认关闭）
--     q / <Esc>        关闭侧栏
function M.toggle()
    local existing = Snacks.picker.get({ source = "todo" })
    if #existing > 0 then
        existing[1]:close()
        return
    end
    if package.loaded["aerial"] then
        require("aerial").close()
    end
    Snacks.picker.pick({
        source = "todo",
        finder = find_grouped_todos,
        show_empty = true,
        cwd = vim.fn.getcwd(),
        live = false,
        focus = "list",
        auto_close = false,
        jump = { close = false },
        matcher = { sort_empty = false, fuzzy = false },
        sort = { fields = { "idx" } },
        layout = {
            preset = "sidebar",
            preview = false,
            hidden = { "input" },
            layout = { position = "right", width = 40 },
        },
        format = function(item)
            if item.is_header then
                local icon, hl = Snacks.util.icon(item.file, "file")
                return {
                    { (icon or " ") .. " ", hl or "SnacksPickerIcon" },
                    { vim.fn.fnamemodify(item.file, ":t"), "Directory" },
                }
            end
            local text = extract_todo_text(item.line or "")
            return {
                { "  · ", "SnacksPickerIcon" },
                { text, "Normal" },
            }
        end,
        actions = {
            mark_done = function(picker, item)
                if not item or item.is_header or not item.pos then
                    return
                end
                local path = Snacks.picker.util.path(item)
                if path and mark_todo_done(path, item.pos[1]) then
                    picker:find({ refresh = true })
                end
            end,
            undo_done = function(picker)
                if undo_todo_done() then
                    picker:find({ refresh = true })
                end
            end,
            refresh_todo = function(picker)
                picker:find({ refresh = true })
            end,
        },
        win = {
            list = {
                wo = {
                    wrap = true,
                    linebreak = true,
                },
                keys = {
                    ["<c-h>"] = function() vim.cmd("wincmd h") end, -- 覆盖全局 picker 的 <c-h>，切回左侧主窗口
                    ["<c-l>"] = function() vim.cmd("wincmd l") end, -- 保证右切窗口不被拦截
                    ["<leader>"] = "confirm",     -- 跳转（等同 <CR>）
                    ["d"] = "mark_done",          -- TODO -> DONE 并刷新
                    ["u"] = "undo_done",          -- 撤销上一次 d
                    ["r"] = "refresh_todo",       -- 手动刷新列表
                    ["i"] = false,                -- input 已隐藏，禁用聚焦
                    ["/"] = false,                -- input 已隐藏，禁用聚焦
                },
            },
        },
    })
end

function M.search()
    Snacks.picker.pick({
        source = "todo_search",
        title = "TODO (cwd)",
        cwd = vim.fn.getcwd(),
        finder = find_flat_todos,
        format = "file",
        show_empty = true,
    })
end

return M
