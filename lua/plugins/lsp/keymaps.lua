local M = {}

M._keys = nil

---@return (LazyKeys|{has?:string})[]
function M.get()
  if not M._keys then
  ---@class PluginLspKeys
    -- stylua: ignore
    M._keys = {
      { "<leader>cw", vim.diagnostic.open_float, desc = "Line Diagnostics" },
      { "<leader>cl", "<cmd>LspInfo<cr>", desc = "Lsp Info" },
      { "gd", function() M.goto_definition() end, desc = "Goto Definition (or References)", has = "definition" },
      { "gD", vim.lsp.buf.declaration, desc = "Goto Declaration" },
      { "gr", function() Snacks.picker.lsp_references() end, desc = "References" },
      { "gI", function() Snacks.picker.lsp_implementations() end, desc = "Goto Implementation" },
      { "gy", function() Snacks.picker.lsp_type_definitions() end, desc = "Goto T[y]pe Definition" },
      {
        "K",
        function()
          vim.lsp.buf.hover({
            border = "rounded",
            wrap = true,
            relative = "editor",
            offset_x = 1,
            offset_y = 0,
            max_width = vim.o.columns - 4,
            max_height = vim.o.lines - 4,
          })
        end,
        desc = "Hover",
      },
      { "]d", M.diagnostic_goto(true), desc = "Next Diagnostic" },
      { "[d", M.diagnostic_goto(false), desc = "Prev Diagnostic" },
      { "]e", M.diagnostic_goto(true, "ERROR"), desc = "Next Error" },
      { "[e", M.diagnostic_goto(false, "ERROR"), desc = "Prev Error" },
      { "]w", M.diagnostic_goto(true, "WARN"), desc = "Next Warning" },
      { "[w", M.diagnostic_goto(false, "WARN"), desc = "Prev Warning" },
      { "<leader>a", vim.lsp.buf.code_action, desc = "Code Action", has = "codeAction" },
      { "<leader>cr", vim.lsp.buf.rename, desc = "Rename", has = "rename" },
      {
        "<leader>k",
        function()
          M.peek_definition()
        end,
        desc = "Peek Definition",
        has = "definition",
      },
    }
  end
  return M._keys
end


---@return (LazyKeys|{has?:string})[]
-- used by lsp/init.lua on_attach
function M.resolve(buffer)
    local Keys = require("lazy.core.handler.keys")
    if not Keys.resolve then
        return {}
    end
    local spec = M.get()
    local opts = require("util").opts("nvim-lspconfig")
    local clients = require("util").get_clients({ bufnr = buffer })
    for _, client in ipairs(clients) do
        local maps = opts.servers[client.name] and opts.servers[client.name].keys or {}
        vim.list_extend(spec, maps)
    end
    return Keys.resolve(spec)
end

---@param method string
-- used by lsp/init.lua on_attach
function M.has(buffer, method)
    method = method:find("/") and method or "textDocument/" .. method
    local clients = require("util").get_clients({ bufnr = buffer })
    for _, client in ipairs(clients) do
        if client:supports_method(method) then
            return true
        end
    end
    return false
end

function M.on_attach(_, buffer)
    local Keys = require("lazy.core.handler.keys")
    local keymaps = M.resolve(buffer)

    for _, keys in pairs(keymaps) do
        if not keys.has or M.has(buffer, keys.has) then
            local opts = Keys.opts(keys)
            opts.has = nil
            opts.silent = opts.silent ~= false
            opts.buffer = buffer
            vim.keymap.set(keys.mode or "n", keys.lhs, keys.rhs, opts)
        end
    end
end

function M.diagnostic_goto(next, severity)
  local go = next and vim.diagnostic.goto_next or vim.diagnostic.goto_prev
  severity = severity and vim.diagnostic.severity[severity] or nil
  return function()
    go({ severity = severity })
  end
end

