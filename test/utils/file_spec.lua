local t = require "test.testutil"
local spec = require "test.helpers"
spec.configure()
local File = require "obs.utils.file"

t.describe("change file name", function()
    local dir_fixture = spec.temp_dir_fixture()

    t.after_each(function()
        vim.cmd "enew!"
    end)

    ---resolves file in test dit with specified name
    ---@param name string
    ---@return obs.utils.File
    local function resolve_file_with_name(name)
        ---@type obs.utils.Path
        local file_path = dir_fixture.path / name
        return File:new(file_path:expand())
    end

    ---creates fime in test dir with specified name
    ---@param name string
    ---@return obs.utils.File
    local function create_file_with_name(name)
        local file = resolve_file_with_name(name)
        file:touch()
        return file
    end

    t.it("should rename", function()
        local file = create_file_with_name "test"

        local expected_name = "new name"

        file:change_name(expected_name)

        spec.assert_file(
            file,
            expected_name,
            resolve_file_with_name(expected_name):path()
        )
    end)

    t.it("should rename nested directory", function()
        local file = create_file_with_name "test.txt"

        local expected_name = "cool/new name"

        file:change_name(expected_name)

        spec.assert_file(
            file,
            "new name",
            resolve_file_with_name(expected_name):path()
        )
    end)

    t.it("should rename with extension", function()
        local file = create_file_with_name "test.txt"

        local expected_name = "new name.txt"

        file:change_name(expected_name)

        spec.assert_file(
            file,
            "new name",
            resolve_file_with_name(expected_name):path()
        )
    end)

    t.it("should edit paths with Ex metacharacters", function()
        local file = create_file_with_name "note|suffix.md"

        file:edit()

        t.eq(file:path(), vim.api.nvim_buf_get_name(0))
    end)

    t.it("parses note tags", function()
        local file = create_file_with_name "note.md"
        file:write(
            table.concat({
                "---",
                "tags: [front, '#matter']",
                "---",
                "Body #inline #front",
            }, "\n"),
            "w"
        )

        local tags = file:tags()

        t.eq({ "front", "matter", "inline" }, tags)
    end)
end)
