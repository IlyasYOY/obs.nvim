local t = require "test.testutil"
local spec = require "test.helpers"
spec.configure()
local utils = require "obs.utils"

t.describe("list directories", function()
    local list_directories = utils.list_folders
    local temp_file_fixture = spec.temp_file_fixture()
    local temp_dir_fixture = spec.temp_dir_fixture()

    t.it("nil parameter causes error", function()
        spec.assert_error(function()
            list_directories()
        end, "path must not be nil")
    end)

    t.it("not existing directory causes error", function()
        local invalid_directory_path = "invalid directory " .. utils.uuid()

        spec.assert_error(function()
            list_directories(invalid_directory_path)
        end, "path '" .. invalid_directory_path .. "' must exist")
    end)

    t.it("not directory causes error", function()
        local file_path = temp_file_fixture.path:expand()

        spec.assert_error(function()
            list_directories(file_path)
        end, "path '" .. file_path .. "' must point to directory, not a file")
    end)

    t.it("get current directory", function()
        local temp_dir_path = temp_dir_fixture.path:expand()

        local result = list_directories(temp_dir_path)

        t.neq(nil, result)
        spec.assert_list_size(result, 1)
        t.eq(temp_dir_path, result[1])
    end)

    t.it("get current directory with nested directory", function()
        local temp_dir_path = temp_dir_fixture.path
        local nested_dir = temp_dir_fixture.path / utils.uuid()
        nested_dir:mkdir()

        local result = list_directories(temp_dir_path:expand())

        t.neq(nil, result)
        spec.assert_list_size(result, 2)
        t.eq(temp_dir_path:expand(), result[1])
        t.eq(nested_dir:expand(), result[2])
    end)

    t.it("get current directory with 2 nested directories", function()
        local temp_dir_path = temp_dir_fixture.path
        local nested_dir1 = temp_dir_fixture.path / utils.uuid()
        nested_dir1:mkdir()
        local nested_dir2 = temp_dir_fixture.path / utils.uuid()
        nested_dir2:mkdir()

        local result = list_directories(temp_dir_path:expand())

        t.neq(nil, result)
        spec.assert_list_size(result, 3)
        t.eq(temp_dir_path:expand(), result[1])
        assert(
            nested_dir1:expand() == result[2]
                    and nested_dir2:expand() == result[3]
                or nested_dir1:expand() == result[3]
                    and nested_dir2:expand() == result[2]
        )
    end)

    t.it("get current directory with 2 inner nested directories", function()
        local temp_dir_path = temp_dir_fixture.path
        local nested_dir1 = temp_dir_fixture.path / utils.uuid()
        nested_dir1:mkdir()
        local nested_dir2 = nested_dir1 / utils.uuid()
        nested_dir2:mkdir()

        local result = list_directories(temp_dir_path:expand())

        t.neq(nil, result)
        spec.assert_list_size(result, 3)
        t.eq(temp_dir_path:expand(), result[1])
        assert(
            nested_dir1:expand() == result[2]
                    and nested_dir2:expand() == result[3]
                or nested_dir1:expand() == result[3]
                    and nested_dir2:expand() == result[2]
        )
    end)

    t.it("get current directory with nested directory and file", function()
        local temp_dir_path = temp_dir_fixture.path
        local nested_dir1 = temp_dir_fixture.path / utils.uuid()
        nested_dir1:mkdir()
        local nested_file = temp_dir_fixture.path / utils.uuid()
        nested_file:touch()

        local result = list_directories(temp_dir_path:expand())

        t.neq(nil, result)
        spec.assert_list_size(result, 2)
        t.eq(temp_dir_path:expand(), result[1])
        t.eq(nested_dir1:expand(), result[2])
    end)

    local urlencode = utils.urlencode
    local urldecode = utils.urldecode
    t.it("url encode", function()
        local result = urlencode "привет мир"

        t.eq(
            "%D0%BF%D1%80%D0%B8%D0%B2%D0%B5%D1%82%20%D0%BC%D0%B8%D1%80",
            result
        )
    end)

    t.it("url decode", function()
        local result =
            urldecode "%D0%BF%D1%80%D0%B8%D0%B2%D0%B5%D1%82%20%D0%BC%D0%B8%D1%80"

        t.eq("привет мир", result)
    end)

    t.it("url decode/encode", function()
        local str = "%D0%BF%D1%80%D0%B8%D0%B2%D0%B5%D1%82%20%D0%BC%D0%B8%D1%80"
        local decoded = urldecode(str)
        local encoded = urlencode(decoded)
        t.eq(str, encoded)
    end)
end)
t.describe("string", function()
    t.describe("has suffix", function()
        t.it("nil parameter", function()
            t.eq(
                false,
                utils.string_has_suffix("test", nil),
                "must returns nil when parameter is nil"
            )
        end)

        for _, str in ipairs {
            "test.txt",
            "test.md.txt",
            "testmd",
        } do
            t.it("'" .. str .. "' is false for '.md' suffix", function()
                t.eq(
                    false,
                    utils.string_has_suffix(str, ".md", true),
                    "prefix was found even though it was absent"
                )
            end)
        end

        t.it("is true", function()
            t.eq(
                true,
                utils.string_has_suffix("test.txt", ".txt", true),
                "prefix was not found"
            )
        end)
    end)

    t.describe("split", function()
        local string_split = utils.string_split

        local function check_hello_world_split(split)
            t.eq(2, #split, "string should be spit in two words")
            t.eq("hello", split[1], "first word is wrong")
            t.eq("world", split[2], "second word is wrong")
        end

        t.it("no splits found", function()
            local result = string_split("hello world", "x")
            t.eq(1, #result, "string should not be split, but it was")
            t.eq(
                "hello world",
                result[#result],
                "string itself is the only element of the array"
            )
        end)

        t.it("works with space", function()
            local result = string_split("hello world", " ")
            check_hello_world_split(result)
        end)

        t.it("works with .", function()
            local result = string_split("hello.world", ".")
            check_hello_world_split(result)
        end)

        t.it("work with new line separator", function()
            local result = string_split("hello\nworld", "\n")
            check_hello_world_split(result)
        end)
    end)

    t.describe("starts with", function()
        local starts_with = utils.string_has_prefix

        t.it("prefix param is nil", function()
            local result = starts_with("abc test", nil)
            t.eq(false, result, "false must be returned on nil input")
        end)

        t.it("found prefix", function()
            local result = starts_with("abc test", "abc")
            t.eq(true, result, "prefix must be found")
        end)

        for _, str in ipairs {
            "test abc ",
            "test abcd",
        } do
            t.it("'abc' not prefix of '" .. str .. "'", function()
                local result = starts_with(str, "abc")
                t.eq(
                    false,
                    result,
                    "prefix should not be found, string not in the end"
                )
            end)
        end
    end)

    t.describe("strip prefix", function()
        local strip_prefix = utils.string_strip_prefix

        t.it("not in prefix", function()
            local result = strip_prefix("aaa abc", "abc")
            t.eq("aaa abc", result, "string is no in prefix, it's suffix")
        end)

        t.it("not in string", function()
            local result = strip_prefix("aaa bbb", "abc")
            t.eq("aaa bbb", result, "prefix should not be found in")
        end)

        t.it("remove prefix ", function()
            local result = strip_prefix("abc aaa", "abc")
            t.eq(" aaa", result, "prefix was removed incorrectly")
        end)
    end)
end)

t.describe("array operation", function()
    local map = utils.array_map

    t.describe("map", function()
        for name, case in pairs {
            empty = {
                input = {},
                expected = {},
            },
            singleton = {
                input = { 1 },
                expected = { 2 },
            },
            big = {
                input = { 1, 7, 16 },
                expected = { 2, 14, 32 },
            },
        } do
            t.it(name .. " list", function()
                local result = map(case.input, function(x)
                    return x * 2
                end)
                t.eq(true, vim.deep_equal(result, case.expected))
            end)
        end
    end)

    t.describe("filter", function()
        local filter = utils.array_filter

        for name, case in pairs {
            empty = {
                input = {},
                expected = {},
            },
            ["singleton not passes"] = {
                input = { 1 },
                expected = {},
            },
            ["singleton passes"] = {
                input = { 2 },
                expected = { 2 },
            },
            ["some pass some not"] = {
                input = { 1, 7, 8, 4, 9, 10 },
                expected = { 8, 4, 10 },
            },
        } do
            t.it(name .. " list", function()
                local result = filter(case.input, function(x)
                    return x % 2 == 0
                end)
                t.eq(true, vim.deep_equal(result, case.expected))
            end)
        end
    end)

    t.describe("flat_map", function()
        local flat_map = utils.array_flat_map

        for name, case in pairs {
            empty = {
                input = {},
                expected = {},
            },
            ["single item"] = {
                input = { 2 },
                expected = { 2, 4 },
            },
            ["multiple items"] = {
                input = { 2, 7, 3 },
                expected = { 2, 4, 7, 14, 3, 6 },
            },
        } do
            t.it(name .. " list", function()
                local result = flat_map(case.input, function(x)
                    return { x, x * 2 }
                end)
                t.eq(
                    true,
                    vim.deep_equal(result, case.expected),
                    string.format(
                        "Expected %s, but was %s",
                        vim.inspect(case.expected),
                        vim.inspect(result)
                    )
                )
            end)
        end
    end)
end)
