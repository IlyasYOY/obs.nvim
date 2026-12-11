local t = require "test.testutil"

local M = {}

local function root()
    local source = debug.getinfo(1, "S").source:sub(2)
    return vim.fn.fnamemodify(source, ":p:h:h")
end

function M.configure()
    local repo = root()
    if not vim.tbl_contains(vim.opt.runtimepath:get(), repo) then
        vim.opt.runtimepath:prepend(repo)
    end
    vim.opt.shadafile = "NONE"
    vim.opt.swapfile = false
    vim.opt.undofile = false
end

local function test_work_path(name)
    local home = vim.env.OBS_TEST_WORK
        or vim.fs.joinpath(root(), ".test-work", "fixtures")
    vim.fn.mkdir(home, "p")
    return vim.fs.joinpath(home, name)
end

---@class obs.utils.spec.Path
---@field public path obs.utils.Path path to the directory

---Creates empty file per test
---@return obs.utils.spec.Path
function M.temp_file_fixture()
    local Path = require "obs.utils.path"
    local utils = require "obs.utils"
    local result = {}

    t.before_each(function()
        local tmp_file_name = test_work_path("lua-" .. utils.uuid())
        result.path = Path:new(tmp_file_name)
        if not result.path:touch() then
            error "cannot create temp file"
        end
    end)

    t.after_each(function()
        if result.path then
            result.path:rm()
        end
    end)

    return result
end

--- Creates empty directory per test
---@return obs.utils.spec.Path
function M.temp_dir_fixture()
    local Path = require "obs.utils.path"
    local utils = require "obs.utils"
    local result = {}

    t.before_each(function()
        local tmp_file_name = test_work_path("lua-" .. utils.uuid())
        result.path = Path:new(tmp_file_name)
        if not result.path:mkdir() then
            error "cannot create temp file"
        end
    end)

    t.after_each(function()
        if result.path then
            result.path:rm()
        end
    end)

    return result
end

---@generic T
---@param list T[]
---@param size number
function M.assert_list_size(list, size)
    t.eq(size, #list, "wrong number of entries")
end

---@param file obs.utils.File
---@param name string?
---@param path string?
function M.assert_file(file, name, path)
    t.eq(name, file:name(), "wrong file name")
    t.eq(path, file:path(), "wrong file path")
end

function M.assert_error(fn, expected)
    t.matches(expected, t.pcall_err(fn), true)
end

return M