function M.goto_definition()
  local origin_buf = vim.api.nvim_get_current_buf()
  local client = vim.lsp.get_clients({ bufnr = origin_buf, method = "textDocument/definition" })[1]
  if not client then
    Snacks.picker.lsp_definitions()
    return
  end

  local origin_win = vim.api.nvim_get_current_win()
  local cursor = vim.api.nvim_win_get_cursor(origin_win)
  local cur_line = cursor[1] - 1
  local cur_col = cursor[2]
  local origin_path = vim.uv.fs_realpath(vim.api.nvim_buf_get_name(origin_buf))
    or vim.fs.normalize(vim.api.nvim_buf_get_name(origin_buf))
  local params = vim.lsp.util.make_position_params(origin_win, client.offset_encoding)

  client:request("textDocument/definition", params, function(err, result)
    if err or not result or vim.tbl_isempty(result) then
      Snacks.picker.lsp_definitions()
      return
    end
    local locations = vim.islist(result) and result or { result }
    if #locations == 1 then
      local loc = locations[1]
      local uri = loc.targetUri or loc.uri
      local range = loc.targetSelectionRange or loc.targetRange or loc.range
      if uri and range then
        local def_fname = vim.uri_to_fname(uri)
        local def_path = vim.uv.fs_realpath(def_fname) or vim.fs.normalize(def_fname)
        local same_file = def_path == origin_path
        local same_pos = cur_line >= range.start.line
          and cur_line <= range["end"].line
          and (cur_line ~= range.start.line or cur_col >= range.start.character)
          and (cur_line ~= range["end"].line or cur_col <= range["end"].character)
        if same_file and same_pos then
          Snacks.picker.lsp_references()
          return
        end
      end
    end
    Snacks.picker.lsp_definitions()
  end, origin_buf)
end

function M.peek_definition()
  local clients = vim.lsp.get_clients({ bufnr = 0, method = "textDocument/definition" })
  local client = clients[1]
  if not client then
    vim.notify("No LSP client supports definition", vim.log.levels.INFO)
    return
  end

  local origin_win = vim.api.nvim_get_current_win()
  local params = vim.lsp.util.make_position_params(origin_win, client.offset_encoding)

  client:request("textDocument/definition", params, function(err, result)
    if err or not result or vim.tbl_isempty(result) then
      vim.notify("No definition found", vim.log.levels.INFO)
      return
    end

    local locations = vim.islist(result) and result or { result }
    if #locations > 1 then
      Snacks.picker.lsp_definitions({ auto_confirm = false })
      return
    end

    local loc = locations[1]
    local uri = loc.targetUri or loc.uri
    local range = loc.targetSelectionRange or loc.targetRange or loc.range
    if not uri or not range then
      return
    end

    local fname = vim.uri_to_fname(uri)
    local buf = vim.fn.bufadd(fname)
    vim.fn.bufload(buf)

    local width = math.min(math.floor(vim.o.columns * 0.78), 110)
    local height = math.min(math.floor(vim.o.lines * 0.5), 24)
    local title = " " .. vim.fn.fnamemodify(fname, ":~:.") .. " "

    local win = vim.api.nvim_open_win(buf, true, {
      relative = "cursor",
      row = 1,
      col = 0,
      width = width,
      height = height,
      border = "rounded",
      title = title,
      title_pos = "center",
      style = "minimal",
    })
    vim.wo[win].number = true
    vim.wo[win].cursorline = true

    local line = range.start.line + 1
    local col = range.start.character
    local max_line = vim.api.nvim_buf_line_count(buf)
    pcall(vim.api.nvim_win_set_cursor, win, { math.min(line, max_line), col })
    vim.cmd("normal! zz")

    -- Temporarily map q (close) and <CR> (jump in origin window) inside the peek float
    local prev_q = vim.fn.maparg("q", "n", false, true)
    local prev_cr = vim.fn.maparg("<CR>", "n", false, true)

    local function close_peek()
      if vim.api.nvim_win_is_valid(win) then
        vim.api.nvim_win_close(win, true)
      end
    end

    vim.keymap.set("n", "q", close_peek, { buffer = buf, silent = true, nowait = true, desc = "Close Peek" })
    vim.keymap.set("n", "<CR>", function()
      local pos = vim.api.nvim_win_get_cursor(win)
      close_peek()
      if vim.api.nvim_win_is_valid(origin_win) then
        vim.api.nvim_set_current_win(origin_win)
        vim.api.nvim_win_set_buf(origin_win, buf)
        pcall(vim.api.nvim_win_set_cursor, origin_win, pos)
        vim.cmd("normal! zz")
      end
    end, { buffer = buf, silent = true, nowait = true, desc = "Jump to Definition" })

    vim.api.nvim_create_autocmd("WinClosed", {
      pattern = tostring(win),
      once = true,
      callback = function()
        if not vim.api.nvim_buf_is_valid(buf) then
          return
        end
        pcall(vim.keymap.del, "n", "q", { buffer = buf })
        pcall(vim.keymap.del, "n", "<CR>", { buffer = buf })
        if prev_q and prev_q.lhs and prev_q.buffer == 1 then
          vim.fn.mapset("n", false, prev_q)
        end
        if prev_cr and prev_cr.lhs and prev_cr.buffer == 1 then
          vim.fn.mapset("n", false, prev_cr)
        end
      end,
    })
  end, 0)
end

return M
