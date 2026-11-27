-- clice (https://github.com/clice-io/clice) settings, the same as VS Code's
-- "clice.initializationOptions" but with each host's compiler and headers.
--
-- Linux (Bort): system clang with nixpkgs libc++; home-manager provides
-- ~/.local/share/clice/{libcxx-headers,x11-headers,cpp20/cassert.modulemap}.
-- macOS (Diamond): Apple clang with the SDK's libc++; the cassert module map
-- is written here because the SDK path is only known at runtime.

local M = {}

local home = vim.env.HOME
local share = home .. "/.local/share/clice"
local cache = home .. "/.cache/clice/cpp20"

local function exists(path)
    return vim.uv.fs_stat(path) ~= nil
end

local function first_existing(paths)
    for _, path in ipairs(paths) do
        if path ~= "" and exists(path) then
            return path
        end
    end
end

-- Writes `contents` to `path` unless it already holds exactly that.
local function write_if_changed(path, contents)
    local file = io.open(path, "r")
    if file then
        local current = file:read("*a")
        file:close()
        if current == contents then
            return
        end
    end
    vim.fn.mkdir(vim.fs.dirname(path), "p")
    file = assert(io.open(path, "w"))
    file:write(contents)
    file:close()
end

local function cassert_modulemap(cassert, assert_h)
    return table.concat({
        "// Clang header-module compatibility for GCC-style import <cassert>.",
        "module clice_cassert [system] {",
        ('  header "%s"'):format(cassert),
        ('  header "%s"'):format(assert_h),
        "  export *",
        "}",
        "",
    }, "\n")
end

local function linux_command()
    local libcxx = share .. "/libcxx-headers/include/c++/v1"
    local x11 = share .. "/x11-headers/include"
    local modulemap = share .. "/cpp20/cassert.modulemap"
    local command = {
        first_existing({ "/run/current-system/sw/bin/clang++", vim.fn.exepath("clang++") }) or "clang++",
        "-std=c++20",
    }
    if exists(libcxx) then
        vim.list_extend(command, { "-stdlib=libc++", "-nostdinc++", "-isystem", libcxx })
    end
    if exists(x11) then
        vim.list_extend(command, { "-isystem", x11 })
    end
    return command, exists(modulemap) and modulemap or nil
end

local function darwin_command()
    local command = { first_existing({ "/usr/bin/clang++", vim.fn.exepath("clang++") }) or "clang++", "-std=c++20" }
    local modulemap
    local result = vim.system({ "xcrun", "--show-sdk-path" }, { text = true }):wait()
    local sdk = result.code == 0 and vim.trim(result.stdout) or ""
    local cassert, assert_h = sdk .. "/usr/include/c++/v1/cassert", sdk .. "/usr/include/assert.h"
    if sdk ~= "" and exists(cassert) and exists(assert_h) then
        modulemap = cache .. "/cassert-darwin.modulemap"
        write_if_changed(modulemap, cassert_modulemap(cassert, assert_h))
    end
    -- XQuartz
    if exists("/opt/X11/include") then
        vim.list_extend(command, { "-isystem", "/opt/X11/include" })
    end
    return command, modulemap
end

-- Computed when clice starts rather than when Neovim does, since macOS runs xcrun.
function M.init_options()
    local is_darwin = vim.uv.os_uname().sysname == "Darwin"
    local command, modulemap = (is_darwin and darwin_command or linux_command)()

    -- Header imports (`import <iostream>;`) resolve through libc++'s module
    -- map with these flags; don't add -fmodules (clice warns it is unsupported).
    vim.list_extend(command, { "-fimplicit-modules", "-fimplicit-module-maps" })
    if modulemap then
        table.insert(command, "-fmodule-map-file=" .. modulemap)
    end
    vim.list_extend(command, { "-fmodules-cache-path=" .. cache .. "/header-modules", "-Wall", "-g" })

    return {
        workers = {
            background = 2,
            max = 4,
        },
        rules = {
            {
                -- Course reference archives: no compiler keeps them out of
                -- source discovery and avoids duplicate module providers.
                patterns = { "**/1269/**" },
                default_command = { "" },
                background_index = true,
                lint = true,
                format = false,
            },
            {
                patterns = { "**/*.{cc,cpp,cxx,cppm,C,ixx,h,hpp,hxx,hh}" },
                default_command = command,
                format = true,
            },
        },
    }
end

-- The project root: the nearest clice.toml, compile_commands.json or .git, else
-- the working directory (like opening a folder in VS Code) when the file is
-- inside it, else the file's own directory. Never $HOME, which would index it all.
function M.root_dir(bufnr, on_dir)
    local root = vim.fs.root(bufnr, { "clice.toml", "compile_commands.json", ".git" })
    if not root then
        local file = vim.api.nvim_buf_get_name(bufnr)
        local cwd = vim.fn.getcwd()
        if cwd ~= home and vim.fs.relpath(cwd, file) then
            root = cwd
        else
            root = vim.fs.dirname(file)
        end
    end
    on_dir(root)
end

return M
