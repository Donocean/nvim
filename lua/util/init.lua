local Util = require("lazy.core.util")

local M = {}

M.root_patterns = {
    ".git",
    ".catkin_workspace",
    ".catkin_tools",
    ".nvim",
    "compile_commands.json",
    ".clangd",
    "lua",
}
M.fallback_root_patterns = {
    "CMakeLists.txt",
    "package.xml",
    "Makefile",
    "pyproject.toml",
    "setup.py",
    "Cargo.toml",
    "package.json",
}

---@param on_attach fun(client, buffer)
function M.on_attach(on_attach)
    vim.api.nvim_create_autocmd("LspAttach", {
        callback = function(args)
            local buffer = args.buf
            local client = vim.lsp.get_client_by_id(args.data.client_id)
            on_attach(client, buffer)
        end,
    })
end

---@param name string
-- used by lsp/init.lua on_attach
function M.opts(name)
    local plugin = require("lazy.core.config").plugins[name]
    if not plugin then
        return {}
    end
    local Plugin = require("lazy.core.plugin")
    return Plugin.values(plugin, "opts", false)
end

---@param opts? lsp.Client.filter
-- used by lsp/init.lua on_attach
function M.get_clients(opts)
    local ret = vim.lsp.get_clients(opts)
    return opts and opts.filter and vim.tbl_filter(opts.filter, ret) or ret
end

function M.fg(name)
    ---@type {foreground?:number}?
    local hl = vim.api.nvim_get_hl and vim.api.nvim_get_hl(0, { name = name }) or vim.api.nvim_get_hl_by_name(name, true)
    local fg = hl and hl.fg or hl.foreground
    return fg and { fg = string.format("#%06x", fg) }
end

-- returns the root directory based on:
-- * lsp workspace folders / root_dir (excluding / and $HOME)
-- * root pattern of current buffer directory (stops before $HOME)
-- * fallback build/package pattern (stops before $HOME)
-- * cwd (if valid, not / or $HOME, and contains current buffer) or buffer directory
---@return string
function M.get_root()
    local home = vim.env.HOME and (vim.uv.fs_realpath(vim.env.HOME) or vim.env.HOME:gsub("/+$", "")) or nil
    local cwd = vim.uv.cwd()
    cwd = cwd and (vim.uv.fs_realpath(cwd) or cwd:gsub("/+$", "")) or nil

    local function is_subpath(child, parent)
        if not child or not parent then
            return false
        end
        local prefix = parent:sub(-1) == "/" and parent or (parent .. "/")
        return child == parent or child:sub(1, #prefix) == prefix
    end

    local function is_usable_root(dir)
        return dir ~= nil and dir ~= "/" and dir ~= home
    end

    ---@type string?
    local file_path = nil
    ---@type string?
    local start_dir = nil

    if vim.bo.filetype == "oil" and package.loaded["oil"] then
        local oil_dir = require("oil").get_current_dir()
        if oil_dir and oil_dir ~= "" then
            start_dir = vim.uv.fs_realpath(oil_dir) or oil_dir:gsub("/+$", "")
        end
    elseif vim.bo.buftype == "" then
        local buf_name = vim.api.nvim_buf_get_name(0)
        if buf_name ~= "" then
            file_path = vim.uv.fs_realpath(buf_name) or vim.fs.normalize(vim.fn.fnamemodify(buf_name, ":p"))
            start_dir = vim.fs.dirname(file_path)
        end
    end

    ---@type string[]
    local roots = {}
    if file_path then
        for _, client in pairs(M.get_clients({ bufnr = 0 })) do
            local workspace = client.config.workspace_folders
            local paths = workspace and vim.tbl_map(function(ws)
                return vim.uri_to_fname(ws.uri)
            end, workspace) or client.config.root_dir and { client.config.root_dir } or {}
            for _, p in ipairs(paths) do
                local r = vim.uv.fs_realpath(p)
                if is_usable_root(r) and is_subpath(file_path, r) then
                    roots[#roots + 1] = r
                end
            end
        end
    end

    table.sort(roots, function(a, b)
        return #a > #b
    end)

    if roots[1] then
        return roots[1]
    end

    if start_dir and is_usable_root(start_dir) then
        local stop = (home and is_subpath(start_dir, home)) and home or nil
        local match = vim.fs.find(M.root_patterns, { path = start_dir, upward = true, stop = stop })[1]
            or vim.fs.find(M.fallback_root_patterns, { path = start_dir, upward = true, stop = stop })[1]
        if match then
            return vim.fs.dirname(match)
        end
        if is_usable_root(cwd) and is_subpath(start_dir, cwd) then
            return cwd
        end
        return start_dir
    end

    return cwd or start_dir or ""
end

-- Opens a floating terminal (interactive by default)
---@param cmd? string[]|string
---@param opts? LazyCmdOptions|{interactive?:boolean, esc_esc?:false}
function M.float_term(cmd, opts)
    opts = vim.tbl_deep_extend("force", {
        size = { width = 0.9, height = 0.9 },
    }, opts or {})
    local float = require("lazy.util").float_term(cmd, opts)
    if opts.esc_esc == false then
        vim.keymap.set("t", "<esc>", "<esc>", { buffer = float.buf, nowait = true })
    end
end

---@param silent boolean?
---@param values? {[1]:any, [2]:any}
function M.toggle(option, silent, values)
    if values then
        if vim.opt_local[option]:get() == values[1] then
            vim.opt_local[option] = values[2]
        else
            vim.opt_local[option] = values[1]
        end
        return Util.info("Set " .. option .. " to " .. vim.opt_local[option]:get(), { title = "Option" })
    end
    vim.opt_local[option] = not vim.opt_local[option]:get()
    if not silent then
        if vim.opt_local[option]:get() then
            Util.info("Enabled " .. option, { title = "Option" })
        else
            Util.warn("Disabled " .. option, { title = "Option" })
        end
    end
end

M.autoformat = false
function M.toggle_format()
    local Util = require("lazy.core.util")

    if vim.b.autoformat == false then
        vim.b.autoformat = nil
        M.autoformat = true
    else
        M.autoformat = not M.autoformat
    end

    if M.autoformat then
        require("conform").format({ async = true, lsp_format = "fallback" })
        Util.info("Enabled format on save")
    else
        Util.warn("Disabled format on save")
    end
end

local diagnostics_enabled = false
function M.toggle_diagnostics()
    diagnostics_enabled = not diagnostics_enabled
    if diagnostics_enabled then
        vim.diagnostic.enable(true)
        Util.info("Enabled diagnostics")
    else
        vim.diagnostic.enable(false)
        Util.warn("Disabled diagnostics")
    end
end

-- Recursive parent directory of [dir] to find directories containing pattern
function M.find_path_on_pattern(dir, pattern)
    local home_dir = vim.env.HOME
    local current_dir = dir

    local function normalize_path(path)
        return path:gsub("//", "/"):gsub("/$", "")
    end

    while true do
        local target = normalize_path(current_dir .. pattern)

        if vim.fn.filereadable(target) == 1 or vim.fn.isdirectory(target) == 1 then
            break
        end

        local parent_dir = normalize_path(vim.fn.fnamemodify(current_dir, ":h"))

        if parent_dir == home_dir or parent_dir == current_dir then
            current_dir = nil
            break
        end

        current_dir = parent_dir
    end

    return current_dir
end

return M
